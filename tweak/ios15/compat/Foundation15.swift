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

    public mutating func append<S: StringProtocol>(path: S, directoryHint: URL.EncoreFoundation15::DirectoryHint = .inferFromPath) {
        self = appending(path: path, directoryHint: directoryHint)
    }

    public func path(percentEncoded: Bool = true) -> String {
        if percentEncoded {
            return path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        }
        return path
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
