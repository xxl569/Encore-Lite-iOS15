// clang -Wall -Werror tweak/tests/DecryptDayMode.c -o /tmp/mode && /tmp/mode
#include <assert.h>
#include <stdio.h>
#include "../DecryptDayMode.h"

static void say(const char *path, const char *text) {
    FILE *f = fopen(path, "w"); assert(f); fputs(text, f); fclose(f);
}

int main(void) {
    char path[] = "/tmp/encore-mode.XXXXXX", link[64]; int fd = mkstemp(path); assert(fd >= 0); close(fd);
    assert(ELDecryptDayRead(path) == ELDecryptDayAll);              // as 0.4.13 and older leave it
    say(path, "newest"); assert(ELDecryptDayRead(path) == ELDecryptDayNewest);
    say(path, "newest\n"); assert(ELDecryptDayRead(path) == ELDecryptDayNewest);
    say(path, "all"); assert(ELDecryptDayRead(path) == ELDecryptDayAll);
    snprintf(link, sizeof link, "%s.link", path); assert(!symlink(path, link));
    assert(ELDecryptDayRead(link) == ELDecryptDayOff); unlink(link);
    unlink(path); assert(ELDecryptDayRead(path) == ELDecryptDayOff);
    assert(ELNeedsDecryptDay("26.0") && ELNeedsDecryptDay("27") && !ELNeedsDecryptDay("18.7") && !ELNeedsDecryptDay("") && !ELNeedsDecryptDay(NULL));
    puts("decrypt.day choices passed");
    return 0;
}
