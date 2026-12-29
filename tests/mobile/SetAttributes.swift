// AttributedSubstring.setAttributes for a range that is the string's first "\n" (issue 59). iOS 16's own ends the process, so each case runs in one
// of its own; with "system" first it is iOS's function that is asked, to know that the case is still worth having.
import Foundation

extension AttributedSubstring {
    @_silgen_name("$encoreSetAttributes") mutating func replacement(_ attributes: AttributeContainer)
}

let texts = ["\n", "\nabc", "\n\n", "abc\n", "abc", "\n\nabc", "a\nb"]
func pieces(_ text: String) -> [Range<Int>] { (0..<text.count).flatMap { a in (a + 1...text.count).map { a..<$0 } } }

func check(_ text: String, _ piece: Range<Int>, system: Bool) -> Bool {
    var old = AttributeContainer(); old.languageIdentifier = "de"; old.link = URL(string: "https://example.invalid")
    var new = AttributeContainer(); new.languageIdentifier = "fr"
    var string = AttributedString(text, attributes: old)
    let at = { (n: Int) in string.index(string.startIndex, offsetByCharacters: n) }
    let range = at(piece.lowerBound)..<at(piece.upperBound)
    if system { string[range].setAttributes(new) } else { string[range].replacement(new) }
    guard String(string.characters) == text else { return false }
    for (n, index) in string.characters.indices.enumerated() {
        let run = string[index..<string.characters.index(after: index)], inside = piece.contains(n)
        guard run.languageIdentifier == (inside ? "fr" : "de"), (run.link == nil) == inside else { return false }
    }
    return true
}

@main struct SetAttributes {
    static func ask(_ arguments: [String]) -> Int32 {
        var argv: [UnsafeMutablePointer<CChar>?] = ([CommandLine.arguments[0]] + arguments).map { strdup($0) } + [nil], pid: pid_t = 0, status: Int32 = 0
        guard posix_spawn(&pid, CommandLine.arguments[0], nil, nil, &argv, environ) == 0 else { return -1 }
        waitpid(pid, &status, 0)
        return status
    }
    static func main() {
        let given = CommandLine.arguments
        if given.count == 5 {
            exit(check(texts[Int(given[2])!], Int(given[3])!..<Int(given[4])!, system: given[1] == "system") ? 0 : 3)
        }
        var cases = 0, ended: [String] = []
        for (n, text) in texts.enumerated() {
            for piece in pieces(text) {
                let place = ["\(n)", "\(piece.lowerBound)", "\(piece.upperBound)"]
                let status = ask(["ours"] + place)
                guard status == 0 else { print("wrong: \(text.debugDescription) \(piece): \(status)"); exit(1) }
                if ask(["system"] + place) != 0 { ended.append("\(text.debugDescription) \(piece)") }
                cases += 1
            }
        }
        print("Attributes set in \(cases) cases; iOS's own function ends in \(ended.count): \(ended.joined(separator: ", "))")
    }
}
