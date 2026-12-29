// iOS 17.4: a web sign-in that a web address of the app's own can end too. iOS 17.0 has the type and not this function.
import AuthenticationServices
import SwiftUI
import _AuthenticationServices_SwiftUI

@MainActor private final class EncoreWebAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {
    static var active: Set<EncoreWebAnchor> = []
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.keyWindow ?? UIWindow()
    }
}

extension WebAuthenticationSession {
    @MainActor public func authenticate(using url: URL, callback: ASWebAuthenticationSession.Callback, preferredBrowserSession: BrowserSession? = nil,
                                        additionalHeaderFields: [String: String]) async throws -> URL {
        // The type tells nothing about itself: it is compared by its bytes.
        let isEphemeral = preferredBrowserSession.map { given in
            withUnsafeBytes(of: given) { a in withUnsafeBytes(of: BrowserSession.ephemeral) { b in a.elementsEqual(b) } }
        } ?? false
        let anchor = EncoreWebAnchor()
        EncoreWebAnchor.active.insert(anchor)
        defer { EncoreWebAnchor.active.remove(anchor) }
        var session: ASWebAuthenticationSession?
        defer { session = nil }
        return try await withCheckedThrowingContinuation { continuation in
            let made = ASWebAuthenticationSession(url: url, callback: callback) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? ASWebAuthenticationSessionError(.canceledLogin)) }
            }
            made.presentationContextProvider = anchor
            made.prefersEphemeralWebBrowserSession = isEphemeral
            if !additionalHeaderFields.isEmpty, made.responds(to: NSSelectorFromString("setAdditionalHeaderFields:")) { made.setValue(additionalHeaderFields, forKey: "additionalHeaderFields") }
            session = made
            if !made.start() { made.cancel() }
        }
    }
}
