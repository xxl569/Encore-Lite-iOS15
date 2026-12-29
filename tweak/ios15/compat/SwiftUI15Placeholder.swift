// iOS 17 SwiftUI animation(_:body:) 与 keyframeAnimator 兼容层（独立模块规避 -module-abi-name SwiftUI 下 PlaceholderContentView/Keyframes 冲突与 ICE）
import SwiftUI

public struct PlaceholderContentView<Value> {
    public init() {}
}

public protocol Keyframes<Value> {
    associatedtype Value
}

extension View {
    @_silgen_name("$s7SwiftUI4ViewPAAE9animation_4bodyQrAA9AnimationVSg_qd__AA018PlaceholderContentC0VyxGXEtAaBRd__lF")
    public func encore15AnimationBody<V: View>(
        _ animation: Animation?,
        @ViewBuilder body: (EncorePlaceholder15.PlaceholderContentView<Self>) -> V
    ) -> some View {
        self
    }

    @_silgen_name("$s7SwiftUI4ViewPAAE16keyframeAnimator12initialValue7trigger7content9keyframesQrqd___qd_0_qd_1_AA018PlaceholderContentC0VyxG_qd__tYbcqd_2_qd__ct0G0Qyd_2_Rsd__SQRd_0_AaBRd_1_AA9KeyframesRd_2_r2_lF")
    public func encore15KeyframeTrigger<Value>(
        initialValue: Value,
        trigger: some Equatable,
        @ViewBuilder content: @escaping @Sendable (EncorePlaceholder15.PlaceholderContentView<Self>, Value) -> some View,
        keyframes: @escaping (Value) -> some EncorePlaceholder15.Keyframes<Value>
    ) -> some View {
        self
    }

    @_silgen_name("$s7SwiftUI4ViewPAAE16keyframeAnimator12initialValue9repeating7content9keyframesQrqd___Sbqd_0_AA018PlaceholderContentC0VyxG_qd__tYbcqd_1_qd__ct0G0Qyd_1_Rsd__AaBRd_0_AA9KeyframesRd_1_r1_lF")
    public func encore15KeyframeRepeat<Value>(
        initialValue: Value,
        repeating: Bool = true,
        @ViewBuilder content: @escaping @Sendable (EncorePlaceholder15.PlaceholderContentView<Self>, Value) -> some View,
        keyframes: @escaping (Value) -> some EncorePlaceholder15.Keyframes<Value>
    ) -> some View {
        self
    }
}
