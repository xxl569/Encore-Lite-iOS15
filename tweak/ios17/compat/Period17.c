// StoreKit's own initializer of a subscription period from "P1W". No SDK names it, so it is looked up; the jump keeps every register of Swift.
#include <dlfcn.h>
#include <stdlib.h>

__attribute__((visibility("hidden"))) void *encorePeriodFunction;
__attribute__((constructor)) static void find(void) {
    encorePeriodFunction = dlsym(RTLD_DEFAULT, "$s8StoreKit7ProductV18SubscriptionPeriodV14from8601StringAESS_tKcfC");
    if (!encorePeriodFunction) encorePeriodFunction = (void *)abort;
}
__attribute__((naked, visibility("hidden"))) void encore_period_from_string(void) {
    __asm__("adrp x16, _encorePeriodFunction@PAGE\n ldr x16, [x16, _encorePeriodFunction@PAGEOFF]\n br x16\n");
}
