import SwiftUI

public struct PlaceholderContentView<Value> {
  public init() {}
}

public protocol Keyframes<Value> {
  associatedtype Value
}

extension View {
  @_silgen_name("$s7SwiftUI4ViewPAAE9animation_4bodyQrAA9AnimationVSg_qd__AA018PlaceholderContentC0VyxGXEtAaBRd__lF")
  public func _enc_animation<V: View>(_ animation: Animation?, @ViewBuilder body: (PlaceholderContentView<Self>) -> V) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE11transaction_4bodyQryAA11TransactionVzc_qd__AA018PlaceholderContentC0VyxGXEtAaBRd__lF")
  public func _enc_transaction<V: View>(_ transform: @escaping (inout Transaction) -> Void, @ViewBuilder body: (PlaceholderContentView<Self>) -> V) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE18accessibilityLabel7contentQrqd__AA018PlaceholderContentC0VyxGXE_tAaBRd__lF")
  public func _enc_accessibilityLabelContent<V: View>(content: (PlaceholderContentView<Self>) -> V) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE13phaseAnimator_7trigger7content9animationQrqd_0__qd_1_qd_2_AA018PlaceholderContentC0VyxG_qd__tcAA9AnimationVSgqd__ctSQRd__7ElementQyd_0_Rsd__STRd_0_SQRd_1_AaBRd_2_r2_lF")
  public func _enc_phaseAnimator<Phase: Equatable>(_ phases: some Sequence<Phase>, trigger: some Equatable, @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> some View, animation: @escaping (Phase) -> Animation? = { _ in .default }) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE16keyframeAnimator12initialValue7trigger7content9keyframesQrqd___qd_0_qd_1_AA018PlaceholderContentC0VyxG_qd__tYbcqd_2_qd__ct0G0Qyd_2_Rsd__SQRd_0_AaBRd_1_AA9KeyframesRd_2_r2_lF")
  public func _enc_keyframeAnimatorTrigger<Value>(initialValue: Value, trigger: some Equatable, @ViewBuilder content: @escaping @Sendable (PlaceholderContentView<Self>, Value) -> some View, keyframes: @escaping (Value) -> some Keyframes<Value>) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE16keyframeAnimator12initialValue9repeating7content9keyframesQrqd___Sbqd_0_AA018PlaceholderContentC0VyxG_qd__tYbcqd_1_qd__ct0G0Qyd_1_Rsd__AaBRd_0_AA9KeyframesRd_1_r1_lF")
  public func _enc_keyframeAnimatorRepeating<Value>(initialValue: Value, repeating: Bool = true, @ViewBuilder content: @escaping @Sendable (PlaceholderContentView<Self>, Value) -> some View, keyframes: @escaping (Value) -> some Keyframes<Value>) -> some View {
    return self
  }
}
extension View {
  @_silgen_name("$s7SwiftUI4ViewPAAE17toolbarVisibility_3forQrAA0E0O_AA16ToolbarPlacementVdtF")
  public func _enc_toolbarVisibility(_ visibility: Visibility, for placements: ToolbarPlacement...) -> some View {
    return self
  }

  @_silgen_name("$s7SwiftUI4ViewPAAE27toolbarBackgroundVisibility_3forQrAA0F0O_AA16ToolbarPlacementVdtF")
  public func _enc_toolbarBackgroundVisibility(_ visibility: Visibility, for placements: ToolbarPlacement...) -> some View {
    return self
  }
}
