// iOS 16+ Foundation.Locale 完整兼容层（Language / LanguageCode / Region / Subdivision / Weekday / HourCycle / MeasurementSystem / NumberingSystem / IdentifierType）
// 编译参数：-module-name EncoreLocale15 -Xfrontend -module-abi-name Foundation
import Foundation

extension Locale {
    public enum IdentifierType: Sendable, Hashable {
        case bcp47
        case icu
        case cldr
    }

    public enum Weekday: String, Sendable, Hashable, Codable {
        case sunday = "sun"
        case monday = "mon"
        case tuesday = "tue"
        case wednesday = "wed"
        case thursday = "thu"
        case friday = "fri"
        case saturday = "sat"
    }

    public enum HourCycle: Sendable, Hashable, Codable {
        case zeroToEleven
        case oneToTwelve
        case zeroToTwentyThree
        case oneToTwentyFour
    }

    public struct LanguageCode: Hashable, Sendable, ExpressibleByStringLiteral, Codable {
        public enum IdentifierType: Sendable, Hashable {
            case alpha2
            case alpha3
            case bcp47
        }

        public let identifier: String

        public init(_ identifier: String) {
            self.identifier = identifier
        }

        public init(stringLiteral value: String) {
            self.identifier = value
        }

        public func identifier(_ type: Locale.EncoreLocale15::LanguageCode.IdentifierType) -> String? {
            guard !identifier.isEmpty else { return nil }
            switch type {
            case .alpha2:
                return identifier.count <= 2 ? identifier.lowercased() : String(identifier.prefix(2)).lowercased()
            case .alpha3, .bcp47:
                return identifier
            }
        }
    }

    public struct Region: Hashable, Sendable, ExpressibleByStringLiteral, Codable {
        public let identifier: String

        public init(_ identifier: String) {
            self.identifier = identifier
        }

        public init(stringLiteral value: String) {
            self.identifier = value
        }
    }

    public struct Subdivision: Hashable, Sendable, ExpressibleByStringLiteral, Codable {
        public let identifier: String

        public init(_ identifier: String) {
            self.identifier = identifier
        }

        public init(stringLiteral value: String) {
            self.identifier = value
        }
    }

    public struct MeasurementSystem: Hashable, Sendable, ExpressibleByStringLiteral, Codable {
        public let identifier: String

        public init(_ identifier: String) {
            self.identifier = identifier
        }

        public init(stringLiteral value: String) {
            self.identifier = value
        }

        public static var metric: Locale.EncoreLocale15::MeasurementSystem {
            Locale.EncoreLocale15::MeasurementSystem("metric")
        }
        public static var us: Locale.EncoreLocale15::MeasurementSystem {
            Locale.EncoreLocale15::MeasurementSystem("ussystem")
        }
        public static var uk: Locale.EncoreLocale15::MeasurementSystem {
            Locale.EncoreLocale15::MeasurementSystem("uksystem")
        }
    }

    public struct NumberingSystem: Hashable, Sendable, ExpressibleByStringLiteral, Codable {
        public let identifier: String

        public init(_ identifier: String) {
            self.identifier = identifier
        }

        public init(stringLiteral value: String) {
            self.identifier = value
        }
    }

    public struct Language: Hashable, Sendable, Codable {
        private let _identifier: String

        public init(identifier: String) {
            self._identifier = identifier
        }

        public var languageCode: Locale.EncoreLocale15::LanguageCode? {
            let trimmed = _identifier.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let comps = Locale.components(fromIdentifier: trimmed)
            if let code = comps[NSLocale.Key.languageCode.rawValue], !code.isEmpty {
                return Locale.EncoreLocale15::LanguageCode(code)
            }
            let head = trimmed.split(whereSeparator: { $0 == "_" || $0 == "-" }).first.map(String.init) ?? trimmed
            return head.isEmpty ? nil : Locale.EncoreLocale15::LanguageCode(head)
        }
    }

    public func identifier(_ type: Locale.EncoreLocale15::IdentifierType) -> String {
        switch type {
        case .bcp47:
            return self.identifier.replacingOccurrences(of: "_", with: "-")
        case .icu, .cldr:
            return self.identifier
        }
    }

    public var language: Locale.EncoreLocale15::Language {
        let id = self.identifier.isEmpty ? (self.languageCode ?? "en") : self.identifier
        return Locale.EncoreLocale15::Language(identifier: id)
    }

    public var region: Locale.EncoreLocale15::Region? {
        guard let code = self.regionCode, !code.isEmpty else { return nil }
        return Locale.EncoreLocale15::Region(code)
    }

    public var subdivision: Locale.EncoreLocale15::Subdivision? {
        return nil
    }

    public var timeZone: TimeZone? {
        return nil
    }

    public var firstDayOfWeek: Locale.EncoreLocale15::Weekday {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = self
        switch cal.firstWeekday {
        case 1: return .sunday
        case 2: return .monday
        case 3: return .tuesday
        case 4: return .wednesday
        case 5: return .thursday
        case 6: return .friday
        case 7: return .saturday
        default: return .sunday
        }
    }

    public var hourCycle: Locale.EncoreLocale15::HourCycle {
        let fmt = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: self) ?? ""
        if fmt.contains("a") {
            return .oneToTwelve
        }
        return .zeroToTwentyThree
    }

    public var measurementSystem: Locale.EncoreLocale15::MeasurementSystem {
        if self.usesMetricSystem {
            return .metric
        }
        if self.regionCode?.uppercased() == "GB" {
            return .uk
        }
        return .us
    }

    public var numberingSystem: Locale.EncoreLocale15::NumberingSystem {
        return Locale.EncoreLocale15::NumberingSystem("latn")
    }

    public var availableNumberingSystems: [Locale.EncoreLocale15::NumberingSystem] {
        return [Locale.EncoreLocale15::NumberingSystem("latn")]
    }
}
