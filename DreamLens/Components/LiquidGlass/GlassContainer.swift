import SwiftUI

/// Layered Apple Liquid Glass surface featuring frosted material, subtle refractive tint,
/// directional specular rim highlight, and soft ambient elevation shadow.
struct GlassContainer<Content: View>: View {
    var cornerRadius: CGFloat = 24
    var padding: CGFloat = 14
    var intensity: Double = 1.0
    var interactiveGlow: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .liquidGlass(
                cornerRadius: cornerRadius,
                intensity: intensity,
                interactiveGlow: interactiveGlow
            )
    }
}

/// ViewModifier applying the Liquid Glass layered material + specular rim to any shape or container.
struct LiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var intensity: Double = 1.0
    var interactiveGlow: Bool = false
    var tint: Color = LiquidGlassTheme.glassTint

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(tint.opacity(intensity))
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.11 * intensity),
                                Color.white.opacity(0.02 * intensity),
                                Color.black.opacity(0.16 * intensity)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    if interactiveGlow {
                        shape.fill(
                            RadialGradient(
                                colors: [
                                    LiquidGlassTheme.accentCyan.opacity(0.18),
                                    LiquidGlassTheme.accentIris.opacity(0.06),
                                    Color.clear
                                ],
                                center: .topLeading,
                                startRadius: 4,
                                endRadius: 180
                            )
                        )
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    interactiveGlow
                        ? LiquidGlassTheme.specularBorder
                        : LiquidGlassTheme.subtleSpecularBorder,
                    lineWidth: interactiveGlow ? 1.15 : 0.9
                )
            }
            .overlay(alignment: .top) {
                // Crisp specular top caustic highlight line
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.clear,
                                Color.white.opacity(0.32 * intensity),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 0.75)
                    .padding(.horizontal, cornerRadius * 0.6)
                    .padding(.top, 0.5)
                    .allowsHitTesting(false)
            }
            .clipShape(shape)
            .shadow(color: Color.black.opacity(0.42), radius: 20, x: 0, y: 10)
            .shadow(color: LiquidGlassTheme.accentIris.opacity(interactiveGlow ? 0.18 : 0.0), radius: 16, x: 0, y: 4)
    }
}

/// Circular Liquid Glass icon button used across the floating studio chrome.
struct GlassIconButton: View {
    let symbol: String
    var accessibilityLabel: String = ""
    var size: CGFloat = 38
    var isActive: Bool = false
    var isDisabled: Bool = false
    var tint: Color = .white
    let action: () -> Void

    var body: some View {
        Button {
            guard !isDisabled else { return }
            HapticsManager.selection()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: size * 0.41, weight: .semibold))
                .foregroundStyle(
                    isDisabled
                        ? LiquidGlassTheme.tertiaryInk
                        : (isActive ? LiquidGlassTheme.accentCyan : tint.opacity(0.92))
                )
                .frame(width: size, height: size)
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay {
                            Circle().fill(
                                isActive
                                    ? LiquidGlassTheme.accentCyan.opacity(0.18)
                                    : Color.white.opacity(0.06)
                            )
                        }
                }
                .overlay {
                    Circle().strokeBorder(
                        isActive
                            ? AnyShapeStyle(LiquidGlassTheme.accentGradient)
                            : AnyShapeStyle(LiquidGlassTheme.subtleSpecularBorder),
                        lineWidth: isActive ? 1.15 : 0.85
                    )
                }
                .shadow(color: Color.black.opacity(0.32), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(GlassPressButtonStyle())
        .disabled(isDisabled)
        .accessibilityLabel(accessibilityLabel.isEmpty ? symbol : accessibilityLabel)
    }
}

/// Tactile press scale animation matching Liquid Glass spring physics.
struct GlassPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .brightness(configuration.isPressed ? 0.06 : 0.0)
            .animation(LiquidGlassTheme.snappyDetent, value: configuration.isPressed)
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 24,
        intensity: Double = 1.0,
        interactiveGlow: Bool = false,
        tint: Color = LiquidGlassTheme.glassTint
    ) -> some View {
        modifier(
            LiquidGlassModifier(
                cornerRadius: cornerRadius,
                intensity: intensity,
                interactiveGlow: interactiveGlow,
                tint: tint
            )
        )
    }

    func liquidGlassCapsule(
        intensity: Double = 1.0,
        interactiveGlow: Bool = false,
        tint: Color = LiquidGlassTheme.glassTint
    ) -> some View {
        liquidGlass(cornerRadius: 999, intensity: intensity, interactiveGlow: interactiveGlow, tint: tint)
    }
}
