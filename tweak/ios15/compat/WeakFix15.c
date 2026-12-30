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
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef void (*encore15_default_actor_dealloc_fn)(void *);
static encore15_default_actor_dealloc_fn gEncore15OrigDefaultActorDealloc = NULL;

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

static void *encore15_self_base(void) {
    static void *base = NULL;
    static bool tried = false;
    if (!tried) {
        tried = true;
        Dl_info di;
        if (dladdr((const void *)&encore15_self_base, &di)) {
            base = di.dli_fbase;
        }
    }
    return base;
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

// iOS 17+ 编译的 App 在内联 SwiftUI.Section 构造时假定 4 字段布局（多出 24 字节 isExpanded: Binding<Bool>?），
// 而 iOS 15 系统 SwiftUI.Section 仅 3 字段，直接触发 unsafeBitCast VWT->size 不匹配（brk #0x1 / SIGTRAP）。
// 将该类镜像中所有 SwiftUI.Section 元数据/构造器/View 协议表统一重定向至 EncoreApps16.dylib 的 4 字段 EncoreX.Section。
static const char *encore15_expanded_section_target(const char *sym_name) {
    static const char kLegacyPrefix[] = "_$s7SwiftUI7SectionV";
    const size_t prefix_len = sizeof(kLegacyPrefix) - 1;
    if (strncmp(sym_name, kLegacyPrefix, prefix_len) != 0) return NULL;
    const char *suffix = sym_name + prefix_len;
    if (strcmp(suffix, "Ma") == 0) return "$s7EncoreX7SectionVMa";
    if (strcmp(suffix, "Mn") == 0) return "$s7EncoreX7SectionVMn";
    if (strcmp(suffix, "yxq_q0_GAA4ViewA2aERzAaER_AaER0_rlMc") == 0)
        return "$s7EncoreX7SectionVyxq_q0_GAA4ViewA2aERzAaER_AaER0_rlMc";
    if (strcmp(suffix, "6create10isExpanded7content6header6footerACyxq_q0_GAA7BindingVySbGSg_q_xq0_tFZ") == 0)
        return "$s7EncoreX7SectionV6create10isExpanded7content6header6footerACyxq_q0_GAA7BindingVySbGSg_q_xq0_tFZ";
    if (strcmp(suffix, "A2A4ViewRzAaDR_AA05EmptyD0VRs0_rlE10isExpanded7content6headerACyxq_AFGAA7BindingVySbG_q_yXExyXEtcfC") == 0)
        return "$s7EncoreX7SectionVA2A4ViewRzAaDR_AA05EmptyD0VRs0_rlE10isExpanded7content6headerACyxq_AFGAA7BindingVySbG_q_yXExyXEtcfC";
    if (strcmp(suffix, "A2A4ViewRzAaDR_AA05EmptyD0VRs0_rlE6header7contentACyxq_AFGx_q_yXEtcfC") == 0)
        return "$s7EncoreX7SectionVA2A4ViewRzAaDR_AA05EmptyD0VRs0_rlE6header7contentACyxq_AFGx_q_yXEtcfC";
    if (strcmp(suffix, "A2A4ViewRzAaDR_AaDR0_rlE6header6footer7contentACyxq_q0_Gx_q0_q_yXEtcfC") == 0)
        return "$s7EncoreX7SectionVA2A4ViewRzAaDR_AaDR0_rlE6header6footer7contentACyxq_q0_Gx_q0_q_yXEtcfC";
    if (strcmp(suffix, "A2A9EmptyViewVRszAA0E0R_AaFR0_rlE6footer7contentACyAEq_q0_Gq0__q_yXEtcfC") == 0)
        return "$s7EncoreX7SectionVA2A9EmptyViewVRszAA0E0R_AaFR0_rlE6footer7contentACyAEq_q0_Gq0__q_yXEtcfC";
    if (strcmp(suffix, "A2A9EmptyViewVRszAA0E0R_AERs0_rlE7contentACyAEq_AEGq_yXE_tcfC") == 0)
        return "$s7EncoreX7SectionVA2A9EmptyViewVRszAA0E0R_AERs0_rlE7contentACyAEq_AEGq_yXE_tcfC";
    if (strcmp(suffix, "A2A4TextVRszAA4ViewR_AA05EmptyE0VRs0_rlE_7contentACyAEq_AHGAA18LocalizedStringKeyV_q_yXEtcfC") == 0)
        return "$s7EncoreX7SectionVA2A4TextVRszAA4ViewR_AA05EmptyE0VRs0_rlE_7contentACyAEq_AHGAA18LocalizedStringKeyV_q_yXEtcfC";
    if (strcmp(suffix, "A2A4TextVRszAA4ViewR_AA05EmptyE0VRs0_rlE_7contentACyAEq_AHGqd___q_yXEtcSyRd__lufC") == 0)
        return "$s7EncoreX7SectionVA2A4TextVRszAA4ViewR_AA05EmptyE0VRs0_rlE_7contentACyAEq_AHGqd___q_yXEtcSyRd__lufC";
    return NULL;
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
    // 严禁改写 EncoreApps16.dylib 自身，保证 EncoreX.Section.body 内部仍可安全调用系统 3 字段 SwiftUI.Section
    if ((const void *)header == encore15_self_base()) return;

    void *self_handle = encore15_self_handle();
    if (!self_handle) return;

    // 解析 Load Commands：确认该镜像链接了 EncoreApps16.dylib，记录段表、最低系统版本与 LC_DYLD_CHAINED_FIXUPS
    const struct segment_command_64 *segs[32];
    uint32_t seg_count = 0;
    const struct segment_command_64 *linkedit = NULL;
    const struct linkedit_data_command *fixups = NULL;
    bool uses_compat = false;
    uint32_t minos = 0;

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
        } else if (lc->cmd == LC_BUILD_VERSION && lc->cmdsize >= sizeof(struct build_version_command)) {
            const struct build_version_command *bv = (const struct build_version_command *)p;
            minos = bv->minos;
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

    // 预扫描：检查是否存在 weak_import、_swift_defaultActor_deallocate 或需 4 字段替换的 SwiftUI.Section
    bool any_work = false;
    bool has_section_create = false;
    bool has_any_section = false;
    uint32_t default_actor_dealloc_ord = UINT32_MAX;
    for (uint32_t i = 0; i < fh->imports_count; i++) {
        ChainedImport imp = chainedImport(fh, i);
        if (imp.weak_import && !imp.addend) {
            any_work = true;
        }
        if (!imp.addend && imp.name_offset < nbytes) {
            const char *sym_name = names + imp.name_offset;
            if (memchr(sym_name, 0, nbytes - imp.name_offset)) {
                if (default_actor_dealloc_ord == UINT32_MAX &&
                    strcmp(sym_name, "_swift_defaultActor_deallocate") == 0) {
                    default_actor_dealloc_ord = i;
                    any_work = true;
                }
                if (encore15_expanded_section_target(sym_name) != NULL) {
                    has_any_section = true;
                    if (strstr(sym_name, "6create10isExpanded") || strstr(sym_name, "E10isExpanded7content6header")) {
                        has_section_create = true;
                    }
                }
            }
        }
    }
    const bool uses_expanded_section = has_any_section && (minos >= 0x110000 || has_section_create);
    if (uses_expanded_section) {
        any_work = true;
    }
    if (!any_work) return;

    Dl_info di;
    if (!dladdr(header, &di) || !di.dli_fname) return;
    int fd = open(di.dli_fname, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return;

    // 懒解析缓存：0 = 未查，1 = 查过不存在，其它 = 真实函数/数据地址
    uintptr_t *resolved = calloc(fh->imports_count, sizeof(uintptr_t));
    uintptr_t *resolved_section = uses_expanded_section ? calloc(fh->imports_count, sizeof(uintptr_t)) : NULL;
    if (!resolved || (uses_expanded_section && !resolved_section)) {
        free(resolved);
        free(resolved_section);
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
                            __atomic_compare_exchange_n((uintptr_t *)slot_addr, &expected, replacement,
                                                        false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
                        }
                    } else if (uses_expanded_section) {
                        uint32_t ord = ref.ordinal;
                        uintptr_t sec_val = resolved_section[ord];
                        if (sec_val == 0) {
                            ChainedImport imp = chainedImport(fh, ord);
                            sec_val = 1;
                            if (!imp.addend && imp.name_offset < nbytes) {
                                const char *sym_name = names + imp.name_offset;
                                if (memchr(sym_name, 0, nbytes - imp.name_offset)) {
                                    const char *target = encore15_expanded_section_target(sym_name);
                                    if (target) {
                                        void *found = dlsym(self_handle, target);
                                        if (found) sec_val = (uintptr_t)found;
                                    }
                                }
                            }
                            resolved_section[ord] = sec_val;
                        }
                        if (sec_val > 1) {
                            if (current_val != sec_val && encore15_ensure_writable(slot_addr, &last_writable_page)) {
                                uintptr_t expected = current_val;
                                __atomic_compare_exchange_n((uintptr_t *)slot_addr, &expected, sec_val,
                                                            false, __ATOMIC_RELEASE, __ATOMIC_RELAXED);
                            }
                        } else if (current_val == 0) {
                            uintptr_t val = resolved[ord];
                            if (val == 0) {
                                ChainedImport imp = chainedImport(fh, ord);
                                val = 1;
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
    free(resolved_section);
    close(fd);
}

__attribute__((constructor))
static void encore15_install_weak_fix(void) {
    _dyld_register_func_for_add_image(encore15_patch_image_weaks);
}
