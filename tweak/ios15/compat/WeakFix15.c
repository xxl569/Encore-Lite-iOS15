// WeakFix15.c: iOS 15 通用 NULL weak-import 自动自愈器。
// 针对已打补丁的 App 及其插件：当原始系统框架（如 ActivityKit/AppIntents/Foundation 等）
// 在 iOS 15 上缺失导致 weak import 的 GOT / __const 槽位为 NULL 时，若 EncoreApps16.dylib
// 已导出同名符号，则在镜像加载期自动原子填补，无需重新运行 encore-patch 即可热生效。
#include "../../../shims/mobile/CompatLibrary.h"
#include "../../../shims/mobile/ChainedImports.h"
#include <dlfcn.h>
#include <fcntl.h>
#include <mach-o/dyld.h>
#include <mach-o/fixup-chains.h>
#include <mach-o/loader.h>
#include <mach/mach.h>
#include <objc/runtime.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef void (*encore15_default_actor_dealloc_fn)(void *);
static encore15_default_actor_dealloc_fn gEncore15OrigDefaultActorDealloc = NULL;

static void encore15_weakfix_diag_log(const char *msg) {
    static int sLogCount = 0;
    if (!msg) return;
    if (__atomic_load_n(&sLogCount, __ATOMIC_RELAXED) >= 12) return;
    const char *tmp = getenv("TMPDIR");
    if (!tmp || !tmp[0]) return;
    char flagPath[512];
    snprintf(flagPath, sizeof(flagPath), "%s/encore-log-layout", tmp);
    if (access(flagPath, F_OK) != 0) return;
    if (__atomic_fetch_add(&sLogCount, 1, __ATOMIC_RELAXED) >= 12) return;
    char logPath[512];
    snprintf(logPath, sizeof(logPath), "%s/encore_layout.log", tmp);
    FILE *f = fopen(logPath, "a");
    if (!f) return;
    fprintf(f, "%s\n", msg);
    fclose(f);
}

// iOS 15.6.1 的 libswift_Concurrency.dylib 中，swift_defaultActor_deallocate 直接调用
// swift_deallocObject 绕过了 objc_destructInstance / objc_clear_deallocating，导致指向
// SwiftNativeNSObject 派生 actor（如 Gemini LiveAudioOutputImpl）的 ObjC __weak 引用在
// actor 释放后未被清零，后续 objc_loadWeakRetained 触发 UAF (SIGSEGV / doesNotRecognizeSelector)。
static void encore15_defaultActor_deallocate(void *actor) {
    if (actor) {
        Class cls = object_getClass((id)actor);
        if (cls) {
            static SEL sCxxDtorSel = NULL;
            SEL cxxSel = __atomic_load_n(&sCxxDtorSel, __ATOMIC_ACQUIRE);
            if (!cxxSel) {
                cxxSel = sel_registerName(".cxx_destruct");
                __atomic_store_n(&sCxxDtorSel, cxxSel, __ATOMIC_RELEASE);
            }
            if (!class_respondsToSelector(cls, cxxSel)) {
                const char *cname = class_getName(cls);
                if (cname && strstr(cname, "LiveAudioOutput")) {
                    char buf[224];
                    snprintf(buf, sizeof(buf), "[ActorFix] destruct cls=%s ptr=%p", cname, actor);
                    encore15_weakfix_diag_log(buf);
                }
                objc_destructInstance((id)actor);
            }
        }
    }
    encore15_default_actor_dealloc_fn orig =
        __atomic_load_n(&gEncore15OrigDefaultActorDealloc, __ATOMIC_ACQUIRE);
    if (!orig) {
        void *conc = dlopen("/usr/lib/swift/libswift_Concurrency.dylib", RTLD_LAZY | RTLD_NOLOAD);
        orig = (encore15_default_actor_dealloc_fn)dlsym(conc ? conc : RTLD_DEFAULT, "swift_defaultActor_deallocate");
        if (orig && orig != encore15_defaultActor_deallocate) {
            __atomic_store_n(&gEncore15OrigDefaultActorDealloc, orig, __ATOMIC_RELEASE);
        }
    }
    if (orig && orig != encore15_defaultActor_deallocate) {
        orig(actor);
    }
}

static void *encore15_self_handle(void) {
    static void *handle = NULL;
    static bool tried = false;
    if (!tried) {
        tried = true;
        Dl_info di;
        if (dladdr((const void *)&encore15_self_handle, &di) && di.dli_fname) {
            handle = dlopen(di.dli_fname, RTLD_LAZY | RTLD_NOLOAD);
        }
    }
    return handle;
}

