import SwiftUI

/// Full-bleed studio photo canvas supporting pinch-to-zoom, pan when zoomed,
/// double-tap reset, press-and-hold Before/After preview, optional split wipe comparison,
/// Rule-of-Thirds composition grid, and Vision face/horizon overlays.
struct BeforeAfterCanvas: View {
    let originalImage: UIImage
    let renderedImage: UIImage
    @Binding var isShowingOriginal: Bool
    @Binding var splitComparisonEnabled: Bool
    var showRuleOfThirds: Bool = false
    var showAnalysisOverlay: Bool = false
    var analysisResult: SceneAnalysisResult? = nil
    var disableCanvasGestures: Bool = false

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var splitRatio: CGFloat = 0.5

    var body: some View {
        GeometryReader { container in
            let fittedSize = aspectFitSize(
                for: renderedImage.size,
                in: container.size
            )

            ZStack {
                Color.clear

                ZStack {
                    if splitComparisonEnabled {
                        splitWipeView(fittedSize: fittedSize)
                    } else {
                        Image(uiImage: isShowingOriginal ? originalImage : renderedImage)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: fittedSize.width, height: fittedSize.height)
                    }

                    if showRuleOfThirds {
                        ruleOfThirdsGrid(size: fittedSize)
                            .allowsHitTesting(false)
                    }

                    if showAnalysisOverlay, let analysisResult {
                        analysisOverlay(result: analysisResult, size: fittedSize)
                            .allowsHitTesting(false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: Color.black.opacity(0.65), radius: 28, x: 0, y: 12)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(magnificationGesture, including: disableCanvasGestures ? .subviews : .all)
                .simultaneousGesture(panGesture, including: (disableCanvasGestures || scale <= 1.01) ? .subviews : .all)
                .onTapGesture(count: 2) {
                    guard !disableCanvasGestures else { return }
                    HapticsManager.impact(.light)
                    withAnimation(LiquidGlassTheme.fluidSpring) {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
                .onLongPressGesture(minimumDuration: 0.22, maximumDistance: 36, pressing: { pressing in
                    guard !disableCanvasGestures && !splitComparisonEnabled else { return }
                    if pressing && !isShowingOriginal {
                        HapticsManager.impact(.light)
                        withAnimation(.easeOut(duration: 0.14)) {
                            isShowingOriginal = true
                        }
                    } else if !pressing && isShowingOriginal {
                        withAnimation(.easeOut(duration: 0.18)) {
                            isShowingOriginal = false
                        }
                    }
                }, perform: {})

                // Floating Before/After status badge
                if isShowingOriginal && !splitComparisonEnabled {
                    VStack {
                        Text("ORIGINAL")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(1.6)
                            .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .liquidGlassCapsule(intensity: 1.05)
                            .padding(.top, 10)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }

                // Zoom readout pill when magnified
                if scale > 1.08 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(String(format: "%.1f×", scale))
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .liquidGlassCapsule(intensity: 0.95)
                                .padding(12)
                        }
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .frame(width: container.size.width, height: container.size.height)
            .contentShape(Rectangle())
        }
    }

    // MARK: - Split Comparison View

    @ViewBuilder
    private func splitWipeView(fittedSize: CGSize) -> some View {
        let dividerX = fittedSize.width * splitRatio

        ZStack {
            Image(uiImage: renderedImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: fittedSize.width, height: fittedSize.height)

            Image(uiImage: originalImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: fittedSize.width, height: fittedSize.height)
                .mask(alignment: .leading) {
                    Rectangle()
                        .frame(width: dividerX, height: fittedSize.height)
                }

            // Corner labels
            VStack {
                HStack {
                    Text("BEFORE")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(intensity: 0.95)
                    Spacer()
                    Text("AFTER")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(LiquidGlassTheme.accentCyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassCapsule(intensity: 0.95)
                }
                .padding(10)
                Spacer()
            }
            .allowsHitTesting(false)

            // Draggable glass wipe handle
            ZStack {
                Rectangle()
                    .fill(Color.white.opacity(0.88))
                    .frame(width: 2, height: fittedSize.height)
                    .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 0)

                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay { Circle().strokeBorder(LiquidGlassTheme.specularBorder, lineWidth: 1.2) }
                    .overlay {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left")
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                    }
                    .frame(width: 30, height: 30)
                    .shadow(color: .black.opacity(0.5), radius: 8, x: 0, y: 2)
            }
            .position(x: dividerX, y: fittedSize.height / 2)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let next = min(max(gesture.location.x / max(fittedSize.width, 1), 0.05), 0.95)
                        if abs(next - 0.5) < 0.015 && abs(splitRatio - 0.5) >= 0.015 {
                            HapticsManager.zeroCrossing()
                        }
                        splitRatio = next
                    }
            )
        }
        .frame(width: fittedSize.width, height: fittedSize.height)
    }

    // MARK: - Rule of Thirds Grid

    private func ruleOfThirdsGrid(size: CGSize) -> some View {
        Path { path in
            for i in 1...2 {
                let x = size.width * CGFloat(i) / 3.0
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))

                let y = size.height * CGFloat(i) / 3.0
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }
        }
        .stroke(Color.white.opacity(0.45), style: StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Color.white.opacity(0.42), lineWidth: 1)
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Vision Face & Horizon Analysis Overlay

    private func analysisOverlay(result: SceneAnalysisResult, size: CGSize) -> some View {
        ZStack {
            ForEach(Array(result.faceBoundingBoxes.enumerated()), id: \.offset) { _, box in
                let rect = CGRect(
                    x: box.origin.x * size.width,
                    y: (1.0 - box.origin.y - box.height) * size.height,
                    width: box.width * size.width,
                    height: box.height * size.height
                )
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(LiquidGlassTheme.accentCyan.opacity(0.85), lineWidth: 1.5)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }

            if result.needsStraightening {
                Rectangle()
                    .fill(LiquidGlassTheme.warmStudioGold.opacity(0.75))
                    .frame(width: size.width * 0.72, height: 1.5)
                    .rotationEffect(.degrees(result.horizonAngleDegrees))
            }
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Gestures

    private var magnificationGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let next = min(max(lastScale * value.magnification, 1.0), 6.0)
                scale = next
            }
            .onEnded { _ in
                if scale < 1.05 {
                    withAnimation(LiquidGlassTheme.fluidSpring) {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                } else {
                    lastScale = scale
                }
            }
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1.01 else { return }
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }

    private func aspectFitSize(for imageSize: CGSize, in bounds: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0, bounds.width > 0, bounds.height > 0 else {
            return bounds
        }
        let widthRatio = bounds.width / imageSize.width
        let heightRatio = bounds.height / imageSize.height
        let factor = min(widthRatio, heightRatio)
        return CGSize(width: imageSize.width * factor, height: imageSize.height * factor)
    }
}
