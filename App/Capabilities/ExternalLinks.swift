import UIKit

/// `openExternal`, and the navigation policy's exit to Safari. Only schemes a system app
/// answers; anything else is refused rather than handed to whatever claims it.
enum ExternalLinks {
    static let allowedSchemes: Set<String> = ["http", "https", "mailto", "tel", "sms"]

    @MainActor
    static func open(_ url: URL) throws {
        guard let scheme = url.scheme?.lowercased(), allowedSchemes.contains(scheme) else {
            throw BridgeError.badParams
        }
        UIApplication.shared.open(url)
    }
}
