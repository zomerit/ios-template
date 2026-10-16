import StoreKit

/// Where this copy of the app came from (RFC 0135 §6.1, `info().channel`): Apple reports a
/// TestFlight install as its sandbox environment, an App Store install as production, and a build
/// run from Xcode as `xcode`. Read once — it cannot change while the app runs.
enum Channel {
    private static var cached: String?

    @MainActor
    static func current() async -> String {
        if let cached { return cached }
        let value: String
        do {
            switch try await AppTransaction.shared {
            case .verified(let transaction), .unverified(let transaction, _):
                switch transaction.environment {
                case .production: value = "app-store"
                case .sandbox: value = "testflight"
                default: value = "development"
                }
            }
        } catch {
            value = "development"
        }
        cached = value
        return value
    }
}
