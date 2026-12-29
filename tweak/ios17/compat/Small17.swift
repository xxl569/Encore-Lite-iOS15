// Single functions of iOS 18 in several frameworks, under their own names.
import AVFoundation
import CoreML
import Foundation

extension FloatingPointFormatStyle.Currency {
    // iOS 17's style has nowhere to keep a notation: the whole amount is written.
    @_silgen_name("$s10Foundation24FloatingPointFormatStyleV8CurrencyV8notationyAEyx_GAA06NumberdE13ConfigurationO8NotationVF")
    public func encoreNotation(_ notation: NumberFormatStyleConfiguration.Notation) -> FloatingPointFormatStyle<Value>.Currency { self }
}

extension AVMutableComposition {
    @_silgen_name("$sSo20AVMutableCompositionC12AVFoundationE15insertTimeRange_2of2at9isolationySo06CMTimeF0a_So7AVAssetCSo0J0aScA_pSgYitYaKF")
    public final func encoreInsert(_ timeRange: CMTimeRange, of asset: AVAsset, at time: CMTime, isolation: isolated (any Actor)?) async throws {
        let tracks = try await asset.load(.tracks)
        for track in tracks { _ = try await track.load(.timeRange, .segments, .isEnabled) }
        try { try insertTimeRange(timeRange, of: asset, at: time) }()
    }
}
