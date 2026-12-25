import SwiftUI

/// Magic Eraser dock panel offering brush size control, paint/erase toggle, stroke undo/clear,
/// and the Hugging Face inpainting execution trigger.
struct MagicEraserToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14, interactiveGlow: true) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    // Paint vs Refine Eraser Toggle
                    HStack(spacing: 4) {
                        modeButton(title: "Brush", symbol: "paintbrush.pointed.fill", active: !editorVM.isEraseBrushMode) {
                            editorVM.isEraseBrushMode = false
                        }
                        modeButton(title: "Unmask", symbol: "eraser", active: editorVM.isEraseBrushMode) {
                            editorVM.isEraseBrushMode = true
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))

                    Spacer()

                    GlassIconButton(
                        symbol: "arrow.uturn.backward",
                        accessibilityLabel: "Undo Stroke",
                        size: 34,
                        isDisabled: !editorVM.hasMaskStrokes
                    ) {
                        editorVM.undoMaskStroke()
                    }

                    GlassIconButton(
                        symbol: "trash",
                        accessibilityLabel: "Clear Mask",
                        size: 34,
                        isDisabled: !editorVM.hasMaskStrokes,
                        tint: LiquidGlassTheme.alertCoral
                    ) {
                        editorVM.clearMaskStrokes()
                    }
                }

                GlassSlider(
                    title: "Brush Size",
                    value: $editorVM.brushSize,
                    range: 0.02...0.16,
                    defaultValue: 0.065,
                    step: 0.005,
                    symbolName: "circle.dashed",
                    accent: editorVM.isEraseBrushMode ? LiquidGlassTheme.alertCoral : LiquidGlassTheme.accentCyan,
                    format: .unsignedPercent
                )

                Button {
                    HapticsManager.impact(.medium)
                    editorVM.runMagicEraser(config: settingsVM.modelConfig)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text(editorVM.hasMaskStrokes ? "Erase Selected Area" : "Brush Over Object to Erase")
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(editorVM.hasMaskStrokes ? Color.black.opacity(0.9) : LiquidGlassTheme.secondaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        Capsule().fill(
                            editorVM.hasMaskStrokes
                                ? AnyShapeStyle(LiquidGlassTheme.accentGradient)
                                : AnyShapeStyle(Color.white.opacity(0.08))
                        )
                    )
                }
                .buttonStyle(GlassPressButtonStyle())
                .disabled(!editorVM.hasMaskStrokes || editorVM.isProcessingAI)
            }
        }
    }

    private func modeButton(title: String, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticsManager.selection()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(active ? Color.black.opacity(0.9) : LiquidGlassTheme.secondaryInk)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background {
                if active {
                    Capsule().fill(LiquidGlassTheme.accentCyan)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
