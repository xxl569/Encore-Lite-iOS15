import PhotosUI
import SwiftUI

// .continuous and .continuousAndOrdered are iOS 17's: without them an app calls nothing and ends as its picker opens (LINUX DO,
// issue 107, and Meta AI). iOS 16's picker reports once, at the end, so they are .default and .ordered here, as in PhotosPickerCases.s. A file of its own, as PhotosPicker.h, which
// PhotosPickerStyle.swift is compiled with, cannot be read together with PhotosUI. Module _PhotosUI_SwiftUI.
extension PhotosPickerSelectionBehavior {
    @_silgen_name("$s015_PhotosUI_SwiftB00A23PickerSelectionBehaviorV10continuousACvgZ")
    public static func encoreContinuous() -> PhotosPickerSelectionBehavior { .default }
    @_silgen_name("$s015_PhotosUI_SwiftB00A23PickerSelectionBehaviorV20continuousAndOrderedACvgZ")
    public static func encoreContinuousAndOrdered() -> PhotosPickerSelectionBehavior { .ordered }
}
