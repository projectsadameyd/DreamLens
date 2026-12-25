import SwiftUI

/// Effects & Finish dock panel featuring natural film grain, optical vignette, clarity,
/// fine sharpening, and quick high-resolution Export sheet trigger.
struct EffectsFinishToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14) {
            VStack(spacing: 10) {
                HStack {
                    Label("Optical Finish", systemImage: "camera.filters")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.accentCyan)

                    Spacer()

                    if editorVM.parameters.hasEffectsEdits {
                        Button("Reset") {
                            editorVM.commitActionSnapshot(label: "Reset Effects")
                            editorVM.parameters.resetEffects()
                            editorVM.scheduleRender()
                            HapticsManager.selection()
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                    }
                }

                HStack(spacing: 14) {
                    GlassSlider(
                        title: "Clarity",
                        value: $editorVM.parameters.clarity,
                        range: -1...1,
                        defaultValue: 0,
                        symbolName: "circle.lefthalf.filled"
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Clarity") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }

                    GlassSlider(
                        title: "Sharpening",
                        value: $editorVM.parameters.sharpening,
                        range: 0...1,
                        defaultValue: 0,
                        symbolName: "triangle",
                        format: .unsignedPercent
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Sharpening") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }
                }

                HStack(spacing: 14) {
                    GlassSlider(
                        title: "Film Grain",
                        value: $editorVM.parameters.filmGrain,
                        range: 0...1,
                        defaultValue: 0,
                        symbolName: "film",
                        accent: LiquidGlassTheme.warmStudioGold,
                        format: .unsignedPercent
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Film Grain") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }

                    GlassSlider(
                        title: "Vignette",
                        value: $editorVM.parameters.vignette,
                        range: 0...1,
                        defaultValue: 0,
                        symbolName: "shadow",
                        accent: LiquidGlassTheme.accentIris,
                        format: .unsignedPercent
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Vignette") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }
                }

                Button {
                    HapticsManager.impact(.medium)
                    editorVM.showExportSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Export High-Resolution Master (HEIC / JPEG / PNG)")
                    }
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(LiquidGlassTheme.accentGradient))
                }
                .buttonStyle(GlassPressButtonStyle())
            }
        }
    }
}
