// Which downloads come from decrypt.day. The control app writes it, EncoreStore (the buttons), EncoreInstaller (the version that is reported) and
// Install.m read it. The file is there while it is on; until 0.4.13 it was empty, which still means all apps.
#pragma once
#include <fcntl.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define EL_DECRYPT_DAY_FILE "/private/var/tmp/encore-decryptday.on"
typedef enum { ELDecryptDayOff, ELDecryptDayNewest /* only apps for iOS 26 and 27 */, ELDecryptDayAll } ELDecryptDayMode;

static inline ELDecryptDayMode ELDecryptDayRead(const char *path) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return ELDecryptDayOff;
    char text[8] = {0}; ssize_t n = read(fd, text, sizeof text - 1); close(fd);
    return n >= 6 && !strncmp(text, "newest", 6) ? ELDecryptDayNewest : ELDecryptDayAll;
}
static inline ELDecryptDayMode ELDecryptDay(void) { return ELDecryptDayRead(EL_DECRYPT_DAY_FILE); }

// iOS 16 cannot open the encryption of these, so they only come decrypted.
static inline int ELNeedsDecryptDay(const char *minimum) { return minimum && atoi(minimum) >= 26; }
