import SwiftUI

/// Non-destructive layer stack inspector allowing visibility toggles, per-layer opacity sliders,
/// prompt/model metadata inspection, and deletion of AI/adjustment layers.
struct LayerStackSheet: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassTheme.canvasBackground.ignoresSafeArea()
                LiquidGlassTheme.studioBackdropGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        ForEach(editorVM.layers.reversed()) { layer in
                            layerCard(layer)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Layer Stack")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func layerCard(_ layer: EditLayer) -> some View {
        let isBase = layer.kind == .original
        return GlassContainer(cornerRadius: 20, padding: 14, interactiveGlow: layer.isVisible && !isBase) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 36, height: 36)
                        Image(systemName: layer.kind.symbolName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isBase ? LiquidGlassTheme.warmStudioGold : LiquidGlassTheme.accentCyan)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(layer.name)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(layer.isVisible ? LiquidGlassTheme.primaryInk : LiquidGlassTheme.tertiaryInk)
                        HStack(spacing: 6) {
                            Text(layer.kind.displayLabel)
                            if let model = layer.modelUsed?.split(separator: "/").last {
                                Text("· \(model)")
                            }
                        }
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(LiquidGlassTheme.secondaryInk)
                        .lineLimit(1)
                    }

                    Spacer()

                    if !isBase {
                        Button {
                            editorVM.toggleLayerVisibility(id: layer.id)
                        } label: {
                            Image(systemName: layer.isVisible ? "eye.fill" : "eye.slash")
                                .font(.system(size: 14))
                                .foregroundStyle(layer.isVisible ? LiquidGlassTheme.accentCyan : LiquidGlassTheme.tertiaryInk)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.white.opacity(0.07)))
                        }
                        .buttonStyle(.plain)

                        Button {
                            editorVM.deleteLayer(id: layer.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13))
                                .foregroundStyle(LiquidGlassTheme.alertCoral)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(LiquidGlassTheme.alertCoral.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !isBase {
                    GlassSlider(
                        title: "Opacity",
                        value: Binding(
                            get: { layer.opacity },
                            set: { editorVM.updateLayerOpacity(id: layer.id, opacity: $0) }
                        ),
                        range: 0...1,
                        defaultValue: 1.0,
                        step: 0.01,
                        format: .unsignedPercent
                    )
                }

                if let prompt = layer.promptUsed, !prompt.isEmpty {
                    Text(prompt)
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundStyle(LiquidGlassTheme.tertiaryInk)
                        .lineLimit(3)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.26)))
                }
            }
        }
    }
}
