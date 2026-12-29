#include "../../shims/uikit/Eligibility.h"
#include <assert.h>
#include <stdio.h>

#define BASE "/var/containers/Bundle/Application/01234567-89AB-CDEF-0123-456789abcdef/"
int main(void) {
    assert(encore_application_path(BASE "Demo.app/Demo"));
    assert(encore_application_path("/private" BASE "With Spaces.app/App Name"));
    const char *paths[] = {
        NULL, "", "/Applications/SpringBoard.app/SpringBoard", "/usr/libexec/appstored",
        "/System/Library/CoreServices/SpringBoard.app/SpringBoard",
        "/var/containers/Bundle/Application/wrong/Demo.app/Demo",
        BASE "Demo.app/PlugIns/Widget.appex/Widget", BASE "App.appex/Widget",
        BASE "Demo.app/Frameworks/Framework", BASE "Demo.app/", BASE "App.app/.."
    };
    for (unsigned i = 0; i < sizeof paths / sizeof *paths; ++i)
        assert(!encore_application_path(paths[i]));
    assert(encore_bundle_executable(BASE "Demo.app/PlugIns/Widget.appex/Widget", true));
    assert(encore_bundle_executable("/private" BASE "My App.app/PlugIns/My Widget.appex/My Widget", true));
    assert(!encore_bundle_executable(BASE "Demo.app/Demo", true));
    assert(!encore_bundle_executable(BASE "Demo.app/PlugIns/.appex/Widget", true));
    assert(!encore_bundle_executable(BASE "Demo.app/PlugIns/Widget.appex/../Widget", true));
    assert(!encore_bundle_executable(BASE "Demo.app/Frameworks/Widget.appex/Widget", true));
    const char *widget = BASE "Demo.app/PlugIns/Widget.appex/Widget";
    assert(encore_extension_framework(widget, "/private" BASE "Demo.app/Frameworks/Views.framework/Views"));
    assert(encore_extension_framework("/private" BASE "Demo.app/PlugIns/Widget.appex/Widget",
                                      BASE "Demo.app/Frameworks/Views.framework/Views"));
    assert(!encore_extension_framework(widget, BASE "Other.app/Frameworks/Views.framework/Views"));
    assert(!encore_extension_framework(widget, BASE "Demo.app/Frameworks/../Views.framework/Views"));
    assert(!encore_extension_framework(widget, BASE "Demo.app/Frameworks/Views.framework/.."));
    assert(!encore_extension_framework(widget, BASE "Demo.app/Frameworks/Views.framework/Views/sub"));
    assert(!encore_extension_framework(widget, "/System/Library/Frameworks/WidgetKit.framework/WidgetKit"));
    assert(!encore_extension_framework(BASE "Demo.app/Demo", BASE "Demo.app/Frameworks/Views.framework/Views"));
    const uint32_t host = encore_target_version("16.3.1");
    assert(host == 0x00100301);
    assert(encore_target_version("16.4") == 0x00100400);
    assert(encore_target_version("65535.255.255") == UINT32_MAX);
    assert(encore_eligible(host, "com.stably.orca.mobile", "APPL", "16.4"));
    assert(encore_eligible(host, "io.theorca.app", "APPL", "16.4.0"));
    assert(encore_eligible(host, "org.example.demo", "APPL", "16.3.2"));
    assert(!encore_eligible(host, "org.example.demo", "APPL", "16.3.1"));
    assert(!encore_eligible(host, "org.example.demo", "APPL", "16.0"));
    assert(!encore_eligible(0x00100400, "com.stably.orca.mobile", "APPL", "16.4"));
    const char *invalid[] = {NULL, "", "17beta", "-18", "17.", "17..1",
                             "0.17", " 18", "17.1.2.3", "18.0.", "65536", "27.0beta",
                             "17.256", "18.0.257", "000000017", "17.00000"};
    for (unsigned i = 0; i < sizeof invalid / sizeof *invalid; ++i)
        assert(!encore_target_version(invalid[i]));
    assert(encore_eligible(host, "org.example.demo", "APPL", "17"));
    assert(encore_eligible(host, "org.example.demo", "APPL", "18.2"));
    assert(encore_eligible(host, "org.example.demo", "APPL", "26.1.4"));
    assert(!encore_eligible(host, "com.apple.TestFlight", "APPL", "18"));
    assert(encore_eligible(host, "com.openai.chat", "APPL", "18"));
    assert(!encore_eligible(host, "org.example.demo", "XPC!", "17.0"));
    assert(!encore_eligible(17u << 16, "org.example.demo", "APPL", "18.2"));
    assert(encore_eligible(15u << 16, "org.example.demo", "APPL", "18.2"));
    assert(!encore_eligible(14u << 16, "org.example.demo", "APPL", "18.2"));
    assert(!encore_eligible(host, NULL, "APPL", "18.2"));
    assert(!encore_eligible(host, "", "APPL", "18.2"));
    assert(!encore_eligible(host, "org.example.demo", NULL, "18.2"));
    assert(encore_eligible(host, "COM.OpenAI.Chat", "APPL", "18"));
    assert(!encore_eligible(host, "CoM.ApPlE.Example", "APPL", "18"));
    assert(!encore_eligible(host, "org..example", "APPL", "18"));
    assert(!encore_eligible(host, "org.example/", "APPL", "18"));
    assert(!encore_eligible(host, "org.example.", "APPL", "18"));
    puts("Eligibility tests passed");
}
