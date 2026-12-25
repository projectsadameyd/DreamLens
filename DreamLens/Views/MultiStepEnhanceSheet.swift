import SwiftUI

/// Detailed 4-stage "Auto Pro Enhance" pipeline sheet showing Vision scene diagnostics,
/// live exposure histogram, per-stage progress indicators, and 1-tap execution controls.
struct MultiStepEnhanceSheet: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassTheme.canvasBackground.ignoresSafeArea()
                LiquidGlassTheme.studioBackdropGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Header card
                        GlassContainer(cornerRadius: 24, padding: 18, interactiveGlow: true) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Auto Pro Enhance")
                                            .font(.system(size: 22, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                                        Text("4-stage Vision + Hugging Face + Metal pipeline")
                                            .font(.system(size: 13, weight: .medium, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    }
                                    Spacer()
                                    ZStack {
                                        Circle()
                                            .fill(LiquidGlassTheme.proGoldGradient)
                                            .frame(width: 44, height: 44)
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundStyle(.black.opacity(0.85))
                                    }
                                }

                                if editorVM.isRunningProEnhance {
                                    ProgressView(value: editorVM.proEnhanceProgress)
                                        .tint(LiquidGlassTheme.accentCyan)
                                }
                            }
                        }

                        // Vision Scene Analysis Diagnostics & Histogram
                        if let analysis = editorVM.analysisResult {
                            GlassContainer(cornerRadius: 22, padding: 16) {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Label("Scene Diagnostics", systemImage: "viewfinder.circle")
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.accentCyan)
                                        Spacer()
                                        Text(analysis.sceneSummary)
                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                            .lineLimit(1)
                                    }

                                    // 32-bin Luminance Histogram
                                    HStack(alignment: .bottom, spacing: 2) {
                                        ForEach(Array(analysis.histogramBins.enumerated()), id: \.offset) { idx, bin in
                                            let isShadow = idx < 6
                                            let isHighlight = idx > 25
                                            RoundedRectangle(cornerRadius: 1.5)
                                                .fill(
                                                    isShadow
                                                        ? LiquidGlassTheme.accentIris.opacity(0.75)
                                                        : (isHighlight ? LiquidGlassTheme.warmStudioGold.opacity(0.85) : LiquidGlassTheme.accentCyan.opacity(0.75))
                                                )
                                                .frame(maxWidth: .infinity)
                                                .frame(height: max(CGFloat(bin) * 44, 2))
                                        }
                                    }
                                    .frame(height: 46)
                                    .padding(8)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.32)))

                                    HStack(spacing: 8) {
                                        diagnosticChip(title: "Faces", value: "\(analysis.faceCount)")
                                        diagnosticChip(title: "Tilt", value: String(format: "%+.1f°", analysis.horizonAngleDegrees))
                                        diagnosticChip(title: "Luma", value: "\(Int((analysis.averageLuminance * 100).rounded()))%")
                                        diagnosticChip(title: "Frame", value: analysis.suggestedAspectRatio.rawValue)
                                    }
                                }
                            }
                        }

                        // 4 Pipeline Stages
                        VStack(spacing: 10) {
                            ForEach(editorVM.enhanceStages) { item in
                                stageCard(item)
                            }
                        }

                        // Action Buttons
                        VStack(spacing: 10) {
                            if editorVM.isRunningProEnhance {
                                Button {
                                    editorVM.cancelActiveTask()
                                } label: {
                                    Text("Cancel Pipeline")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.alertCoral)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .liquidGlass(cornerRadius: 18, intensity: 1.0)
                                }
                                .buttonStyle(GlassPressButtonStyle())
                            } else {
                                Button {
                                    HapticsManager.impact(.medium)
                                    editorVM.startAutoProEnhance(config: settingsVM.modelConfig)
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "sparkles")
                                        Text("Run Auto Pro Enhance")
                                    }
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.9))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(LiquidGlassTheme.proGoldGradient)
                                    )
                                    .shadow(color: LiquidGlassTheme.warmStudioGold.opacity(0.32), radius: 14, x: 0, y: 6)
                                }
                                .buttonStyle(GlassPressButtonStyle())

                                if !settingsVM.hasStoredToken {
                                    Button {
                                        HapticsManager.selection()
                                        editorVM.startAutoProEnhance(config: settingsVM.modelConfig, allowLocalOnlyFallback: true)
                                    } label: {
                                        Text("Run On-Device Vision + Core Image Only")
                                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.accentCyan)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 12)
                                            .liquidGlass(cornerRadius: 16, intensity: 0.9)
                                    }
                                    .buttonStyle(GlassPressButtonStyle())
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Pro Enhance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func diagnosticChip(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(LiquidGlassTheme.primaryInk)
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(LiquidGlassTheme.tertiaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.06)))
    }

    private func stageCard(_ item: ProEnhanceStageState) -> some View {
        GlassContainer(cornerRadius: 20, padding: 14, interactiveGlow: item.status.isActive) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(statusColor(item.status).opacity(0.18))
                        .frame(width: 36, height: 36)
                    if item.status.isActive {
                        ProgressView()
                            .scaleEffect(0.75)
                            .tint(LiquidGlassTheme.accentCyan)
                    } else {
                        Image(systemName: statusIcon(item.status, fallback: item.stage.symbolName))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(statusColor(item.status))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Stage \(item.stage.stepNumber) · \(item.stage.title)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                        Spacer()
                        Text(item.stage.engineBadge)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                    }

                    Text(statusDetailText(item))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(item.status.isActive ? LiquidGlassTheme.accentCyan : LiquidGlassTheme.secondaryInk)
                        .lineLimit(2)
                }
            }
        }
    }

    private func statusColor(_ status: StageStatus) -> Color {
        switch status {
        case .pending: return LiquidGlassTheme.secondaryInk
        case .active: return LiquidGlassTheme.accentCyan
        case .completed: return LiquidGlassTheme.successMint
        case .skipped: return LiquidGlassTheme.warmStudioGold
        case .failed: return LiquidGlassTheme.alertCoral
        }
    }

    private func statusIcon(_ status: StageStatus, fallback: String) -> String {
        switch status {
        case .completed: return "checkmark.circle.fill"
        case .skipped: return "forward.circle.fill"
        case .failed: return "exclamationmark.circle.fill"
        default: return fallback
        }
    }

    private func statusDetailText(_ item: ProEnhanceStageState) -> String {
        switch item.status {
        case .pending: return item.stage.subtitle
        case .active(let detail): return detail
        case .completed(let summary): return summary
        case .skipped(let reason): return reason
        case .failed(let message): return message
        }
    }
}
