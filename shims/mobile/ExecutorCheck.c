// swift_task_isCurrentExecutor that recognizes the dispatch-queue executor.
//
// iOS 16 has no `DispatchSerialQueue: SerialExecutor`, so EncoreApps16 supplies
// the executor for Swift 6 actors that run on a dispatch queue
// (EncoreQueueExecutor: a class holding the queue, whose tasks run as async
// blocks on that queue). Swift 6 clients assume isolation with
// `assumeIsolated`, which asks the runtime whether the current thread is
// running on the actor's executor. The Swift 6 runtime answers that for a
// queue executor by comparing against the current dispatch queue. The iOS 16
// runtime only compares task executors, so it says "no" and the client traps
// with "Incorrect actor executor assumption".
//
// An app's own executor can answer in checkIsolated(), which stops the app if the answer is no. That is a requirement
// iOS 16 does not know, so it is looked up in the app's conformance.
//
// Rewritten apps reach this wrapper through shims/mobile/forced.txt. It asks the
// original runtime first and only adds the queue comparison for our executor.
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <objc/runtime.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

#include "SkippedWitnesses.h"

typedef struct {
    void *identity;
    uintptr_t implementation;
} ExecutorRef;

enum { kDefaultActorFlag = 1 };
// EncoreQueueExecutor: isa, refcount, then the stored `queue`.
enum { kQueueFieldOffset = 16 };

static bool (*originalIsCurrent)(ExecutorRef);
static dispatch_queue_t (*currentQueue)(void);

static bool isQueueExecutor(void *object) {
    const char *name = object_getClassName((id)object);
    return name && strstr(name, "EncoreQueueExecutor") != NULL;
}

#if ENCORE_SYSTEM >= 17
// Since iOS 17 a DispatchSerialQueue is an executor itself, but the runtime there does not know the queue of a plain block.
static bool isQueue(void *object) {
    const char *name = object_getClassName((id)object);
    return name && strstr(name, "OS_dispatch_queue") != NULL;
}
#endif

// SerialExecutor's newer requirements, in order: enqueue(Job), enqueue(ExecutorJob), isSameExclusiveExecutionContext(other:),
// checkIsolated() and, from iOS 26's SDK on, isIsolatingCurrentContext(). A class passes itself in x20.
static bool checksItself(ExecutorRef executor) {
#if ENCORE_SYSTEM >= 17
    enum { CHECK = 0 };         // iOS 17 has those before it
#else
    enum { CHECK = 3 };
#endif
    const void *const *table = (const void *const *)(executor.implementation & ~(uintptr_t)7);
    uintptr_t witnesses[8];
    if (encoreSkippedWitnesses(table, witnesses, 8) <= CHECK || witnesses[CHECK] & 1) return false;
    register const void *type __asm__("x0") = object_getClass((id)executor.identity);
    register const void *conformance __asm__("x1") = table;
    register uintptr_t function __asm__("x16") = witnesses[CHECK];
    __asm__ volatile("str x20, [sp, #-16]!\n\tmov x20, %3\n\tblr x16\n\tldr x20, [sp], #16" : "+r"(type), "+r"(conformance), "+r"(function)
                     : "r"(executor.identity) : "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "x17",
                       "x30", "cc", "memory", "v0", "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v16", "v17", "v18", "v19", "v20", "v21", "v22",
                       "v23", "v24", "v25", "v26", "v27", "v28", "v29", "v30", "v31");
    return true;
}

__attribute__((visibility("default")))
bool swift_task_isCurrentExecutor(ExecutorRef executor) {
    if (!originalIsCurrent) {
        void *concurrency = dlopen("/usr/lib/swift/libswift_Concurrency.dylib", RTLD_LAZY | RTLD_NOLOAD);
        originalIsCurrent = (bool (*)(ExecutorRef))(concurrency ? dlsym(concurrency, "swift_task_isCurrentExecutor") : 0);
        // dispatch_get_current_queue is unavailable to compile against but still exported.
        currentQueue = (dispatch_queue_t (*)(void))dlsym(RTLD_DEFAULT, "dispatch_get_current_queue");
    }
    if (originalIsCurrent && originalIsCurrent(executor)) return true;
    if (!executor.identity || !executor.implementation || (executor.implementation & kDefaultActorFlag))
        return false;
#if ENCORE_SYSTEM >= 17
    if (!currentQueue) return false;
    if (isQueue(executor.identity)) {
        dispatch_queue_t asked = (dispatch_queue_t)executor.identity;
        if (currentQueue() == asked) return true;
        if (asked == dispatch_get_main_queue()) return false;
        // A queue that leads to this one counts too: a mark on it is found from there.
        dispatch_queue_set_specific(asked, asked, asked, NULL);
        return dispatch_get_specific(asked) == asked;
    }
#endif
    if (!isQueueExecutor(executor.identity)) return checksItself(executor);
    if (!currentQueue) return false;
    dispatch_queue_t queue = *(dispatch_queue_t *)((char *)executor.identity + kQueueFieldOffset);
    return queue != NULL && currentQueue() == queue;
}
