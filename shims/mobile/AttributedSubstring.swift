// `AttributedSubstring.setAttributes(_:)` for a range that is the string's first "\n". iOS 16 looks for the paragraph before it and ends
// the app (Claude, opening a conversation: issue 59). The patcher renames the apps' import to this. Found by qnblackcat (pull request 78).
import Foundation

extension AttributedSubstring {
    @_silgen_name("$encoreSetAttributes")
    public mutating func encoreSetAttributes(_ attributes: AttributeContainer) {
        // One character has one run. Taking away what it has and adding the new ones does not look for paragraphs.
        if startIndex == base.startIndex, characters.count == 1, characters.first == "\n", let old = runs.first?.attributes {
            replaceAttributes(old, with: attributes)
        } else {
            setAttributes(attributes)
        }
    }
}
