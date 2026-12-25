import SwiftUI

/// Precision pro-photography Liquid Glass slider with tick-mark ruler,
/// center-zero bidirectional fill, haptic detents, and double-tap reset.
struct GlassSlider: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = -1.0...1.0
    var defaultValue: Double = 0.0
    var step: Double = 0.01
    var symbolName: String? = nil
    var accent: Color = LiquidGlassTheme.accentCyan
    var format: ValueFormat = .signedPercent
    var onEditingChanged: ((Bool) -> Void)? = nil

    @State private var isDragging = false
    @State private var lastDetentBucket: Int = 0

    enum ValueFormat {
        case signedPercent
        case unsignedPercent
        case ev
        case degrees
        case raw(decimals: Int)

        func string(for value: Double) -> String {
            switch self {
            case .signedPercent:
                let pct = Int((value * 100).rounded())
                return pct > 0 ? "+\(pct)" : "\(pct)"
            case .unsignedPercent:
                return "\(Int((value * 100).rounded()))%"
            case .ev:
                return String(format: "%+.2f EV", value)
            case .degrees:
                return String(format: "%+.1f°", value)
            case .raw(let decimals):
                return String(format: "%.\(decimals)f", value)
            }
        }
    }

    private var span: Double { max(range.upperBound - range.lowerBound, 0.0001) }
    private var normalizedValue: CGFloat {
        CGFloat(min(max((value - range.lowerBound) / span, 0), 1))
    }
    private var normalizedDefault: CGFloat {
        CGFloat(min(max((defaultValue - range.lowerBound) / span, 0), 1))
    }
    private var isModified: Bool {
        abs(value - defaultValue) > 0.004
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                if let symbolName {
                    Image(systemName: symbolName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isModified ? accent : LiquidGlassTheme.secondaryInk)
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(isModified ? LiquidGlassTheme.primaryInk : LiquidGlassTheme.secondaryInk)

                Spacer()

                Text(format.string(for: value))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(isModified ? accent : LiquidGlassTheme.tertiaryInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(isModified ? accent.opacity(0.16) : Color.white.opacity(0.05))
                    )
                    .contentTransition(.numericText())
            }

            GeometryReader { geo in
                let width = max(geo.size.width, 1)
                let thumbX = normalizedValue * width
                let anchorX = normalizedDefault * width
                let trackHeight: CGFloat = isDragging ? 7 : 5

                ZStack(alignment: .leading) {
                    // Subtle ruler ticks
                    HStack(spacing: 0) {
                        ForEach(0..<17, id: \.self) { idx in
                            let isCenter = idx == 8
                            let isMajor = idx % 4 == 0
                            Capsule()
                                .fill(
                                    Color.white.opacity(
                                        isCenter ? 0.34 : (isMajor ? 0.18 : 0.08)
                                    )
                                )
                                .frame(width: 1, height: isMajor ? 11 : 6)
                            if idx < 16 {
                                Spacer(minLength: 0)
                            }
                        }
                    }

                    // Recessed glass track
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: trackHeight)

                    // Active range fill from default anchor to current thumb
                    let fillStart = min(anchorX, thumbX)
                    let fillWidth = max(abs(thumbX - anchorX), 2)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.72), accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: fillWidth, height: trackHeight)
                        .offset(x: fillStart)
                        .shadow(color: accent.opacity(isDragging ? 0.55 : 0.25), radius: 6, x: 0, y: 0)

                    // Default zero notch dot
                    Circle()
                        .fill(Color.white.opacity(0.65))
                        .frame(width: 4, height: 4)
                        .offset(x: anchorX - 2)

                    // Luminous glass thumb knob
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay {
                            Circle().fill(isDragging ? Color.white.opacity(0.95) : Color.white.opacity(0.86))
                        }
                        .overlay {
                            Circle().strokeBorder(accent.opacity(isDragging ? 0.9 : 0.45), lineWidth: 1.5)
                        }
                        .frame(width: isDragging ? 22 : 18, height: isDragging ? 22 : 18)
                        .shadow(color: Color.black.opacity(0.45), radius: 6, x: 0, y: 2)
                        .shadow(color: accent.opacity(isDragging ? 0.55 : 0.0), radius: 10, x: 0, y: 0)
                        .offset(x: thumbX - (isDragging ? 11 : 9))
                }
                .frame(height: 26)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            if !isDragging {
                                isDragging = true
                                lastDetentBucket = bucketIndex(for: value)
                                onEditingChanged?(true)
                            }
                            let pct = min(max(Double(gesture.location.x / width), 0), 1)
                            var next = range.lowerBound + pct * span

                            // Magnetic snap to default value for precise zeroing
                            let snapThreshold = span * 0.018
                            if abs(next - defaultValue) < snapThreshold {
                                if abs(value - defaultValue) >= snapThreshold {
                                    HapticsManager.zeroCrossing()
                                }
                                next = defaultValue
                            } else {
                                next = (next / step).rounded() * step
                                next = min(max(next, range.lowerBound), range.upperBound)
                                let bucket = bucketIndex(for: next)
                                if bucket != lastDetentBucket {
                                    lastDetentBucket = bucket
                                    HapticsManager.detent()
                                }
                            }
                            value = next
                        }
                        .onEnded { _ in
                            withAnimation(LiquidGlassTheme.snappyDetent) {
                                isDragging = false
                            }
                            onEditingChanged?(false)
                        }
                )
                .onTapGesture(count: 2) {
                    HapticsManager.zeroCrossing()
                    withAnimation(LiquidGlassTheme.fluidSpring) {
                        value = defaultValue
                    }
                    onEditingChanged?(true)
                    onEditingChanged?(false)
                }
            }
            .frame(height: 26)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(format.string(for: value))
    }

    private func bucketIndex(for v: Double) -> Int {
        Int((((v - range.lowerBound) / span) * 20).rounded())
    }
}
