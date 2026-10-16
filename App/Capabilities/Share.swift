import UIKit

/// `share` — the system share sheet (RFC 0135 §6.1). Resolves whether the person shared.
@MainActor
enum Share {
    static func present(url: URL?, text: String?, title: String?) async -> Bool {
        var items: [Any] = []
        if let text, !text.isEmpty { items.append(text) }
        if let url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") { items.append(url) }
        guard !items.isEmpty, let presenter = topViewController() else { return false }

        return await withCheckedContinuation { continuation in
            let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let title { sheet.setValue(title, forKey: "subject") } // the email subject, when mailed
            sheet.completionWithItemsHandler = { _, completed, _, _ in continuation.resume(returning: completed) }
            // iPad presents it as a popover, which needs an anchor.
            sheet.popoverPresentationController?.sourceView = presenter.view
            sheet.popoverPresentationController?.sourceRect = CGRect(
                x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0
            )
            presenter.present(sheet, animated: true)
        }
    }

    static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
