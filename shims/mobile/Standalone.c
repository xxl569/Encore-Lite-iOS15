// An exported app carries what the tweak otherwise loads into it: EncoreUIKit16 lies beside this library, and nothing else would load it.
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

__attribute__((constructor)) static void encoreLoadBeside(void) {
    Dl_info own; char path[1200];
    if (!dladdr((const void *)encoreLoadBeside, &own) || !own.dli_fname) return;
    const char *slash = strrchr(own.dli_fname, '/');
    if (!slash || snprintf(path, sizeof path, "%.*s/EncoreUIKit16.dylib", (int)(slash - own.dli_fname), own.dli_fname) >= (int)sizeof path) return;
    if (strstr(path, ".app/") && !access(path, F_OK)) dlopen(path, RTLD_LAZY);
}
