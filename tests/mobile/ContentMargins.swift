import PhotosUI
import SwiftUI
import UIKit

// contentMargins on a scroll view, and outside of what has a fixed size (issue 95); a navigation stack without a background (issue 93);
// the selection behavior LINUX DO asks for (issue 107).
private struct Plain: View {
    let margin: CGFloat
    var body: some View {
        // The fixed frame inside is what nearly every list has: it must not count.
        ScrollView { Color.blue.frame(width: 120, height: 900).scaleEffect(0.9) }.contentMargins(.bottom, margin, for: .scrollContent)
    }
}
private struct Fixed: View {
    let margin: CGFloat?
    var body: some View {
        VStack(spacing: 0) {
            let list = ScrollView { Color.blue.frame(width: 120, height: 900) }.frame(height: 200).scaleEffect(1).mask(Rectangle())
            if let margin { list.contentMargins(.bottom, margin, for: .scrollContent) } else { list }
            Color.red.frame(height: 50)
        }
    }
}
private struct Stack: View {
    var body: some View {
        ZStack {
            Color.green.ignoresSafeArea()
            NavigationStack { Text("Above").containerBackground(.clear, for: .navigation) }
        }
    }
}

@main struct ContentMargins {
    @MainActor static func main() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        func all<T: UIView>(_ type: T.Type, in view: UIView) -> [T] { (view as? T).map { [$0] } ?? [] + view.subviews.flatMap { all(type, in: $0) } }
        func show<V: View>(_ view: V) -> UIView {
            let host = UIHostingController(rootView: view)
            window.rootViewController = host
            window.isHidden = false
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            return host.view
        }
        var wrong: Int32 = 0
        func verify(_ name: String, _ ok: Bool, _ seen: Any) { print(ok ? "ok" : "WRONG", name, seen); if !ok { wrong += 1 } }

        func inset(_ margin: CGFloat) -> CGFloat { all(UIScrollView.self, in: show(Plain(margin: margin))).first?.adjustedContentInset.bottom ?? -1 }
        let without = inset(0), with = inset(70)
        verify("Margin of a scroll view", abs(with - without - 70) < 1, (without, with))

        func place(_ margin: CGFloat?) -> CGRect {
            let root = show(Fixed(margin: margin))
            return all(UIScrollView.self, in: root).first.map { $0.convert($0.bounds, to: root) } ?? .null
        }
        let plain = place(nil), margins = place(184)
        verify("Margin outside a fixed frame", !plain.isNull && plain == margins, (plain, margins))

        let root = show(Stack())
        let covers = all(UIView.self, in: root).filter { $0.bounds.width >= 300 && $0.bounds.height >= 400 }
        func isOpaque(_ view: UIView) -> Bool { (view.backgroundColor?.cgColor.alpha ?? 0) > 0 && String(describing: type(of: view)).contains("HostingView") && view !== root }
        func below(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(below) }
        verify("Clear navigation stack", !below(root).contains(where: isOpaque), covers.count)

        let live = PhotosPickerSelectionBehavior.continuous
        verify("PhotosPicker, continuous", live == .default, live)
        exit(wrong)
    }
}
