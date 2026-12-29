// iOS 15.6.1 _StringProcessing 核心兼容实现（-module-abi-name _StringProcessing）。
// 提供 RangeReplaceableCollection.replacing(_:with:maxReplacements:)、BidirectionalCollection.firstRange(of:)、
// 以及基于 NSRegularExpression 的 Regex / RegexComponent / Regex.Match。
import Foundation

public protocol RegexComponent<RegexOutput> {
    associatedtype RegexOutput
    var regex: Regex<RegexOutput> { get }
}

public struct Regex<Output>: RegexComponent {
    public typealias RegexOutput = Output

    private let pattern: String
    private let compiled: NSRegularExpression?

    public var regex: Regex<Output> { self }

    public init(_regexString pattern: String, version: Int) {
        _ = version
        self.pattern = pattern
        self.compiled = try? NSRegularExpression(pattern: pattern, options: [])
    }

    @dynamicMemberLookup
    public struct Match {
        public let range: Range<String.Index>
        public let output: Output

        public init(range: Range<String.Index>, output: Output) {
            self.range = range
            self.output = output
        }

        public subscript<T>(dynamicMember keyPath: KeyPath<Output, T>) -> T {
            output[keyPath: keyPath]
        }
    }

    private func makeMatch(in full: String, slice: Substring, nsRange: NSRange) -> Match? {
        guard let r = Range(nsRange, in: full) else { return nil }
        guard r.lowerBound >= slice.startIndex && r.upperBound <= slice.endIndex else { return nil }
        let matched = full[r]
        if let out = matched as? Output {
            return Match(range: r, output: out)
        }
        return nil
    }

    public func firstMatch(in string: String) throws -> Regex<Output>.Match? {
        guard let rx = compiled else { return nil }
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: string)
        guard let m = rx.firstMatch(in: string, options: [], range: nsRange) else { return nil }
        return makeMatch(in: string, slice: string[...], nsRange: m.range)
    }

    public func firstMatch(in string: Substring) throws -> Regex<Output>.Match? {
        guard let rx = compiled else { return nil }
        let base = string.base
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: base)
        guard let m = rx.firstMatch(in: base, options: [], range: nsRange) else { return nil }
        return makeMatch(in: base, slice: string, nsRange: m.range)
    }

    public func wholeMatch(in string: Substring) throws -> Regex<Output>.Match? {
        guard let rx = compiled else { return nil }
        let base = string.base
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: base)
        guard let m = rx.firstMatch(in: base, options: [.anchored], range: nsRange),
              m.range.location == nsRange.location,
              m.range.length == nsRange.length else {
            return nil
        }
        return makeMatch(in: base, slice: string, nsRange: m.range)
    }

    fileprivate func allMatchRanges(in string: String) -> [Range<String.Index>] {
        guard let rx = compiled else { return [] }
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: string)
        return rx.matches(in: string, options: [], range: nsRange).compactMap { Range($0.range, in: string) }
    }
}

extension BidirectionalCollection where Element: Comparable {
    public func firstRange<C: Collection>(of other: C) -> Range<Index>? where C.Element == Element {
        guard !other.isEmpty else {
            return startIndex..<startIndex
        }
        let target = Array(other)
        let targetCount = target.count
        var i = startIndex
        while i < endIndex {
            var j = i
            var k = 0
            while k < targetCount && j < endIndex && self[j] == target[k] {
                formIndex(after: &j)
                k += 1
            }
            if k == targetCount {
                return i..<j
            }
            formIndex(after: &i)
        }
        return nil
    }
}

extension RangeReplaceableCollection where Element: Equatable {
    public func replacing<C: Collection, Replacement: Collection>(
        _ other: C,
        with replacement: Replacement,
        maxReplacements: Int = .max
    ) -> Self where C.Element == Element, Replacement.Element == Element {
        guard maxReplacements > 0 else { return self }
        let needle = Array(other)
        var result = Self()
        if needle.isEmpty {
            var count = 0
            var i = startIndex
            while i < endIndex {
                if count < maxReplacements {
                    result.append(contentsOf: replacement)
                    count += 1
                }
                result.append(self[i])
                formIndex(after: &i)
            }
            if count < maxReplacements {
                result.append(contentsOf: replacement)
            }
            return result
        }

        let nCount = needle.count
        var replacementsDone = 0
        var i = startIndex
        while i < endIndex {
            if replacementsDone < maxReplacements {
                var j = i
                var k = 0
                while k < nCount && j < endIndex && self[j] == needle[k] {
                    formIndex(after: &j)
                    k += 1
                }
                if k == nCount {
                    result.append(contentsOf: replacement)
                    replacementsDone += 1
                    i = j
                    continue
                }
            }
            result.append(self[i])
            formIndex(after: &i)
        }
        return result
    }
}

extension RangeReplaceableCollection where SubSequence == Substring {
    public func replacing<Replacement: Collection, R: RegexComponent>(
        _ regex: R,
        with replacement: Replacement,
        maxReplacements: Int = .max
    ) -> Self where Replacement.Element == Character {
        guard maxReplacements > 0 else { return self }
        let str = String(self[startIndex..<endIndex])
        let ranges = regex.regex.allMatchRanges(in: str)
        if ranges.isEmpty { return self }
        let replStr = String(replacement)
        var out = String()
        var cursor = str.startIndex
        var count = 0
        for r in ranges {
            if count >= maxReplacements { break }
            if r.lowerBound < cursor { continue }
            out.append(contentsOf: str[cursor..<r.lowerBound])
            out.append(replStr)
            cursor = r.upperBound
            count += 1
        }
        out.append(contentsOf: str[cursor..<str.endIndex])
        return Self(out)
    }

    public func replacing<Output, Replacement: Collection, R: RegexComponent>(
        _ regex: R,
        maxReplacements: Int = .max,
        with replacement: (Regex<Output>.Match) throws -> Replacement
    ) rethrows -> Self where R.RegexOutput == Output, Replacement.Element == Character {
        guard maxReplacements > 0 else { return self }
        let str = String(self[startIndex..<endIndex])
        let ranges = regex.regex.allMatchRanges(in: str)
        if ranges.isEmpty { return self }
        var out = String()
        var cursor = str.startIndex
        var count = 0
        for r in ranges {
            if count >= maxReplacements { break }
            if r.lowerBound < cursor { continue }
            guard let matched = str[r] as? Output else { break }
            let match = Regex<Output>.Match(range: r, output: matched)
            let repl = try replacement(match)
            out.append(contentsOf: str[cursor..<r.lowerBound])
            out.append(contentsOf: repl)
            cursor = r.upperBound
            count += 1
        }
        out.append(contentsOf: str[cursor..<str.endIndex])
        return Self(out)
    }
}
