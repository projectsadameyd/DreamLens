import SwiftUI

/// Enhance tab panel inside the Liquid Glass dock:
/// 1-Tap Auto Pro Enhance CTA, pipeline sheet trigger, Vision overlay toggle, and portrait sliders.
struct EnhanceToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14, interactiveGlow: true) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    // 1-Tap Auto Pro Enhance button
                    Button {
                        HapticsManager.impact(.medium)
                        editorVM.showEnhanceSheet = true
                        editorVM.startAutoProEnhance(config: settingsVM.modelConfig)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .bold))
                            Text("Auto Pro Enhance")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.black.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(LiquidGlassTheme.proGoldGradient))
                    }
                    .buttonStyle(GlassPressButtonStyle())

                    GlassIconButton(
                        symbol: "list.bullet.rectangle.portrait",
                        accessibilityLabel: "Pipeline Stages",
                        size: 36
                    ) {
                        editorVM.showEnhanceSheet = true
                    }

                    GlassIconButton(
                        symbol: "face.dashed",
                        accessibilityLabel: "Vision Overlay",
                        size: 36,
                        isActive: editorVM.showAnalysisOverlay
                    ) {
                        withAnimation(LiquidGlassTheme.fluidSpring) {
                            editorVM.showAnalysisOverlay.toggle()
                        }
                    }
                }

                // Portrait Sliders
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        GlassSlider(
                            title: "Face Detail",
                            value: $editorVM.parameters.faceDetail,
                            range: 0...1,
                            defaultValue: 0,
                            symbolName: "face.smiling",
                            format: .unsignedPercent
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Face Detail") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }

                        GlassSlider(
                            title: "Skin Tone Balance",
                            value: $editorVM.parameters.skinToneBalance,
                            range: -1...1,
                            defaultValue: 0,
                            symbolName: "paintpalette",
                            accent: LiquidGlassTheme.warmStudioGold,
                            format: .signedPercent
                        ) { editing in
                            editing ? editorVM.beginParameterEdit(label: "Skin Tone") : editorVM.endParameterEdit()
                            editorVM.scheduleRender()
                        }

                        HStack(spacing: 14) {
                            GlassSlider(
                                title: "Eye Brighten",
                                value: $editorVM.parameters.eyeBrighten,
                                range: 0...1,
                                defaultValue: 0,
                                symbolName: "eye",
                                format: .unsignedPercent
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Eye Brighten") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }

                            GlassSlider(
                                title: "Teeth Brighten",
                                value: $editorVM.parameters.teethBrighten,
                                range: 0...1,
                                defaultValue: 0,
                                symbolName: "sparkles",
                                format: .unsignedPercent
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Teeth Brighten") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }
                        }
                    }
                }
                .frame(maxHeight: 150)
            }
        }
    }
}
