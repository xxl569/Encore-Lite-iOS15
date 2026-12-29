// The height of ChatGPT's message field (shims/subviews/RepresentableTracking.swift), on the Mac:
//   tests/mobile/representable_sizing.sh
import SwiftUI
import UIKit

@_silgen_name("encoreTrackUpdate")
func untracked(_ update: () -> Void, _ changed: () -> @Sendable () -> Void) { update() }

private var content: CGFloat = 48
@MainActor private func answer(_ proposal: ProposedViewSize) -> CGSize? {
    guard proposal != .unspecified, let width = proposal.width else { return nil }
    guard let height = proposal.height, height > 0 else { return CGSize(width: width, height: content) }
    return CGSize(width: width, height: height)     // fills what it is offered
}

// The module and type have the app's names, which is what the fix goes by. The app's type is generic too.
struct Model {}
struct MessageInputUITextViewRepresentable<ViewModel>: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { UIView() }
    func updateUIView(_ view: UIView, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? { answer(proposal) }
    static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs { encoreMake(view: view, inputs: inputs) }
}
struct OtherField: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { UIView() }
    func updateUIView(_ view: UIView, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? { answer(proposal) }
    static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs { encoreMake(view: view, inputs: inputs) }
}

@main @MainActor struct RepresentableSizing {
    static func height(_ view: some View, offered: CGFloat) -> CGFloat {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: offered)).height
    }
    static func main() {
        func expect(_ got: CGFloat, _ wanted: CGFloat, _ what: String) {
            print(got == wanted ? "ok  " : "FAIL", what, got)
            if got != wanted { exit(1) }
        }
        for offered: CGFloat in [48, 96, 144, 192, 500] {
            expect(height(MessageInputUITextViewRepresentable<Model>(), offered: offered), 48, "field offered \(offered)")
        }
        expect(height(OtherField(), offered: 144), 144, "another view still fills")
        content = 400
        expect(height(MessageInputUITextViewRepresentable<Model>(), offered: 144), 144, "long text stays within the offer")
        expect(height(MessageInputUITextViewRepresentable<Model>(), offered: 500), 400, "long text grows")
    }
}
