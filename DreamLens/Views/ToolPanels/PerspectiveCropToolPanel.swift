import SwiftUI

/// Perspective & Crop dock panel with Vision auto-straighten, vertical/horizontal skew,
/// aspect ratio presets, and Rule-of-Thirds grid toggle.
struct PerspectiveCropToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Button {
                        editorVM.autoStraightenFromVision()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "level.fill")
                            Text("Auto-Straighten")
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(LiquidGlassTheme.accentGradient))
                    }
                    .buttonStyle(GlassPressButtonStyle())

                    Button {
                        HapticsManager.selection()
                        withAnimation(LiquidGlassTheme.fluidSpring) {
                            editorVM.parameters.showRuleOfThirds.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "grid")
                            Text("Grid")
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(editorVM.parameters.showRuleOfThirds ? LiquidGlassTheme.accentCyan : LiquidGlassTheme.primaryInk)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(editorVM.parameters.showRuleOfThirds ? 0.16 : 0.08)))
                    }
                    .buttonStyle(GlassPressButtonStyle())

                    Spacer()

                    if editorVM.parameters.hasPerspectiveEdits {
                        Button("Reset") {
                            editorVM.commitActionSnapshot(label: "Reset Crop")
                            editorVM.parameters.resetPerspective()
                            editorVM.scheduleRender()
                            HapticsManager.selection()
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                    }
                }

                // Aspect ratio strip
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(AspectRatioPreset.allCases) { preset in
                            let selected = editorVM.parameters.aspectRatio == preset
                            Button {
                                editorVM.commitActionSnapshot(label: "Aspect \(preset.rawValue)")
                                editorVM.parameters.aspectRatio = preset
                                HapticsManager.selection()
                                editorVM.scheduleRender()
                            } label: {
                                Text(preset.rawValue)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(selected ? Color.black.opacity(0.9) : LiquidGlassTheme.secondaryInk)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule().fill(selected ? Color.white : Color.white.opacity(0.08))
                                    )
                            }
                            .buttonStyle(GlassPressButtonStyle())
                        }
                    }
                }

                VStack(spacing: 8) {
                    GlassSlider(
                        title: "Straighten",
                        value: $editorVM.parameters.straightenAngle,
                        range: -15...15,
                        defaultValue: 0,
                        step: 0.1,
                        symbolName: "rotate.right",
                        format: .degrees
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Straighten") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }

                    HStack(spacing: 14) {
                        GlassSlider(
                            title: "Vertical Skew",
                            value: $editorVM.parameters.verticalSkew,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "trapezoid.and.line.horizontal",
                            format: .signedPercent
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Vertical Skew") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }

                        GlassSlider(
                            title: "Horizontal",
                            value: $editorVM.parameters.horizontalSkew,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "trapezoid.and.line.vertical",
                            format: .signedPercent
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Horizontal Skew") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }
                    }
                }
            }
        }
    }
}
