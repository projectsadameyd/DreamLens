import SwiftUI

/// Visual tokens, specular gradients, and spring physics for DreamLens's Apple Liquid Glass studio UI.
enum LiquidGlassTheme {
    // MARK: - Studio Canvas Palette
    static let canvasBackground = Color(red: 0.035, green: 0.035, blue: 0.045)
    static let elevatedSurface = Color(red: 0.09, green: 0.095, blue: 0.12)
    static let glassTint = Color.white.opacity(0.06)
    static let glassStrongTint = Color.white.opacity(0.11)
    static let hairlineSeparator = Color.white.opacity(0.10)

    // MARK: - Optical Accents
    static let accentCyan = Color(hex: "7AD7F0")
    static let accentIris = Color(hex: "9B87F5")
    static let warmStudioGold = Color(hex: "F5C16C")
    static let successMint = Color(hex: "5CE0A8")
    static let alertCoral = Color(hex: "FF7B7B")

    // MARK: - Typography Ink
    static let primaryInk = Color.white.opacity(0.96)
    static let secondaryInk = Color.white.opacity(0.66)
    static let tertiaryInk = Color.white.opacity(0.42)

    // MARK: - Specular Rim Gradients
    static let specularBorder = LinearGradient(
        colors: [
            Color.white.opacity(0.44),
            Color.white.opacity(0.14),
            Color.white.opacity(0.04),
            Color.white.opacity(0.22)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let subtleSpecularBorder = LinearGradient(
        colors: [
            Color.white.opacity(0.26),
            Color.white.opacity(0.06),
            Color.white.opacity(0.12)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentGradient = LinearGradient(
        colors: [accentCyan, accentIris],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let proGoldGradient = LinearGradient(
        colors: [Color(hex: "FFD699"), warmStudioGold, Color(hex: "E09145")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - Ambient Backdrop Gradient
    static let studioBackdropGradient = RadialGradient(
        colors: [
            accentIris.opacity(0.18),
            accentCyan.opacity(0.07),
            canvasBackground
        ],
        center: .top,
        startRadius: 20,
        endRadius: 560
    )

    // MARK: - Motion
    static let fluidSpring = Animation.spring(response: 0.38, dampingFraction: 0.80, blendDuration: 0.12)
    static let snappyDetent = Animation.spring(response: 0.24, dampingFraction: 0.72, blendDuration: 0.06)
    static let morphSpring = Animation.interactiveSpring(response: 0.34, dampingFraction: 0.82, blendDuration: 0.1)
}
