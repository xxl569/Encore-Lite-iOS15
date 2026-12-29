// DiscreteFormatStyle (iOS 18), as Foundation declares it: the time formats of SwiftUI refine it. Module Foundation (module-abi-name).
import Foundation

public protocol DiscreteFormatStyle<FormatInput, FormatOutput>: Foundation.FormatStyle {
    func discreteInput(before input: FormatInput) -> FormatInput?
    func discreteInput(after input: FormatInput) -> FormatInput?
    func input(before input: FormatInput) -> FormatInput?
    func input(after input: FormatInput) -> FormatInput?
}
// What it does by itself for dates, durations and numbers is in shims/modern/swift/Foundation.
