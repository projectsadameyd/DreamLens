import UIKit

/// Centralized tactile feedback helper for studio dials, slider detents, and pipeline milestones.
@MainActor
enum HapticsManager {
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private static let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private static let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func selection() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    static func detent() {
        rigidImpact.prepare()
        rigidImpact.impactOccurred(intensity: 0.55)
    }

    static func zeroCrossing() {
        mediumImpact.prepare()
        mediumImpact.impactOccurred(intensity: 0.85)
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator: UIImpactFeedbackGenerator
        switch style {
        case .light: generator = lightImpact
        case .medium: generator = mediumImpact
        case .rigid: generator = rigidImpact
        default: generator = UIImpactFeedbackGenerator(style: style)
        }
        generator.prepare()
        generator.impactOccurred()
    }

    static func success() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    static func warning() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
    }

    static func error() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.error)
    }
}
