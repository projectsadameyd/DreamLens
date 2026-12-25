import SwiftUI

/// Studio AI tab panel featuring Edit with Studio sheet launch, curated preset quick strip,
/// Studio Bokeh slider, and the interactive 2D `RelightDirectionPad`.
struct StudioAIToolPanel: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel

    @State private var showRelightPad = false

    var body: some View {
        GlassContainer(cornerRadius: 24, padding: 14, interactiveGlow: true) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Button {
                        HapticsManager.impact(.medium)
                        editorVM.showStudioSheet = true
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 13, weight: .bold))
                            Text("Edit with Studio Prompt")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.black.opacity(0.9))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(LiquidGlassTheme.accentGradient))
                    }
                    .buttonStyle(GlassPressButtonStyle())

                    GlassIconButton(
                        symbol: "paintbrush.pointed.fill",
                        accessibilityLabel: "Mask Brush Overlay",
                        size: 36,
                        isActive: editorVM.isBrushOverlayActive
                    ) {
                        withAnimation(LiquidGlassTheme.fluidSpring) {
                            editorVM.isBrushOverlayActive.toggle()
                            if editorVM.isBrushOverlayActive {
                                editorVM.selectedEditRegion = .paintedMask
                            }
                        }
                    }

                    GlassIconButton(
                        symbol: "sun.max.fill",
                        accessibilityLabel: "Relight Pad",
                        size: 36,
                        isActive: showRelightPad || editorVM.parameters.relightEnabled,
                        tint: LiquidGlassTheme.warmStudioGold
                    ) {
                        withAnimation(LiquidGlassTheme.fluidSpring) {
                            showRelightPad.toggle()
                        }
                    }
                }

                if showRelightPad {
                    HStack(spacing: 14) {
                        RelightDirectionPad(
                            azimuth: $editorVM.parameters.relightAzimuth,
                            elevation: $editorVM.parameters.relightElevation,
                            warmth: editorVM.parameters.relightWarmth,
                            isEnabled: editorVM.parameters.relightEnabled,
                            size: 124
                        ) {
                            if !editorVM.parameters.relightEnabled {
                                editorVM.parameters.relightEnabled = true
                            }
                            editorVM.scheduleRender()
                        }

                        VStack(spacing: 10) {
                            Toggle("Key Light", isOn: $editorVM.parameters.relightEnabled)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .tint(LiquidGlassTheme.warmStudioGold)
                                .onChange(of: editorVM.parameters.relightEnabled) { _, _ in
                                    editorVM.scheduleRender()
                                }

                            GlassSlider(
                                title: "Intensity",
                                value: $editorVM.parameters.relightIntensity,
                                range: 0...1,
                                defaultValue: 0.45,
                                accent: LiquidGlassTheme.warmStudioGold,
                                format: .unsignedPercent
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Relight Intensity") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }

                            GlassSlider(
                                title: "Warmth",
                                value: $editorVM.parameters.relightWarmth,
                                range: -1...1,
                                defaultValue: 0.25,
                                accent: LiquidGlassTheme.warmStudioGold,
                                format: .signedPercent
                            ) { editing in
                                editing ? editorVM.beginParameterEdit(label: "Relight Warmth") : editorVM.endParameterEdit()
                                editorVM.scheduleRender()
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    // Curated Studio Presets Strip
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(StudioPreset.curated) { preset in
                                let isActive = editorVM.selectedPreset?.id == preset.id
                                Button {
                                    editorVM.applyPresetLocalTone(preset)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: preset.symbolName)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(preset.accentColor)
                                        Text(preset.name)
                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule()
                                            .fill(isActive ? preset.accentColor.opacity(0.24) : Color.white.opacity(0.08))
                                    )
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(isActive ? preset.accentColor : Color.white.opacity(0.10), lineWidth: 0.9)
                                    )
                                }
                                .buttonStyle(GlassPressButtonStyle())
                            }
                        }
                    }

                    // On-Device Studio Bokeh (Vision Foreground Matte)
                    GlassSlider(
                        title: "Studio Bokeh",
                        value: $editorVM.parameters.studioBokehAmount,
                        range: 0...1,
                        defaultValue: 0,
                        symbolName: "camera.aperture",
                        accent: LiquidGlassTheme.accentIris,
                        format: .unsignedPercent
                    ) { editing in
                        editing ? editorVM.beginParameterEdit(label: "Studio Bokeh") : editorVM.endParameterEdit()
                        editorVM.scheduleRender()
                    }
                }
            }
        }
    }
}
