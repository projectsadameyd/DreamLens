import SwiftUI

/// Floating Liquid Glass status pill displayed during multi-step Auto Pro Enhance or cloud AI operations.
struct GlassPillProgress: View {
    let title: String
    let subtitle: String
    var progress: Double? = nil       // 0...1 or nil for indeterminate
    var totalSteps: Int = 0
    var activeStep: Int = 0
    var onCancel: (() -> Void)? = nil

    @State private var spinAngle: Double = 0

    var body: some View {
        HStack(spacing: 12) {
            // Animated optical progress ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.14), lineWidth: 2.5)
                    .frame(width: 28, height: 28)

                if let progress {
                    Circle()
                        .trim(from: 0, to: min(max(progress, 0.06), 1.0))
                        .stroke(
                            LiquidGlassTheme.accentGradient,
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 28, height: 28)
                        .animation(LiquidGlassTheme.fluidSpring, value: progress)

                    if totalSteps > 0 {
                        Text("\(activeStep)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                } else {
                    Circle()
                        .trim(from: 0, to: 0.34)
                        .stroke(
                            LiquidGlassTheme.accentGradient,
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(spinAngle))
                        .frame(width: 28, height: 28)
                        .onAppear {
                            withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                                spinAngle = 360
                            }
                        }
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.primaryInk)
                        .lineLimit(1)

                    if totalSteps > 0 {
                        HStack(spacing: 3) {
                            ForEach(1...totalSteps, id: \.self) { step in
                                Capsule()
                                    .fill(step <= activeStep ? LiquidGlassTheme.accentCyan : Color.white.opacity(0.18))
                                    .frame(width: step == activeStep ? 10 : 4, height: 4)
                                    .animation(LiquidGlassTheme.snappyDetent, value: activeStep)
                            }
                        }
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                    .lineLimit(1)
            }

            if let onCancel {
                Button {
                    HapticsManager.impact(.light)
                    onCancel()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(LiquidGlassTheme.secondaryInk)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(GlassPressButtonStyle())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCapsule(intensity: 1.1, interactiveGlow: true)
    }
}
