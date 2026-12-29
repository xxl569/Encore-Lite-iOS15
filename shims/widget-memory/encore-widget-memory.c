// encore-widget-memory: hold a higher memory limit on third-party WidgetKit extensions.
//
// iOS stops a widget extension at 30 MB. A rewritten widget on iOS 16 carries the compatibility libraries and
// eagerly bound frameworks, and needs more than the same widget does on the OS it was built for (measured on
// 21 December: ChatGPT 76 MB, SoundCloud 42 MB, Brave 33 MB). RunningBoard reapplies its own limit, so the
// process cannot raise it for itself; this root daemon sets it again while such a process runs.
//
// It sleeps until launchd spawns something, then watches only widget extensions under app containers. RunningBoard sets its limit again
// whenever it wakes a widget, also one that has been there for hours, and several times in a row (measured on 28 December: a calendar
// widget four times within 0.3 s). Nothing tells of that, so their limits are read twenty times a second. That costs next to nothing; what
// took 7% of a processor until 0.5.5 was listing all processes each time (issue 136). Those are listed only after a spawn.
#include <CoreFoundation/CoreFoundation.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <sys/event.h>
#include <time.h>
#include <unistd.h>

extern int memorystatus_control(uint32_t command, int32_t pid, uint32_t flags, void *buffer, size_t buffersize);
extern int proc_listallpids(void *buffer, int buffersize);
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);

enum { SET_TASK_LIMIT = 6, GET_LIMITS = 8, LIMIT_MB = 100, MAX_PIDS = 4096, STARTUP_SECONDS = 15, AWAKE_SECONDS = 3 };
typedef struct { int32_t active; uint32_t active_attributes; int32_t inactive; uint32_t inactive_attributes; } limits;   // memorystatus_memlimit_properties_t

static bool is_widget_extension(const char *path) {
    const char *end = strstr(path, ".appex/");
    if (!end || !strstr(path, "/containers/Bundle/Application/")) return false;
    char plist[1200];
    size_t length = (size_t)(end - path) + strlen(".appex/");
    if (length + sizeof "Info.plist" > sizeof plist) return false;
    memcpy(plist, path, length);
    strcpy(plist + length, "Info.plist");
    CFURLRef url = CFURLCreateFromFileSystemRepresentation(NULL, (const UInt8 *)plist, (CFIndex)strlen(plist), false);
    CFReadStreamRef stream = url ? CFReadStreamCreateWithFile(NULL, url) : NULL;
    bool widget = false;
    if (stream && CFReadStreamOpen(stream)) {
        CFPropertyListRef info = CFPropertyListCreateWithStream(NULL, stream, 0, kCFPropertyListImmutable, NULL, NULL);
        if (info && CFGetTypeID(info) == CFDictionaryGetTypeID()) {
            CFDictionaryRef extension = CFDictionaryGetValue(info, CFSTR("NSExtension"));
            CFTypeRef point = extension && CFGetTypeID(extension) == CFDictionaryGetTypeID()
                ? CFDictionaryGetValue(extension, CFSTR("NSExtensionPointIdentifier")) : NULL;
            widget = point && CFEqual(point, CFSTR("com.apple.widgetkit-extension"));
        }
        if (info) CFRelease(info);
        CFReadStreamClose(stream);
    }
    if (stream) CFRelease(stream);
    if (url) CFRelease(url);
    return widget;
}

static int pids[MAX_PIDS], known[MAX_PIDS], widgets[MAX_PIDS];
static time_t fast_until[MAX_PIDS];  // until when each widget is looked at every few milliseconds
static int known_count, widget_count;

static time_t now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec;
}

static bool contains(const int *list, int count, int pid) {
    for (int i = 0; i < count; i++)
        if (list[i] == pid) return true;
    return false;
}

// Look at processes that appeared since the last scan. hold() drops widgets that have exited.
static void scan(void) {
    int n = proc_listallpids(pids, sizeof pids);
    if (n <= 0) return;
    if (n > MAX_PIDS) n = MAX_PIDS;
    static int still[MAX_PIDS];
    int still_count = 0;
    for (int i = 0; i < n; i++) {
        char path[1024];
        if (contains(known, known_count, pids[i])) { still[still_count++] = pids[i]; continue; }
        if (proc_pidpath(pids[i], path, sizeof path) <= 0) continue;
        // A process that has not executed its image yet has launchd's path, or xpcproxy's (which launchd starts to
        // become an extension): leave it to be looked at again, or a widget scanned too early is never raised.
        if (!strcmp(path, "/sbin/launchd") || !strcmp(path, "/usr/libexec/xpcproxy")) continue;
        still[still_count++] = pids[i];
        if (is_widget_extension(path) && widget_count < MAX_PIDS && !contains(widgets, widget_count, pids[i])) {
            fast_until[widget_count] = now() + STARTUP_SECONDS;
            widgets[widget_count++] = pids[i];
        }
    }
    memcpy(known, still, (size_t)still_count * sizeof *still);
    known_count = still_count;
}

// Raises the limit of every widget whose limit is not ours. Whether one of them has just started, or was just woken: then it grows
// fast, and the system sets its own limit again and again.
static bool hold(void) {
    bool fast = false;
    int alive = 0;
    const time_t t = now();
    for (int i = 0; i < widget_count; i++) {
        limits l = {0};
        if (memorystatus_control(GET_LIMITS, widgets[i], 0, &l, sizeof l)) {
            if (errno == ESRCH) continue;                       // it has exited
            memorystatus_control(SET_TASK_LIMIT, widgets[i], LIMIT_MB, NULL, 0);
        } else if (l.active != LIMIT_MB || l.inactive != LIMIT_MB) {
            memorystatus_control(SET_TASK_LIMIT, widgets[i], LIMIT_MB, NULL, 0);
            if (fast_until[i] < t + AWAKE_SECONDS) fast_until[i] = t + AWAKE_SECONDS;
        }
        fast |= t < fast_until[i];
        fast_until[alive] = fast_until[i];
        widgets[alive++] = widgets[i];
    }
    widget_count = alive;
    return fast;
}

int main(void) {
    int queue = kqueue();
    struct kevent change;
    EV_SET(&change, 1, EVFILT_PROC, EV_ADD | EV_CLEAR, NOTE_FORK, 0, NULL);
    bool events = queue >= 0 && kevent(queue, &change, 1, NULL, 0, NULL) == 0;
    int64_t scan_at = 0, settled_at = 0;        // in milliseconds: when to list the processes next, and until when, while a new image comes up
    for (;;) {
        struct timespec t;
        clock_gettime(CLOCK_MONOTONIC, &t);
        const int64_t ms = (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
        const bool settling = !events || ms < settled_at;
        if (ms >= scan_at && (settling || !scan_at)) {
            scan();
            scan_at = ms + (events ? 50 : 250);
        }
        const bool fast = hold();
        // Without a widget and with nothing coming up there is nothing to do until the next spawn.
        const int pause = fast ? 3 : widget_count || settling ? 50 : 0;
        if (!events) {
            usleep(pause * 1000);
            continue;
        }
        struct timespec wait = {0, pause * 1000000L};
        struct kevent event;
        int result = kevent(queue, NULL, 0, &event, 1, pause ? &wait : NULL);
        if (result < 0 && errno == EINTR) continue;
        if (result < 0 || (result > 0 && (event.flags & (EV_ERROR | EV_EOF)))) {
            close(queue);
            events = false;
        } else if (result > 0) {
            clock_gettime(CLOCK_MONOTONIC, &t);
            settled_at = (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000 + 3000;
            scan_at = 1;                        // at once
        }
    }
}
