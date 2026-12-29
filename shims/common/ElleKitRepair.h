// ElleKit 1.2 has two mistakes that now and then end an app while it opens, each time it hooks a function:
//   - It stops all other threads and then frees memory. If one of them had just taken the lock of malloc, that never ends, and iOS ends
//     the app after 20 seconds (3x3).
//   - It copies eight times as many bytes as it has (getOriginal in Orig.swift). They lie in a small block of malloc, and if that is the last one
//     before a guard page, reading on ends the app (Crunchyroll).
// How code is changed differs between jailbreaks, so ElleKit goes on doing that. Only two functions it takes from iOS are replaced, for ElleKit alone:
// a thread is stopped while we have the locks of malloc, so it has none of them, and a copy ends where nothing can be read.
#pragma once
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <stdint.h>
#include <string.h>

static void (*encoreMallocLock)(void), (*encoreMallocUnlock)(void);        // what fork() uses

static kern_return_t encoreSuspend(thread_act_t thread) {
    encoreMallocLock();
    kern_return_t result = thread_suspend(thread);
    encoreMallocUnlock();
    return result;
}

static void *encoreCopy(void *to, const void *from, size_t size) {
    size_t done = vm_page_size - ((uintptr_t)from & (vm_page_size - 1));
    if (size <= done) return memcpy(to, from, size);
    memcpy(to, from, done);
    while (done < size) {                       // the next pages may not be there
        vm_size_t part = size - done < vm_page_size ? size - done : vm_page_size, got = 0;
        if (vm_read_overwrite(mach_task_self(), (vm_address_t)from + done, part, (vm_address_t)to + done, &got)) break;
        done += part;
    }
    return to;
}

// Puts `replacement` where the image keeps the address of the imported `name`. By the names of the slots, since one can be bound or not yet.
static inline int encoreReplaceImport(const struct mach_header_64 *header, const char *name, void *replacement) {
    const struct load_command *command = (const struct load_command *)(header + 1);
    const struct segment_command_64 *linkedit = NULL, *text = NULL; const struct symtab_command *symbols = NULL; const struct dysymtab_command *dynamic = NULL;
    for (uint32_t i = 0; i < header->ncmds; i++, command = (const struct load_command *)((const char *)command + command->cmdsize)) {
        const struct segment_command_64 *segment = (const struct segment_command_64 *)command;
        if (command->cmd == LC_SYMTAB) symbols = (const struct symtab_command *)command;
        else if (command->cmd == LC_DYSYMTAB) dynamic = (const struct dysymtab_command *)command;
        else if (command->cmd == LC_SEGMENT_64 && !strcmp(segment->segname, SEG_LINKEDIT)) linkedit = segment;
        else if (command->cmd == LC_SEGMENT_64 && !strcmp(segment->segname, SEG_TEXT)) text = segment;
    }
    if (!linkedit || !text || !symbols || !dynamic) return 0;
    const uintptr_t slide = (uintptr_t)header - text->vmaddr, file = slide + linkedit->vmaddr - linkedit->fileoff;
    const struct nlist_64 *table = (const struct nlist_64 *)(file + symbols->symoff);
    const char *names = (const char *)(file + symbols->stroff);
    const uint32_t *indirect = (const uint32_t *)(file + dynamic->indirectsymoff);
    int replaced = 0;
    command = (const struct load_command *)(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++, command = (const struct load_command *)((const char *)command + command->cmdsize)) {
        const struct segment_command_64 *segment = (const struct segment_command_64 *)command;
        if (command->cmd != LC_SEGMENT_64) continue;
        const struct section_64 *section = (const struct section_64 *)(segment + 1);
        for (uint32_t s = 0; s < segment->nsects; s++, section++) {
            const uint32_t type = section->flags & SECTION_TYPE;
            if (type != S_LAZY_SYMBOL_POINTERS && type != S_NON_LAZY_SYMBOL_POINTERS) continue;
            void **slots = (void **)(slide + section->addr);
            for (uint64_t n = 0; n < section->size / sizeof *slots && section->reserved1 + n < dynamic->nindirectsyms; n++) {
                const uint32_t symbol = indirect[section->reserved1 + n];
                if (symbol & (INDIRECT_SYMBOL_LOCAL | INDIRECT_SYMBOL_ABS) || symbol >= symbols->nsyms) continue;
                const char *found = names + table[symbol].n_un.n_strx;
                if (*found != '_' || strcmp(found + 1, name)) continue;
                vm_address_t page = (vm_address_t)(slots + n) & ~(vm_address_t)(vm_page_size - 1), at = page; vm_size_t size = 0; natural_t depth = 64;
                vm_region_submap_info_data_64_t info; mach_msg_type_number_t count = VM_REGION_SUBMAP_INFO_COUNT_64;
                if (vm_region_recurse_64(mach_task_self(), &at, &size, &depth, (vm_region_recurse_info_t)&info, &count) || at > page) continue;
                const int closed = !(info.protection & VM_PROT_WRITE);
                if (closed && vm_protect(mach_task_self(), page, vm_page_size, 0, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY)) continue;
                __atomic_store_n(slots + n, replacement, __ATOMIC_RELEASE);
                if (closed) vm_protect(mach_task_self(), page, vm_page_size, 0, info.protection);
                replaced++;
            }
        }
    }
    return replaced;
}

// `function`: its MSHookFunction. Each library of ours does this for itself, which changes nothing the second time. Does nothing to other hook
// libraries, and on arm64e, where the addresses are signed: apps are arm64.
#ifndef encoreRepairElleKit
static inline void encoreRepairElleKit(void *function) {
#if !__has_feature(ptrauth_calls)
    Dl_info info;
    if (!dladdr(function, &info) || !info.dli_fname || !strstr(info.dli_fname, "ellekit")) return;
    const struct mach_header_64 *header = (const struct mach_header_64 *)info.dli_fbase;
    if (header->magic != MH_MAGIC_64 || (header->cpusubtype & ~CPU_SUBTYPE_MASK) == CPU_SUBTYPE_ARM64E) return;
    encoreReplaceImport(header, "memcpy", (void *)encoreCopy);
    encoreMallocLock = (void (*)(void))dlsym(RTLD_DEFAULT, "_malloc_fork_prepare");
    encoreMallocUnlock = (void (*)(void))dlsym(RTLD_DEFAULT, "_malloc_fork_parent");
    if (encoreMallocLock && encoreMallocUnlock) encoreReplaceImport(header, "thread_suspend", (void *)encoreSuspend);
#else
    (void)function;
#endif
}
#endif
