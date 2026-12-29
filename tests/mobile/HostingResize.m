// A layout can repeatedly switch between two proposed sizes within one commit.
// Build with HostingLayout.m, UIKit and Foundation. No window or scene required.
#import <UIKit/UIKit.h>
#include <stdio.h>

extern void encoreTrackHostingLayout(UIView *);

@interface ResizingHostingView : UIView
@property(nonatomic) NSUInteger layouts, requests;
@end

@implementation ResizingHostingView
- (void)setNeedsLayout { self.requests++; }
- (void)layoutSubviews { self.layouts++; [self setNeedsLayout]; }
@end

int main(void) {
    @autoreleasepool {
        ResizingHostingView *view = [[ResizingHostingView alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
        encoreTrackHostingLayout(view);
        for (int i = 0; i < 100; ++i) {
            view.bounds = CGRectMake(0, 0, 320, 480 + (i & 1));
            [view layoutSubviews];
        }
        printf("Alternating heights: %lu layouts\n", (unsigned long)view.layouts);
        if (view.layouts < 2 || view.layouts > 12) return 1;
        NSUInteger before = view.requests;
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        if (view.requests != before + 1) return 2;
        before = view.layouts;
        [view layoutSubviews];
        if (view.layouts != before + 1) return 3;
        for (int i = 0; i < 100; ++i) [view layoutSubviews];
        if (view.layouts != before + 4) return 4;
        view.bounds = CGRectMake(0, 0, 480, 320);
        [view layoutSubviews];
        if (view.layouts != before + 5) return 5;
        ResizingHostingView *untracked = [[ResizingHostingView alloc] initWithFrame:view.bounds];
        for (int i = 0; i < 100; ++i) [untracked layoutSubviews];
        if (untracked.layouts != 100) return 6;
    }
    return 0;
}