static bool encore15_ensure_writable(uintptr_t addr, uintptr_t *last_page) {
    uintptr_t page = addr & ~(uintptr_t)0x3fff;
    if (*last_page == page) return true;
    kern_return_t kr = vm_protect(mach_task_self(), (vm_address_t)page, 0x4000, false,
                                  VM_PROT_READ | VM_PROT_WRITE);
    if (kr != KERN_SUCCESS) {
        kr = vm_protect(mach_task_self(), (vm_address_t)page, 0x4000, false,
                        VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    }
    if (kr == KERN_SUCCESS) {
        *last_page = page;
        return true;
    }
    return false;
}

static void encore15_patch_image_weaks(const struct mach_header *header, intptr_t slide) {
    if (!header || header->magic != MH_MAGIC_64) return;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)header;
    if (mh->flags & MH_DYLIB_IN_CACHE) return;
    if (mh->filetype != MH_EXECUTE && mh->filetype != MH_DYLIB) return;

    void *self_handle = encore15_self_handle();
    if (!self_handle) return;

    // 解析 Load Commands：确认该镜像链接了 EncoreApps16.dylib，记录段表与 LC_DYLD_CHAINED_FIXUPS
    const struct segment_command_64 *segs[32];
    uint32_t seg_count = 0;
    const struct segment_command_64 *linkedit = NULL;
    const struct linkedit_data_command *fixups = NULL;
    bool uses_compat = false;

    const uint8_t *p = (const uint8_t *)(mh + 1);
    const uint8_t *end = p + mh->sizeofcmds;
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        if ((size_t)(end - p) < sizeof(struct load_command)) return;
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmdsize < sizeof(struct load_command) || lc->cmdsize > (size_t)(end - p)) return;

        if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
            const struct segment_command_64 *s = (const struct segment_command_64 *)p;
            if (seg_count < 32) segs[seg_count++] = s;
            if (!strncmp(s->segname, "__LINKEDIT", 16)) linkedit = s;
        } else if (lc->cmd == LC_DYLD_CHAINED_FIXUPS && lc->cmdsize >= sizeof(struct linkedit_data_command)) {
            fixups = (const struct linkedit_data_command *)p;
        } else if ((lc->cmd == LC_LOAD_DYLIB || lc->cmd == LC_LOAD_WEAK_DYLIB) &&
                   lc->cmdsize >= sizeof(struct dylib_command)) {
            const struct dylib_command *dl = (const struct dylib_command *)p;
            if (dl->dylib.name.offset < lc->cmdsize) {
                if (encoreIsCompatLibrary((const char *)p + dl->dylib.name.offset)) uses_compat = true;
            }
        }
        p += lc->cmdsize;
    }

    if (!uses_compat || !linkedit || !fixups) return;

    size_t length = fixups->datasize;
    if (fixups->dataoff < linkedit->fileoff || length < sizeof(struct dyld_chained_fixups_header) ||
        length > linkedit->filesize || fixups->dataoff - linkedit->fileoff > linkedit->filesize - length) {
        return;
    }
    const uint8_t *data = (const uint8_t *)(linkedit->vmaddr + slide) + (fixups->dataoff - linkedit->fileoff);
    const struct dyld_chained_fixups_header *fh = (const struct dyld_chained_fixups_header *)data;
    if (fh->fixups_version || fh->symbols_format || !chainedImportSize(fh) ||
        fh->starts_offset > length - 4 || fh->imports_offset >= length || fh->symbols_offset >= length ||
        fh->imports_count > (length - fh->imports_offset) / chainedImportSize(fh)) {
        return;
    }

    const char *names = (const char *)data + fh->symbols_offset;
    size_t nbytes = length - fh->symbols_offset;

    // 预扫描：检查是否存在 weak_import 或需修复的 _swift_defaultActor_deallocate 绑定
    bool any_work = false;
    uint32_t default_actor_dealloc_ord = UINT32_MAX;
    for (uint32_t i = 0; i < fh->imports_count; i++) {
        ChainedImport imp = chainedImport(fh, i);
        if (imp.weak_import && !imp.addend) {
            any_work = true;
        }
        if (default_actor_dealloc_ord == UINT32_MAX && !imp.addend && imp.name_offset < nbytes) {
            const char *sym_name = names + imp.name_offset;
            if (memchr(sym_name, 0, nbytes - imp.name_offset) &&
                strcmp(sym_name, "_swift_defaultActor_deallocate") == 0) {
                default_actor_dealloc_ord = i;
                any_work = true;
            }
        }
    }
    if (!any_work) return;

    Dl_info di;
    if (!dladdr(header, &di) || !di.dli_fname) return;
    int fd = open(di.dli_fname, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return;

    // 懒解析缓存：0 = 未查，1 = 查过不存在，其它 = 真实函数/数据地址
    uintptr_t *resolved = calloc(fh->imports_count, sizeof(uintptr_t));
    if (!resolved) {
        close(fd);
        return;
    }

    const struct dyld_chained_starts_in_image *starts = (const struct dyld_chained_starts_in_image *)(data + fh->starts_offset);
    size_t remaining = length - fh->starts_offset;
    uint32_t s_cnt = starts->seg_count;
    if (s_cnt > (remaining - 4) / 4) s_cnt = 0;

    uint8_t page_buf[16384];
    uintptr_t last_writable_page = 0;

    for (uint32_t si = 0; si < s_cnt && si < seg_count; si++) {
        uint32_t seg_info_off = starts->seg_info_offset[si];
        if (!seg_info_off || seg_info_off > remaining - sizeof(struct dyld_chained_starts_in_segment)) continue;
        const struct segment_command_64 *sc = segs[si];
        // 仅扫描数据段（__DATA_CONST / __DATA / __DATA_DIRTY），跳过 __TEXT / __LINKEDIT
        if (strncmp(sc->segname, "__DATA", 6) != 0) continue;

        const struct dyld_chained_starts_in_segment *seg =
            (const struct dyld_chained_starts_in_segment *)((const uint8_t *)starts + seg_info_off);
        if (seg->pointer_format != DYLD_CHAINED_PTR_64 && seg->pointer_format != DYLD_CHAINED_PTR_64_OFFSET) continue;
        if (seg->page_size != 4096 && seg->page_size != 16384) continue;
        if (seg->size > remaining - seg_info_off ||
            seg->size < offsetof(struct dyld_chained_starts_in_segment, page_start) + seg->page_count * sizeof(uint16_t)) {
            continue;
        }

        uintptr_t seg_base = sc->vmaddr + slide;
        uintptr_t seg_end = seg_base + sc->filesize;

        for (uint32_t pi = 0; pi < seg->page_count; pi++) {
            uint16_t pos = seg->page_start[pi];
            if (pos == DYLD_CHAINED_PTR_START_NONE || pos >= seg->page_size) continue;
            uintptr_t page_off = (uintptr_t)pi * seg->page_size;
            if (page_off >= sc->filesize) break;

            size_t to_read = seg->page_size;
            if (page_off + to_read > sc->filesize) to_read = (size_t)(sc->filesize - page_off);
            ssize_t got_bytes = pread(fd, page_buf, to_read, (off_t)(sc->fileoff + page_off));
            if (got_bytes <= 0) continue;

            size_t cur = pos;
            while (cur + 8 <= (size_t)got_bytes) {
                struct dyld_chained_ptr_64_bind ref;
                memcpy(&ref, page_buf + cur, sizeof(ref));
                uintptr_t slot_addr = seg_base + page_off + cur;

                if (ref.bind && !ref.addend && !ref.reserved && ref.ordinal < fh->imports_count &&
                    !(slot_addr & 7) && slot_addr + 8 <= seg_end) {
                    uintptr_t current_val = *(const uintptr_t *)slot_addr;
                    if (ref.ordinal == default_actor_dealloc_ord) {
                        uintptr_t replacement = (uintptr_t)&encore15_defaultActor_deallocate;
                        if (current_val && current_val != replacement) {
                            encore15_default_actor_dealloc_fn expected_orig = NULL;
                            __atomic_compare_exchange_n(&gEncore15OrigDefaultActorDealloc, &expected_orig,
                                                        (encore15_default_actor_dealloc_fn)current_val,
                                                        false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
                        }
                        if (current_val != replacement && encore15_ensure_writable(slot_addr, &last_writable_page)) {
                            uintptr_t expected = current_val;
                            if (__atomic_compare_exchange_n((uintptr_t *)slot_addr, &expected, replacement,
                                                            false, __ATOMIC_RELEASE, __ATOMIC_RELAXED)) {
                                char buf[160];
                                snprintf(buf, sizeof(buf), "[ActorFix] rebound _swift_defaultActor_deallocate slot=%p orig=%p",
                                         (void *)slot_addr, (void *)current_val);
                                encore15_weakfix_diag_log(buf);
                            }
                        }
                    } else if (current_val == 0) {
                        uint32_t ord = ref.ordinal;
                        uintptr_t val = resolved[ord];
                        if (val == 0) {
                            ChainedImport imp = chainedImport(fh, ord);
                            val = 1; // 默认标记已查但无匹配
                            if (imp.weak_import && !imp.addend && imp.name_offset < nbytes) {
                                const char *sym_name = names + imp.name_offset;
                                if (memchr(sym_name, 0, nbytes - imp.name_offset) && sym_name[0] == '_') {
                                    void *found = dlsym(self_handle, sym_name + 1);
                                    if (found) val = (uintptr_t)found;
                                }
                            }
                            resolved[ord] = val;
                        }
                        if (val > 1 && encore15_ensure_writable(slot_addr, &last_writable_page)) {
                            uintptr_t expected = 0;
                            __atomic_compare_exchange_n((uintptr_t *)slot_addr, &expected, val,
                                                        false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
                        }
                    }
                }

                if (!ref.next) break;
                cur += (size_t)ref.next * 4;
            }
        }
    }

    free(resolved);
    close(fd);
}

__attribute__((constructor))
static void encore15_install_weak_fix(void) {
    _dyld_register_func_for_add_image(encore15_patch_image_weaks);
}
