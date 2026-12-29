// FinanceKit.AuthorizationStatus, which iOS 17.0 lacks. The status is never asked for: compat/Finance17.c.
public enum AuthorizationStatus: Hashable, Sendable, Codable { case notDetermined, denied, authorized }
