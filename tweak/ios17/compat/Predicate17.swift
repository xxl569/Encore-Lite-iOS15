// Predicates of iOS 17.4 and 18: #Expression, predicates inside predicates, regular expressions, and descriptions of all their parts.
// Evaluated in memory they work; the database of iOS 17 cannot be asked with them, which a fetch then reports as an error.
import Foundation
import _StringProcessing

public struct Expression<each Input, Output>: Sendable {
    public let expression: any StandardPredicateExpression<Output>
    public let variable: (repeat PredicateExpressions.Variable<each Input>)
    public init(_ builder: (repeat PredicateExpressions.Variable<each Input>) -> any StandardPredicateExpression<Output>) {
        variable = (repeat PredicateExpressions.Variable<each Input>())
        expression = builder(repeat each variable)
    }
    public func evaluate(_ input: repeat each Input) throws -> Output {
        try expression.evaluate(PredicateBindings(repeat (each variable, each input)))
    }
}
extension EncorePredicate::Expression: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String { "Expression { \(expression) }" }
    public var debugDescription: String { "\(type(of: self)) { \(expression) }" }
}

extension PredicateExpressions {
    public struct ExpressionEvaluate<Transformation, each Input, Output>: PredicateExpression where Transformation: PredicateExpression, repeat each Input: PredicateExpression, Transformation.Output == EncorePredicate::Expression<repeat (each Input).Output, Output> {
        public let expression: Transformation
        public let input: (repeat each Input)
        public init(expression: Transformation, input: repeat each Input) { self.expression = expression; self.input = (repeat each input) }
        public func evaluate(_ bindings: PredicateBindings) throws -> Output {
            try expression.evaluate(bindings).evaluate(repeat (each input).evaluate(bindings))
        }
    }
    public static func build_evaluate<Transformation, each Input, Output>(_ expression: Transformation, _ input: repeat each Input) -> PredicateExpressions.EncorePredicate::ExpressionEvaluate<Transformation, repeat each Input, Output> where Transformation: PredicateExpression, repeat each Input: PredicateExpression, Transformation.Output == EncorePredicate::Expression<repeat (each Input).Output, Output> {
        .init(expression: expression, input: repeat each input)
    }
    public struct PredicateEvaluate<Condition, each Input>: PredicateExpression where Condition: PredicateExpression, repeat each Input: PredicateExpression, Condition.Output == Predicate<repeat (each Input).Output> {
        public typealias Output = Bool
        public let predicate: Condition
        public let input: (repeat each Input)
        public init(predicate: Condition, input: repeat each Input) { self.predicate = predicate; self.input = (repeat each input) }
        public func evaluate(_ bindings: PredicateBindings) throws -> Bool {
            try predicate.evaluate(bindings).evaluate(repeat (each input).evaluate(bindings))
        }
    }
    public static func build_evaluate<Condition, each Input>(_ predicate: Condition, _ input: repeat each Input) -> PredicateExpressions.EncorePredicate::PredicateEvaluate<Condition, repeat each Input> where Condition: PredicateExpression, repeat each Input: PredicateExpression, Condition.Output == Predicate<repeat (each Input).Output> {
        .init(predicate: predicate, input: repeat each input)
    }
    public struct StringContainsRegex<Subject, Regex>: PredicateExpression, CustomStringConvertible where Subject: PredicateExpression, Regex: PredicateExpression, Subject.Output: BidirectionalCollection, Regex.Output: RegexComponent, Subject.Output.SubSequence == Substring {
        public typealias Output = Bool
        public let subject: Subject
        public let regex: Regex
        public init(subject: Subject, regex: Regex) { self.subject = subject; self.regex = regex }
        public var description: String { "\(subject).contains(\(regex))" }
        public func evaluate(_ bindings: PredicateBindings) throws -> Bool { try subject.evaluate(bindings).contains(regex.evaluate(bindings)) }
    }
    @_disfavoredOverload public static func build_contains<Subject, Regex>(_ subject: Subject, _ regex: Regex) -> PredicateExpressions.EncorePredicate::StringContainsRegex<Subject, Regex> where Subject: PredicateExpression, Regex: PredicateExpression, Subject.Output: BidirectionalCollection, Regex.Output: RegexComponent, Subject.Output.SubSequence == Substring {
        .init(subject: subject, regex: regex)
    }
    public struct PredicateRegex: @unchecked Sendable, Codable, RegexComponent, CustomStringConvertible {
        public typealias RegexOutput = AnyRegexOutput
        public let stringRepresentation: String
        private let made: Regex<AnyRegexOutput>
        public var regex: Regex<AnyRegexOutput> { made }
        public var description: String { "/\(stringRepresentation)/" }
        // iOS 17 cannot tell the text of a regular expression (_literalPattern is of 18). It matches all the same; only writing it down fails.
        private let known: Bool
        public init?(_ component: some RegexComponent) { stringRepresentation = "regular expression"; known = false; made = Regex(component.regex) }
        public init(from decoder: any Decoder) throws {
            stringRepresentation = try decoder.singleValueContainer().decode(String.self)
            made = try Regex(stringRepresentation); known = true
        }
        public func encode(to encoder: any Encoder) throws {
            guard known else { throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath, debugDescription: "The text of a regular expression is not known on iOS 17")) }
            var container = encoder.singleValueContainer(); try container.encode(stringRepresentation)
        }
    }
    public static func build_Arg(_ component: some RegexComponent) -> PredicateExpressions.Value<PredicateExpressions.EncorePredicate::PredicateRegex> {
        guard let regex = PredicateExpressions.EncorePredicate::PredicateRegex(component) else { fatalError("The regular expression is not usable in a predicate") }
        return PredicateExpressions.Value(regex)          // build_Arg would be this function again
    }
}
extension PredicateExpressions.EncorePredicate::StringContainsRegex: StandardPredicateExpression where Subject: StandardPredicateExpression, Regex: StandardPredicateExpression {}
extension PredicateExpressions.EncorePredicate::StringContainsRegex: Sendable where Subject: Sendable, Regex: Sendable {}
extension PredicateExpressions.EncorePredicate::StringContainsRegex: Codable where Subject: Codable, Regex: Codable {
    public func encode(to encoder: any Encoder) throws { var container = encoder.unkeyedContainer(); try container.encode(subject); try container.encode(regex) }
    public init(from decoder: any Decoder) throws { var container = try decoder.unkeyedContainer(); subject = try container.decode(Subject.self); regex = try container.decode(Regex.self) }
}
extension PredicateExpressions.EncorePredicate::ExpressionEvaluate: CustomStringConvertible {
    public var description: String {
        var parts: [String] = []
        repeat parts.append("\(each input)")
        return "\(expression).evaluate(\(parts.joined(separator: ", ")))"
    }
}
extension PredicateExpressions.EncorePredicate::ExpressionEvaluate: StandardPredicateExpression where Transformation: StandardPredicateExpression, repeat each Input: StandardPredicateExpression {}
extension PredicateExpressions.EncorePredicate::ExpressionEvaluate: Sendable where Transformation: Sendable, repeat each Input: Sendable {}
extension PredicateExpressions.EncorePredicate::ExpressionEvaluate: Codable where Transformation: Codable, repeat each Input: Codable {
    public func encode(to encoder: any Encoder) throws { var container = encoder.unkeyedContainer(); try container.encode(expression); repeat try container.encode(each input) }
    public init(from decoder: any Decoder) throws { var container = try decoder.unkeyedContainer(); expression = try container.decode(Transformation.self); input = (repeat try container.decode((each Input).self)) }
}
extension PredicateExpressions.EncorePredicate::PredicateEvaluate: CustomStringConvertible {
    public var description: String {
        var parts: [String] = []
        repeat parts.append("\(each input)")
        return "\(predicate).evaluate(\(parts.joined(separator: ", ")))"
    }
}
extension PredicateExpressions.EncorePredicate::PredicateEvaluate: StandardPredicateExpression where Condition: StandardPredicateExpression, repeat each Input: StandardPredicateExpression {}
extension PredicateExpressions.EncorePredicate::PredicateEvaluate: Sendable where Condition: Sendable, repeat each Input: Sendable {}
extension PredicateExpressions.EncorePredicate::PredicateEvaluate: Codable where Condition: Codable, repeat each Input: Codable {
    public func encode(to encoder: any Encoder) throws { var container = encoder.unkeyedContainer(); try container.encode(predicate); repeat try container.encode(each input) }
    public init(from decoder: any Decoder) throws { var container = try decoder.unkeyedContainer(); predicate = try container.decode(Condition.self); input = (repeat try container.decode((each Input).self)) }
}
extension PredicateExpressions.SequenceMaximum: CustomStringConvertible { public var description: String { "\(elements).max()" } }
extension PredicateExpressions.SequenceMinimum: CustomStringConvertible { public var description: String { "\(elements).min()" } }
extension PredicateExpressions.Arithmetic: CustomStringConvertible { public var description: String { "(\(lhs) \(op) \(rhs))" } }
extension PredicateExpressions.CollectionIndexSubscript: CustomStringConvertible { public var description: String { "\(wrapped)[\(index)]" } }
extension PredicateExpressions.CollectionRangeSubscript: CustomStringConvertible { public var description: String { "\(wrapped)[\(range)]" } }
extension PredicateExpressions.CollectionContainsCollection: CustomStringConvertible { public var description: String { "\(base).contains(\(other))" } }
extension PredicateExpressions.Comparison: CustomStringConvertible { public var description: String { "(\(lhs) \(op) \(rhs))" } }
extension PredicateExpressions.Conditional: CustomStringConvertible { public var description: String { "(\(test) ? \(trueBranch) : \(falseBranch))" } }
extension PredicateExpressions.Conjunction: CustomStringConvertible { public var description: String { "(\(lhs) && \(rhs))" } }
extension PredicateExpressions.DictionaryKeySubscript: CustomStringConvertible { public var description: String { "\(wrapped)[\(key)]" } }
extension PredicateExpressions.DictionaryKeyDefaultValueSubscript: CustomStringConvertible { public var description: String { "\(wrapped)[\(key), default: \(self.default)]" } }
extension PredicateExpressions.Disjunction: CustomStringConvertible { public var description: String { "(\(lhs) || \(rhs))" } }
extension PredicateExpressions.FloatDivision: CustomStringConvertible { public var description: String { "(\(lhs) / \(rhs))" } }
extension PredicateExpressions.IntDivision: CustomStringConvertible { public var description: String { "(\(lhs) / \(rhs))" } }
extension PredicateExpressions.IntRemainder: CustomStringConvertible { public var description: String { "(\(lhs) % \(rhs))" } }
extension PredicateExpressions.Equal: CustomStringConvertible { public var description: String { "(\(lhs) == \(rhs))" } }
extension PredicateExpressions.Filter: CustomStringConvertible { public var description: String { "\(sequence).filter { \(variable) in \(filter) }" } }
extension PredicateExpressions.NotEqual: CustomStringConvertible { public var description: String { "(\(lhs) != \(rhs))" } }
extension PredicateExpressions.Negation: CustomStringConvertible { public var description: String { "!\(wrapped)" } }
extension PredicateExpressions.OptionalFlatMap: CustomStringConvertible { public var description: String { "\(wrapped).flatMap { \(variable) in \(transform) }" } }
extension PredicateExpressions.NilCoalesce: CustomStringConvertible { public var description: String { "(\(lhs) ?? \(rhs))" } }
extension PredicateExpressions.ForcedUnwrap: CustomStringConvertible { public var description: String { "\(inner)!" } }
extension PredicateExpressions.Range: CustomStringConvertible { public var description: String { "(\(lower) ..< \(upper))" } }
extension PredicateExpressions.ClosedRange: CustomStringConvertible { public var description: String { "(\(lower) ... \(upper))" } }
extension PredicateExpressions.RangeExpressionContains: CustomStringConvertible { public var description: String { "\(range).contains(\(element))" } }
extension PredicateExpressions.SequenceContains: CustomStringConvertible { public var description: String { "\(sequence).contains(\(element))" } }
extension PredicateExpressions.SequenceContainsWhere: CustomStringConvertible { public var description: String { "\(sequence).contains { \(variable) in \(test) }" } }
extension PredicateExpressions.SequenceAllSatisfy: CustomStringConvertible { public var description: String { "\(sequence).allSatisfy { \(variable) in \(test) }" } }
extension PredicateExpressions.StringCaseInsensitiveCompare: CustomStringConvertible { public var description: String { "\(root).caseInsensitiveCompare(\(other))" } }
extension PredicateExpressions.ConditionalCast: CustomStringConvertible { public var description: String { "(\(input) as? \(Desired.self))" } }
extension PredicateExpressions.ForceCast: CustomStringConvertible { public var description: String { "(\(input) as! \(Desired.self))" } }
extension PredicateExpressions.TypeCheck: CustomStringConvertible { public var description: String { "(\(input) is \(Desired.self))" } }
extension PredicateExpressions.UnaryMinus: CustomStringConvertible { public var description: String { "-\(wrapped)" } }
extension PredicateExpressions.KeyPath: CustomStringConvertible { public var description: String { "\(root).\(keyPath)" } }
extension PredicateExpressions.Value: CustomStringConvertible { public var description: String { "\(value)" } }
extension PredicateExpressions.Variable: CustomStringConvertible { public var description: String { "variable(\(key))" } }
extension PredicateExpressions.StringLocalizedStandardContains: CustomStringConvertible { public var description: String { "\(root).localizedStandardContains(\(other))" } }
extension PredicateExpressions.StringLocalizedCompare: CustomStringConvertible { public var description: String { "\(root).localizedCompare(\(other))" } }

// iOS 17 writes down predicates only, not expressions with other results. The conformance must exist, for an expression to be a value in
// a predicate; to write one down is an error the caller hears of.
extension EncorePredicate::Expression: Codable, CodableWithConfiguration {
    public typealias EncodingConfiguration = PredicateCodableConfiguration
    public typealias DecodingConfiguration = PredicateCodableConfiguration
    public func encode(to encoder: any Encoder) throws {
        throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath, debugDescription: "Expressions cannot be encoded on iOS 17"))
    }
    public init(from decoder: any Decoder) throws {
        throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Expressions cannot be decoded on iOS 17"))
    }
    public func encode(to encoder: any Encoder, configuration: PredicateCodableConfiguration) throws { try encode(to: encoder) }
    public init(from decoder: any Decoder, configuration: PredicateCodableConfiguration) throws { try self.init(from: decoder) }
}
