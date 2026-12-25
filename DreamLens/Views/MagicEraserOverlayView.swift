import SwiftUI

/// Interactive finger-painting mask overlay aligned directly with the aspect-fitted photograph.
/// Used by both Magic Eraser inpainting and localized "Edit with Studio" brush targeting.
struct MagicEraserOverlayView: View {
    let imageSize: CGSize
    @Binding var strokes: [MaskStroke]
    var brushSize: Double
    var isErasing: Bool

    @State private var activeStrokePoints: [CGPoint] = []
    @State private var reticleLocation: CGPoint? = nil

    var body: some View {
        GeometryReader { geo in
            let fitted = aspectFitRect(for: imageSize, in: geo.size)

            ZStack {
                // Rendered translucent magenta-cyan mask overlay
                Canvas { context, _ in
                    context.clip(to: Path(fitted))
                    var allStrokes = strokes
                    if !activeStrokePoints.isEmpty {
                        allStrokes.append(
                            MaskStroke(
                                points: activeStrokePoints,
                                normalizedWidth: CGFloat(brushSize),
                                isErasing: isErasing
                            )
                        )
                    }

                    context.drawLayer { layer in
                        for stroke in allStrokes {
                            guard let first = stroke.points.first else { continue }
                            var path = Path()
                            let start = CGPoint(
                                x: fitted.minX + first.x * fitted.width,
                                y: fitted.minY + first.y * fitted.height
                            )
                            path.move(to: start)
                            if stroke.points.count == 1 {
                                path.addLine(to: CGPoint(x: start.x + 0.5, y: start.y))
                            } else {
                                for pt in stroke.points.dropFirst() {
                                    path.addLine(
                                        to: CGPoint(
                                            x: fitted.minX + pt.x * fitted.width,
                                            y: fitted.minY + pt.y * fitted.height
                                        )
                                    )
                                }
                            }

                            let width = max(CGFloat(stroke.normalizedWidth) * fitted.width, 6)
                            if stroke.isErasing {
                                layer.blendMode = .clear
                                layer.stroke(
                                    path,
                                    with: .color(.black),
                                    style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                                )
                            } else {
                                layer.blendMode = .normal
                                layer.stroke(
                                    path,
                                    with: .color(LiquidGlassTheme.accentCyan.opacity(0.45)),
                                    style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
                                )
                            }
                        }
                    }
                }

                // Live brush reticle ring
                if let reticleLocation {
                    let diameter = max(CGFloat(brushSize) * fitted.width, 12)
                    Circle()
                        .strokeBorder(
                            isErasing ? LiquidGlassTheme.alertCoral : Color.white,
                            lineWidth: 1.5
                        )
                        .background(
                            Circle().fill(
                                (isErasing ? LiquidGlassTheme.alertCoral : LiquidGlassTheme.accentCyan).opacity(0.16)
                            )
                        )
                        .frame(width: diameter, height: diameter)
                        .position(reticleLocation)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        reticleLocation = value.location
                        let nx = min(max((value.location.x - fitted.minX) / max(fitted.width, 1), 0), 1)
                        let ny = min(max((value.location.y - fitted.minY) / max(fitted.height, 1), 0), 1)
                        let pt = CGPoint(x: nx, y: ny)
                        if activeStrokePoints.isEmpty {
                            HapticsManager.impact(.light)
                        }
                        activeStrokePoints.append(pt)
                    }
                    .onEnded { _ in
                        if !activeStrokePoints.isEmpty {
                            strokes.append(
                                MaskStroke(
                                    points: activeStrokePoints,
                                    normalizedWidth: CGFloat(brushSize),
                                    isErasing: isErasing
                                )
                            )
                            activeStrokePoints.removeAll()
                        }
                        reticleLocation = nil
                    }
            )
        }
    }

    private func aspectFitRect(for contentSize: CGSize, in bounds: CGSize) -> CGRect {
        guard contentSize.width > 0, contentSize.height > 0, bounds.width > 0, bounds.height > 0 else {
            return CGRect(origin: .zero, size: bounds)
        }
        let scale = min(bounds.width / contentSize.width, bounds.height / contentSize.height)
        let w = contentSize.width * scale
        let h = contentSize.height * scale
        return CGRect(x: (bounds.width - w) / 2, y: (bounds.height - h) / 2, width: w, height: h)
    }
}
