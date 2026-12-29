// Hooks 512 functions while other threads allocate, as when an app opens: scripts/test_hook_stress.py. ENCORE_PLAIN: with ElleKit as it is.
#include "../../shims/common/ElleKit.h"
#include <pthread.h>
#include <stdio.h>
#include <sys/mman.h>

#define F(n) __attribute__((noinline)) static int f##n(int x) { volatile int y = x; for (int i = 0; i < 3; i++) y += n + 1; return y; }
#define G(n) f##n,
#define R8(M, n) M(n##0) M(n##1) M(n##2) M(n##3) M(n##4) M(n##5) M(n##6) M(n##7)
#define R64(M, n) R8(M, n##0) R8(M, n##1) R8(M, n##2) R8(M, n##3) R8(M, n##4) R8(M, n##5) R8(M, n##6) R8(M, n##7)
#define ALL(M) R64(M, 1) R64(M, 2) R64(M, 3) R64(M, 4) R64(M, 5) R64(M, 6) R64(M, 7) R64(M, 10)
ALL(F)
static int (*const functions[])(int) = {ALL(G)};
static int instead(int x) { return -x; }

static void *allocate(void *seed) {
    unsigned state = (unsigned)(uintptr_t)seed; void *kept[64] = {0};
    for (;;) { state = state * 1103515245 + 12345; unsigned at = state >> 16 & 63; free(kept[at]); kept[at] = malloc(16 + (state >> 8 & 511)); }
    return NULL;
}

int main(void) {
    enum { COUNT = sizeof functions / sizeof *functions };
    EncoreHookFunction hook = encoreHookFunction();
    if (!hook) { puts("no hook library"); return 2; }
#ifndef ENCORE_PLAIN
    char *pages = mmap(NULL, 2 * vm_page_size, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0), copy[320] = {0};
    mprotect(pages + vm_page_size, vm_page_size, PROT_NONE); memset(pages, 7, vm_page_size);
    encoreCopy(copy, pages + vm_page_size - 40, sizeof copy);
    if (copy[0] != 7 || copy[39] != 7 || copy[40]) { puts("wrong copy at a guard page"); return 3; }
    mprotect(pages + vm_page_size, vm_page_size, PROT_READ | PROT_WRITE); memset(pages + vm_page_size, 8, vm_page_size);
    encoreCopy(copy, pages + vm_page_size - 40, sizeof copy);
    if (copy[39] != 7 || copy[40] != 8 || copy[319] != 8) { puts("wrong copy across pages"); return 3; }
#endif
#ifndef ENCORE_ALONE
    for (uintptr_t i = 1; i <= 6; i++) { pthread_t t; pthread_create(&t, NULL, allocate, (void *)(i * 7919)); }
#endif
    alarm(12);                              // a thread that waits for ever
    for (int i = 0; i < COUNT; i++) {
#ifdef ENCORE_ALONE                         // only copies that begin at the end of malloc's memory
        for (int n = 0; n < 48; n++) { void *volatile kept = malloc(16 + (n * 37 + i) % 240); (void)kept; }
#endif
        int (*original)(int) = NULL, before = functions[i](5);
        hook((void *)functions[i], (void *)instead, (void **)&original);
        if (functions[i](5) != -5 || !original || original(5) != before) { printf("function %d is not hooked right\n", i); return 4; }
    }
    printf("%d hooked\n", COUNT);
    fflush(stdout);
    _exit(0);
}
