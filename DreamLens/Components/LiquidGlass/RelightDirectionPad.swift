import SwiftUI

/// Interactive 2D circular studio lighting pad allowing photographers to drag the key-light orb
/// around the subject to dial azimuth angle, elevation distance, and warm/cool light color.
struct RelightDirectionPad: View {
    @Binding var azimuth: Double        // 0 ... 360 degrees
    @Binding var elevation: Double      // 0 ... 1 normalized radius
    var warmth: Double = 0.25           // -1 (cool blue) ... 1 (golden amber)
    var isEnabled: Bool = true
    var size: CGFloat = 136
    var onChanged: (() -> Void)? = nil

    @State private var isDragging = false
    @State private var lastSnapSector: Int = -1

    private var lightColor: Color {
        if warmth >= 0 {
            return Color(
                red: 1.0,
                green: 0.96 - (warmth * 0.20),
                blue: 0.90 - (warmth * 0.48)
            )
        } else {
            let cool = abs(warmth)
            return Color(
                red: 0.92 - (cool * 0.34),
                green: 0.96 - (cool * 0.08),
                blue: 1.0
            )
        }
    }

    var body: some View {
        let radius = size * 0.42
        let radians = (azimuth - 90.0) * .pi / 180.0
        let orbX = cos(radians) * radius * elevation
        let orbY = sin(radians) * radius * elevation

        ZStack {
            // Outer glass dome
            Circle()
                .fill(Color.black.opacity(0.36))
                .overlay {
                    Circle().fill(
                        RadialGradient(
                            colors: [
                                lightColor.opacity(isEnabled ? 0.30 : 0.08),
                                Color.clear
                            ],
                            center: UnitPoint(
                                x: 0.5 + (orbX / size),
                                y: 0.5 + (orbY / size)
                            ),
                            startRadius: 4,
                            endRadius: size * 0.55
                        )
                    )
                }
                .overlay {
                    Circle().strokeBorder(LiquidGlassTheme.specularBorder, lineWidth: 1.0)
                }

            // Concentric elevation rings
            ForEach([0.33, 0.66, 1.0], id: \.self) { ring in
                Circle()
                    .strokeBorder(Color.white.opacity(0.11), style: StrokeStyle(lineWidth: 0.75, dash: ring < 1 ? [3, 3] : []))
                    .frame(width: radius * 2 * ring, height: radius * 2 * ring)
            }

            // Cardinal crosshairs
            Path { path in
                let c = size / 2
                path.move(to: CGPoint(x: c, y: c - radius))
                path.addLine(to: CGPoint(x: c, y: c + radius))
                path.move(to: CGPoint(x: c - radius, y: c))
                path.addLine(to: CGPoint(x: c + radius, y: c))
            }
            .stroke(Color.white.opacity(0.12), lineWidth: 0.75)

            // Center subject silhouette
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.16))
                .foregroundStyle(Color.white.opacity(0.38))

            // Beam connecting key light to subject
            Path { path in
                let c = size / 2
                path.move(to: CGPoint(x: c + orbX, y: c + orbY))
                path.addLine(to: CGPoint(x: c, y: c))
            }
            .stroke(
                lightColor.opacity(isEnabled ? 0.45 : 0.15),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 3])
            )

            // Luminous draggable key-light orb
            ZStack {
                Circle()
                    .fill(lightColor.opacity(isEnabled ? 0.40 : 0.15))
                    .frame(width: isDragging ? 34 : 26, height: isDragging ? 34 : 26)
                    .blur(radius: 4)

                Circle()
                    .fill(isEnabled ? lightColor : Color.white.opacity(0.45))
                    .overlay {
                        Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.2)
                    }
                    .frame(width: isDragging ? 20 : 16, height: isDragging ? 20 : 16)
                    .shadow(color: lightColor.opacity(0.75), radius: 8, x: 0, y: 0)
            }
            .offset(x: orbX, y: orbY)
            .animation(LiquidGlassTheme.snappyDetent, value: isDragging)

            // Angle readout pill at bottom
            VStack {
                Spacer()
                Text("\(Int(azimuth.rounded()))° · \(Int((elevation * 100).rounded()))%")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .padding(.bottom, 6)
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { gesture in
                    isDragging = true
                    let dx = gesture.location.x - (size / 2)
                    let dy = gesture.location.y - (size / 2)
                    var angle = atan2(dy, dx) * 180.0 / .pi + 90.0
                    if angle < 0 { angle += 360.0 }
                    let dist = min(max(hypot(dx, dy) / radius, 0.12), 1.0)

                    let sector = Int((angle / 45.0).rounded()) % 8
                    if sector != lastSnapSector {
                        lastSnapSector = sector
                        HapticsManager.detent()
                    }
                    azimuth = angle
                    elevation = dist
                    onChanged?()
                }
                .onEnded { _ in
                    isDragging = false
                    onChanged?()
                }
        )
    }
}
