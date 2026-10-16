import UIKit

/// `haptic` — named kinds (RFC 0094 §5.7, RFC 0135 §6.2). A page asks for a kind, not a pattern,
/// so the mapping can follow the platform's conventions without a web release. The generators
/// honour the person's System Haptics setting by themselves.
@MainActor
enum Haptics {
    private static var impacts: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]
    private static let notification = UINotificationFeedbackGenerator()
    private static let selection = UISelectionFeedbackGenerator()

    static func play(_ kind: String) throws {
        switch kind {
        case "light": impact(.light)
        case "medium": impact(.medium)
        case "heavy": impact(.heavy)
        case "soft": impact(.soft)
        case "rigid": impact(.rigid)
        case "selection":
            selection.selectionChanged()
            selection.prepare()
        case "success": notify(.success)
        case "warning": notify(.warning)
        case "error": notify(.error)
        default:
            throw BridgeError.unsupported
        }
    }

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = impacts[style] ?? UIImpactFeedbackGenerator(style: style)
        impacts[style] = generator
        generator.impactOccurred()
        generator.prepare() // the next tap of the same kind starts without latency
    }

    private static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notification.notificationOccurred(type)
        notification.prepare()
    }
}
