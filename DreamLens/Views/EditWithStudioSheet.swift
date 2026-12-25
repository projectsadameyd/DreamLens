import SwiftUI

/// Prompt-based "Edit with Studio" generative sheet featuring natural-language input,
/// curated Pro Studio Presets, target region pills, and a live Meta-Prompt Engine inspector.
struct EditWithStudioSheet: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var guidanceScale: Double = 6.5
    @State private var strength: Double = 0.45
    @State private var showPromptInspector: Bool = true

    private var liveOptimized: OptimizedPrompt {
        let base = PromptOptimizer.shared.optimize(
            for: .generativeEdit(
                userPrompt: editorVM.studioPromptDraft,
                region: editorVM.selectedEditRegion,
                preset: editorVM.selectedPreset
            )
        )
        return OptimizedPrompt(
            positivePrompt: base.positivePrompt,
            negativePrompt: base.negativePrompt,
            guidanceScale: guidanceScale,
            strength: strength,
            inferenceSteps: base.inferenceSteps,
            appliedTechniques: base.appliedTechniques
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassTheme.canvasBackground.ignoresSafeArea()
                LiquidGlassTheme.studioBackdropGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Prompt Input Box
                        GlassContainer(cornerRadius: 24, padding: 16, interactiveGlow: true) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("Describe Your Studio Edit", systemImage: "wand.and.stars")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.accentCyan)
                                    Spacer()
                                    if !editorVM.studioPromptDraft.isEmpty {
                                        Button("Clear") {
                                            editorVM.studioPromptDraft = ""
                                        }
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    }
                                }

                                TextField(
                                    "e.g. Add warm golden-hour rim light from the left and soften the background blur",
                                    text: $editorVM.studioPromptDraft,
                                    axis: .vertical
                                )
                                .lineLimit(3...6)
                                .font(.system(size: 14, weight: .regular, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.primaryInk)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.32)))

                                // Quick suggestion pills
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        quickChip("Golden-hour rim light")
                                        quickChip("Creamy 85mm bokeh")
                                        quickChip("Subtle studio backdrop")
                                        quickChip("Crisp editorial contrast")
                                    }
                                }
                            }
                        }

                        // Target Region Selector
                        VStack(alignment: .leading, spacing: 8) {
                            Text("TARGET REGION")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(1.5)
                                .foregroundStyle(LiquidGlassTheme.secondaryInk)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(StudioEditRegion.allCases) { region in
                                        let isSelected = editorVM.selectedEditRegion == region
                                        Button {
                                            HapticsManager.selection()
                                            editorVM.selectedEditRegion = region
                                            if region == .paintedMask {
                                                editorVM.isBrushOverlayActive = true
                                                editorVM.selectedTab = .studioAI
                                            }
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: region.symbolName)
                                                Text(region.rawValue)
                                            }
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(isSelected ? Color.black.opacity(0.9) : LiquidGlassTheme.primaryInk)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background {
                                                if isSelected {
                                                    Capsule().fill(LiquidGlassTheme.accentGradient)
                                                } else {
                                                    Capsule().fill(Color.white.opacity(0.08))
                                                }
                                            }
                                        }
                                        .buttonStyle(GlassPressButtonStyle())
                                    }
                                }
                            }

                            Text(editorVM.selectedEditRegion.promptHint)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.tertiaryInk)

                            if editorVM.selectedEditRegion == .paintedMask && !editorVM.hasMaskStrokes {
                                HStack(spacing: 6) {
                                    Image(systemName: "paintbrush.pointed")
                                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                    Text("No mask painted yet — close sheet to brush onto the canvas.")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                }
                                .padding(.top, 2)
                            }
                        }

                        // Curated Pro Studio Presets
                        VStack(alignment: .leading, spacing: 10) {
                            Text("PRO STUDIO PRESETS")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .tracking(1.5)
                                .foregroundStyle(LiquidGlassTheme.secondaryInk)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(StudioPreset.curated) { preset in
                                        let isSelected = editorVM.selectedPreset?.id == preset.id
                                        Button {
                                            HapticsManager.selection()
                                            if isSelected {
                                                editorVM.selectedPreset = nil
                                            } else {
                                                editorVM.selectedPreset = preset
                                                guidanceScale = preset.guidanceScale
                                                strength = preset.strength
                                            }
                                        } label: {
                                            VStack(alignment: .leading, spacing: 8) {
                                                HStack {
                                                    Image(systemName: preset.symbolName)
                                                        .font(.system(size: 14, weight: .semibold))
                                                        .foregroundStyle(preset.accentColor)
                                                    Spacer()
                                                    if isSelected {
                                                        Image(systemName: "checkmark.circle.fill")
                                                            .foregroundStyle(LiquidGlassTheme.accentCyan)
                                                            .font(.system(size: 14))
                                                    }
                                                }
                                                Text(preset.name)
                                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                                Text(preset.tagline)
                                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                            }
                                            .frame(width: 132, alignment: .leading)
                                            .padding(12)
                                            .liquidGlass(
                                                cornerRadius: 18,
                                                intensity: isSelected ? 1.15 : 0.85,
                                                interactiveGlow: isSelected
                                            )
                                        }
                                        .buttonStyle(GlassPressButtonStyle())
                                    }
                                }
                            }
                        }

                        // Diffusion Controls
                        GlassContainer(cornerRadius: 22, padding: 14) {
                            VStack(spacing: 12) {
                                GlassSlider(
                                    title: "Edit Strength",
                                    value: $strength,
                                    range: 0.15...0.92,
                                    defaultValue: 0.45,
                                    step: 0.01,
                                    symbolName: "dial.medium",
                                    format: .unsignedPercent
                                )
                                GlassSlider(
                                    title: "Prompt Guidance",
                                    value: $guidanceScale,
                                    range: 3.0...12.0,
                                    defaultValue: 6.5,
                                    step: 0.1,
                                    symbolName: "scope",
                                    accent: LiquidGlassTheme.accentIris,
                                    format: .raw(decimals: 1)
                                )
                            }
                        }

                        // Meta-Prompt Optimizer Inspector
                        GlassContainer(cornerRadius: 22, padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    withAnimation(LiquidGlassTheme.fluidSpring) {
                                        showPromptInspector.toggle()
                                    }
                                } label: {
                                    HStack {
                                        Label("Meta-Prompt Engine", systemImage: "cpu.fill")
                                            .font(.system(size: 12, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                        Spacer()
                                        Image(systemName: showPromptInspector ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    }
                                }
                                .buttonStyle(.plain)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(liveOptimized.appliedTechniques, id: \.self) { tag in
                                            Text(tag)
                                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                                .foregroundStyle(LiquidGlassTheme.accentCyan)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(LiquidGlassTheme.accentCyan.opacity(0.14)))
                                        }
                                    }
                                }

                                if showPromptInspector {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("ENHANCED POSITIVE PROMPT")
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .tracking(1.1)
                                            .foregroundStyle(LiquidGlassTheme.successMint)
                                        Text(liveOptimized.positivePrompt)
                                            .font(.system(size: 11, weight: .regular, design: .monospaced))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)

                                        Divider().overlay(LiquidGlassTheme.hairlineSeparator)

                                        Text("ANTI-ARTIFACT NEGATIVE GUARD")
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .tracking(1.1)
                                            .foregroundStyle(LiquidGlassTheme.alertCoral)
                                        Text(liveOptimized.negativePrompt)
                                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                                            .foregroundStyle(LiquidGlassTheme.tertiaryInk)
                                    }
                                }
                            }
                        }

                        // Generate CTA
                        Button {
                            HapticsManager.impact(.medium)
                            editorVM.runStudioEdit(
                                userPrompt: editorVM.studioPromptDraft,
                                region: editorVM.selectedEditRegion,
                                preset: editorVM.selectedPreset,
                                guidanceScale: guidanceScale,
                                strength: strength,
                                config: settingsVM.modelConfig
                            )
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "sparkles")
                                Text("Generate Studio Edit")
                            }
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.9))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(LiquidGlassTheme.accentGradient)
                            )
                            .shadow(color: LiquidGlassTheme.accentCyan.opacity(0.32), radius: 14, x: 0, y: 6)
                        }
                        .buttonStyle(GlassPressButtonStyle())
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Edit with Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func quickChip(_ text: String) -> some View {
        Button {
            HapticsManager.selection()
            if editorVM.studioPromptDraft.isEmpty {
                editorVM.studioPromptDraft = text
            } else {
                editorVM.studioPromptDraft += ", \(text.lowercased())"
            }
        } label: {
            Text("+ \(text)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.08)))
        }
        .buttonStyle(GlassPressButtonStyle())
    }
}
