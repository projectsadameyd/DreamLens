import SwiftUI

/// Primary dark-mode-first Liquid Glass studio workspace hosting the full-bleed photo canvas,
/// floating chrome controls, multi-stage progress pill, brush overlay, tool panels, and sheets.
struct StudioEditorView: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel

    var body: some View {
        ZStack {
            LiquidGlassTheme.canvasBackground
                .ignoresSafeArea()

            // Subtle ambient studio glow behind the canvas
            RadialGradient(
                colors: [
                    LiquidGlassTheme.accentIris.opacity(0.08),
                    Color.clear
                ],
                center: .center,
                startRadius: 40,
                endRadius: 480
            )
            .ignoresSafeArea()

            VStack(spacing: 8) {
                topStudioBar
                    .padding(.horizontal, 14)
                    .padding(.top, 6)

                // Main Photo Canvas + Optional Brush Mask Overlay + Floating Status Pill
                ZStack {
                    if let original = editorVM.originalImage,
                       let rendered = editorVM.renderedImage {
                        BeforeAfterCanvas(
                            originalImage: original,
                            renderedImage: rendered,
                            isShowingOriginal: $editorVM.isShowingOriginal,
                            splitComparisonEnabled: $editorVM.splitComparisonEnabled,
                            showRuleOfThirds: editorVM.parameters.showRuleOfThirds && editorVM.selectedTab == .perspective,
                            showAnalysisOverlay: editorVM.showAnalysisOverlay,
                            analysisResult: editorVM.analysisResult,
                            disableCanvasGestures: editorVM.shouldShowBrushOverlay
                        )
                        .overlay {
                            if editorVM.shouldShowBrushOverlay {
                                MagicEraserOverlayView(
                                    imageSize: rendered.size,
                                    strokes: $editorVM.maskStrokes,
                                    brushSize: editorVM.brushSize,
                                    isErasing: editorVM.isEraseBrushMode
                                )
                            }
                        }
                    }

                    // Floating Top Pill: Live AI Stage Progress / Toast / Error
                    VStack(spacing: 8) {
                        if let title = editorVM.activeTaskTitle {
                            GlassPillProgress(
                                title: title,
                                subtitle: editorVM.activeTaskSubtitle ?? "Working…",
                                progress: editorVM.activeTaskTotalSteps > 0 ? editorVM.proEnhanceProgress : nil,
                                totalSteps: editorVM.activeTaskTotalSteps,
                                activeStep: editorVM.activeTaskStep,
                                onCancel: { editorVM.cancelActiveTask() }
                            )
                            .padding(.horizontal, 16)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        } else if let error = editorVM.errorBanner {
                            errorBannerPill(error)
                                .padding(.horizontal, 16)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        } else if let toast = editorVM.toastMessage {
                            Text(toast)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.primaryInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .liquidGlassCapsule(intensity: 1.05, interactiveGlow: true)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        Spacer()

                        // Subtle hint pill at bottom of canvas when not scrubbing
                        if !editorVM.isProcessingAI && editorVM.shouldShowBrushOverlay {
                            Text(editorVM.isEraseBrushMode ? "Erasing mask · drag to refine" : "Paint over the area to target")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.accentCyan)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .liquidGlassCapsule(intensity: 0.9)
                                .allowsHitTesting(false)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 8)

                // Active Collapsible Tool Panel
                if !editorVM.isDockCollapsed {
                    activeToolPanel
                        .padding(.horizontal, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // Floating Liquid Glass Bottom Dock
                GlassToolbar(
                    selectedTab: $editorVM.selectedTab,
                    isCollapsed: $editorVM.isDockCollapsed
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $editorVM.showEnhanceSheet) {
            MultiStepEnhanceSheet(editorVM: editorVM, settingsVM: settingsVM)
                .presentationDetents([.large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $editorVM.showStudioSheet) {
            EditWithStudioSheet(editorVM: editorVM, settingsVM: settingsVM)
                .presentationDetents([.large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $editorVM.showLayersSheet) {
            LayerStackSheet(editorVM: editorVM)
                .presentationDetents([.medium, .large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $editorVM.showExportSheet) {
            ExportSheet(editorVM: editorVM)
                .presentationDetents([.medium, .large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $editorVM.showSettingsSheet) {
            SettingsView(settingsVM: settingsVM, isFirstLaunchPrompt: false)
                .presentationBackground(.ultraThinMaterial)
        }
        .alert("Hugging Face Token Required", isPresented: $editorVM.showMissingTokenAlert) {
            Button("Add Token in Settings") {
                editorVM.showSettingsSheet = true
            }
            Button("Run On-Device Only") {
                editorVM.startAutoProEnhance(config: settingsVM.modelConfig, allowLocalOnlyFallback: true)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Cloud AI models (Face Restoration, Edit with Studio, and Magic Eraser) use your personal Hugging Face token stored in Keychain. You can also run Pro Enhance with on-device Vision & Core Image only.")
        }
    }

    // MARK: - Top Floating Studio Chrome

    private var topStudioBar: some View {
        HStack(spacing: 8) {
            GlassIconButton(symbol: "chevron.left", accessibilityLabel: "Back to Gallery") {
                editorVM.closePhoto()
            }

            HStack(spacing: 6) {
                GlassIconButton(symbol: "arrow.uturn.backward", accessibilityLabel: "Undo", size: 34, isDisabled: !editorVM.canUndo) {
                    editorVM.undo()
                }
                GlassIconButton(symbol: "arrow.uturn.forward", accessibilityLabel: "Redo", size: 34, isDisabled: !editorVM.canRedo) {
                    editorVM.redo()
                }
                GlassIconButton(
                    symbol: "square.split.2x1",
                    accessibilityLabel: "Split Comparison",
                    size: 34,
                    isActive: editorVM.splitComparisonEnabled
                ) {
                    withAnimation(LiquidGlassTheme.fluidSpring) {
                        editorVM.splitComparisonEnabled.toggle()
                    }
                }
            }

            Spacer()

            HStack(spacing: 6) {
                GlassIconButton(symbol: "square.3.layers.3d", accessibilityLabel: "Layer Stack", size: 34, isActive: editorVM.layers.count > 1) {
                    editorVM.showLayersSheet = true
                }
                GlassIconButton(symbol: "arrow.counterclockwise", accessibilityLabel: "Reset All", size: 34) {
                    editorVM.resetAllEdits()
                }
                GlassIconButton(symbol: "gearshape.fill", accessibilityLabel: "Settings", size: 34) {
                    editorVM.showSettingsSheet = true
                }
            }

            Button {
                HapticsManager.impact(.medium)
                editorVM.showExportSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .bold))
                    Text("Export")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundStyle(Color.black.opacity(0.9))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(LiquidGlassTheme.accentGradient))
            }
            .buttonStyle(GlassPressButtonStyle())
        }
    }

    // MARK: - Active Tool Panel Router

    @ViewBuilder
    private var activeToolPanel: some View {
        switch editorVM.selectedTab {
        case .enhance:
            EnhanceToolPanel(editorVM: editorVM, settingsVM: settingsVM)
        case .studioAI:
            StudioAIToolPanel(editorVM: editorVM, settingsVM: settingsVM)
        case .magicEraser:
            MagicEraserToolPanel(editorVM: editorVM, settingsVM: settingsVM)
        case .perspective:
            PerspectiveCropToolPanel(editorVM: editorVM)
        case .lightColor:
            LightColorToolPanel(editorVM: editorVM)
        case .effects:
            EffectsFinishToolPanel(editorVM: editorVM)
        }
    }

    private func errorBannerPill(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(LiquidGlassTheme.alertCoral)
                .font(.system(size: 13))
            Text(message)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(LiquidGlassTheme.primaryInk)
                .lineLimit(2)
            Button {
                withAnimation { editorVM.errorBanner = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlass(cornerRadius: 18, intensity: 1.1, tint: LiquidGlassTheme.alertCoral.opacity(0.14))
    }
}
