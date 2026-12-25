import SwiftUI

/// Light & Color dock panel housing Exposure, Contrast, Highlights, Shadows, Whites, Blacks,
/// Temperature, Tint, Vibrance, and an interactive 5-point `CIToneCurve` editor.
struct LightColorToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel

    enum SubTab: String, CaseIterable, Identifiable {
        case tone = "Tone"
        case color = "Color"
        case curve = "Curve"

        var id: String { rawValue }
    }

    @State private var activeSubTab: SubTab = .tone

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14) {
            VStack(spacing: 10) {
                HStack {
                    HStack(spacing: 4) {
                        ForEach(SubTab.allCases) { tab in
                            let selected = activeSubTab == tab
                            Button {
                                HapticsManager.selection()
                                withAnimation(LiquidGlassTheme.snappyDetent) {
                                    activeSubTab = tab
                                }
                            } label: {
                                Text(tab.rawValue)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(selected ? Color.black.opacity(0.9) : LiquidGlassTheme.secondaryInk)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(selected ? LiquidGlassTheme.accentCyan : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))

                    Spacer()

                    if editorVM.parameters.hasLightColorEdits {
                        Button("Reset") {
                            editorVM.commitActionSnapshot(label: "Reset Light & Color")
                            editorVM.parameters.resetLightAndColor()
                            editorVM.scheduleRender()
                            HapticsManager.selection()
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                    }
                }

                switch activeSubTab {
                case .tone:
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 9) {
                            GlassSlider(
                                title: "Exposure",
                                value: $editorVM.parameters.exposure,
                                range: -2...2,
                                defaultValue: 0,
                                step: 0.02,
                                symbolName: "plusminus.circle",
                                format: .ev
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Exposure") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }

                            HStack(spacing: 14) {
                                GlassSlider(
                                    title: "Contrast",
                                    value: $editorVM.parameters.contrast,
                                    range: -1...1,
                                    defaultValue: 0
                                ) { editing in
                                    editing ? editorVM.beginParameterEdit(label: "Contrast") : editorVM.endParameterEdit()
                                    editorVM.scheduleRender()
                                }
                                GlassSlider(
                                    title: "Highlights",
                                    value: $editorVM.parameters.highlights,
                                    range: -1...1,
                                    defaultValue: 0
                                ) { editing in
                                    editing ? editorVM.beginParameterEdit(label: "Highlights") : editorVM.endParameterEdit()
                                    editorVM.scheduleRender()
                                }
                            }

                            HStack(spacing: 14) {
                                GlassSlider(
                                    title: "Shadows",
                                    value: $editorVM.parameters.shadows,
                                    range: -1...1,
                                    defaultValue: 0
                                ) { editing in
                                    editing ? editorVM.beginParameterEdit(label: "Shadows") : editorVM.endParameterEdit()
                                    editorVM.scheduleRender()
                                }
                                GlassSlider(
                                    title: "Whites",
                                    value: $editorVM.parameters.whites,
                                    range: -1...1,
                                    defaultValue: 0
                                ) { editing in
                                    editing ? editorVM.beginParameterEdit(label: "Whites") : editorVM.endParameterEdit()
                                    editorVM.scheduleRender()
                                }
                            }

                            GlassSlider(
                                title: "Blacks",
                                value: $editorVM.parameters.blacks,
                                range: -1...1,
                                defaultValue: 0
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Blacks") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }
                        }
                    }
                    .frame(maxHeight: 162)

                case .color:
                    VStack(spacing: 10) {
                        GlassSlider(
                            title: "Temperature",
                            value: $editorVM.parameters.temperature,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "thermometer.medium",
                            accent: LiquidGlassTheme.warmStudioGold
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Temperature") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }

                        GlassSlider(
                            title: "Tint",
                            value: $editorVM.parameters.tint,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "drop.halffull",
                            accent: LiquidGlassTheme.accentIris
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Tint") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }

                        GlassSlider(
                            title: "Vibrance",
                            value: $editorVM.parameters.vibrance,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "aqi.medium",
                            accent: LiquidGlassTheme.successMint
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Vibrance") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }
                    }

                case .curve:
                    ToneCurveEditorView(
                        curve: $editorVM.parameters.toneCurve,
                        onEditChanged: { editing in
                            editing ? editorVM.beginParameterEdit(label: "Tone Curve") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }
                    )
                    .frame(height: 148)
                }
            }
        }
    }
}

/// Interactive 5-point spline editor driving Core Image's `CIToneCurve`.
private struct ToneCurveEditorView: View {
    @Binding var curve: ToneCurvePoints
    var onEditChanged: (Bool) -> Void

    @State private var activeHandle: Int? = nil

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let points = curve.controlPoints.map { pt in
                CGPoint(x: pt.x * w, y: (1.0 - pt.y) * h)
            }

            ZStack {
                // Grid backdrop
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(0.36))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
                    }

                // 4x4 guide grid & diagonal baseline
                Path { path in
                    for i in 1...3 {
                        let gx = w * CGFloat(i) / 4.0
                        path.move(to: CGPoint(x: gx, y: 0))
                        path.addLine(to: CGPoint(x: gx, y: h))

                        let gy = h * CGFloat(i) / 4.0
                        path.move(to: CGPoint(x: 0, y: gy))
                        path.addLine(to: CGPoint(x: w, y: gy))
                    }
                }
                .stroke(Color.white.opacity(0.08), lineWidth: 0.75)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: h))
                    path.addLine(to: CGPoint(x: w, y: 0))
                }
                .stroke(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                // Smooth spline curve path
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    for i in 1..<points.count {
                        let prev = points[i - 1]
                        let curr = points[i]
                        let midX = (prev.x + curr.x) / 2
                        path.addCurve(
                            to: curr,
                            control1: CGPoint(x: midX, y: prev.y),
                            control2: CGPoint(x: midX, y: curr.y)
                        )
                    }
                }
                .stroke(
                    LiquidGlassTheme.accentGradient,
                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round)
                )
                .shadow(color: LiquidGlassTheme.accentCyan.opacity(0.45), radius: 5)

                // Draggable control nodes
                ForEach(0..<5, id: \.self) { idx in
                    let isActive = activeHandle == idx
                    Circle()
                        .fill(isActive ? Color.white : LiquidGlassTheme.accentCyan)
                        .overlay { Circle().strokeBorder(Color.black.opacity(0.55), lineWidth: 1.5) }
                        .frame(width: isActive ? 18 : 13, height: isActive ? 18 : 13)
                        .position(points[idx])
                }

                // Reset hint button in corner
                if !curve.isLinear {
                    VStack {
                        HStack {
                            Spacer()
                            Button("Linear") {
                                HapticsManager.zeroCrossing()
                                withAnimation(LiquidGlassTheme.fluidSpring) {
                                    curve = .linear
                                }
                                onEditChanged(true)
                                onEditChanged(false)
                            }
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.black.opacity(0.55)))
                            .padding(8)
                        }
                        Spacer()
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if activeHandle == nil {
                            let normalizedX = value.location.x / w
                            let nearest = Int((normalizedX * 4.0).rounded())
                            activeHandle = min(max(nearest, 0), 4)
                            HapticsManager.detent()
                            onEditChanged(true)
                        }
                        if let idx = activeHandle {
                            let ny = 1.0 - min(max(Double(value.location.y / h), 0.0), 1.0)
                            curve[idx] = ny
                            onEditChanged(true)
                        }
                    }
                    .onEnded { _ in
                        activeHandle = nil
                        onEditChanged(false)
                    }
            )
        }
    }
}
