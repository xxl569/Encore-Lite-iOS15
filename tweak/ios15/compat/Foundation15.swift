// iOS 16+ Foundation URL / URLComponents 常用扩展兼容实现
// 编译参数：-module-name EncoreFoundation15 -Xfrontend -module-abi-name Foundation
import Foundation

extension URL {
    public enum DirectoryHint: Sendable, Hashable {
        case isDirectory
        case notDirectory
        case checkFileSystem
        case inferFromPath
    }

    public static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents", isDirectory: true)
    }

    public static var temporaryDirectory: URL {
        FileManager.default.temporaryDirectory
    }

    public func appending<S: StringProtocol>(path: S, directoryHint: URL.EncoreFoundation15::DirectoryHint = .inferFromPath) -> URL {
        let str = String(path)
        switch directoryHint {
        case .isDirectory:
            return appendingPathComponent(str, isDirectory: true)
        case .notDirectory:
            return appendingPathComponent(str, isDirectory: false)
        case .checkFileSystem, .inferFromPath:
            return str.hasSuffix("/") ? appendingPathComponent(str, isDirectory: true) : appendingPathComponent(str)
        }
    }

    public func appending<S: StringProtocol>(component: S, directoryHint: URL.EncoreFoundation15::DirectoryHint = .inferFromPath) -> URL {
        appending(path: component, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(path: S, directoryHint: URL.EncoreFoundation15::DirectoryHint = .inferFromPath) {
        self = appending(path: path, directoryHint: directoryHint)
    }

    public func path(percentEncoded: Bool = true) -> String {
        if percentEncoded {
            return path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        }
        return path
    }

    public func host(percentEncoded: Bool = true) -> String? {
        guard let h = host else { return nil }
        return percentEncoded ? (h.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed) ?? h) : h
    }

    public func user(percentEncoded: Bool = true) -> String? {
        guard let u = user else { return nil }
        return percentEncoded ? (u.addingPercentEncoding(withAllowedCharacters: .urlUserAllowed) ?? u) : u
    }

    public func password(percentEncoded: Bool = true) -> String? {
        guard let p = password else { return nil }
        return percentEncoded ? (p.addingPercentEncoding(withAllowedCharacters: .urlPasswordAllowed) ?? p) : p
    }

    public init?(string: __shared String, encodingInvalidCharacters: Bool) {
        if let direct = URL(string: string) {
            self = direct
            return
        }
        if encodingInvalidCharacters,
           let encoded = string.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let fallback = URL(string: encoded) {
            self = fallback
            return
        }
        return nil
    }
}

extension URLComponents {
    public var encodedHost: String? {
        get { host }
        set { host = newValue }
    }

    public init?(string: __shared String, encodingInvalidCharacters: Bool) {
        if let direct = URLComponents(string: string) {
            self = direct
            return
        }
        if encodingInvalidCharacters,
           let encoded = string.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let fallback = URLComponents(string: encoded) {
            self = fallback
            return
        }
        return nil
    }
}

public struct LocalizedStringResource: Sendable, ExpressibleByStringLiteral, Equatable, Hashable {
    public enum BundleDescription: @unchecked Sendable {
        case main
        case forClass(AnyClass)
        case atURL(URL)
    }

    public let key: String
    public var table: String?
    public var locale: Locale
    public var bundle: EncoreFoundation15::LocalizedStringResource.BundleDescription

    public init(stringLiteral value: String) {
        self.key = value
        self.table = nil
        self.locale = .current
        self.bundle = .main
    }

    public init(
        _ keyAndValue: String.LocalizationValue,
        table: String? = nil,
        locale: Locale = .current,
        bundle: EncoreFoundation15::LocalizedStringResource.BundleDescription = .main,
        comment: StaticString? = nil
    ) {
        self.key = String(describing: keyAndValue)
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    public static func == (lhs: EncoreFoundation15::LocalizedStringResource, rhs: EncoreFoundation15::LocalizedStringResource) -> Bool {
        lhs.key == rhs.key && lhs.table == rhs.table && lhs.locale == rhs.locale
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(key)
        hasher.combine(table)
        hasher.combine(locale)
    }
}
