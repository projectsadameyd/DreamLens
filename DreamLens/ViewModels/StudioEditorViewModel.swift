import CoreImage
import Foundation
import Observation
import SwiftUI
import UIKit

/// Single freehand mask stroke in normalized `[0, 1]` image coordinate space.
struct MaskStroke: Identifiable, Equatable, Sendable {
    let id = UUID()
    var points: [CGPoint]
    var normalizedWidth: CGFloat
    var isErasing: Bool
}

/// Primary observable ViewModel coordinating the non-destructive edit stack, Metal Core Image renders,
/// Apple Vision analysis, 4-stage Auto Pro Enhance pipeline, Edit with Studio, and Magic Eraser.
@Observable
@MainActor
final class StudioEditorViewModel {
    // MARK: - Images
    var originalImage: UIImage?
    var previewBaseImage: UIImage?
    var renderedImage: UIImage?

    // MARK: - Non-Destructive State
    var parameters: EditParameters = .default
    var layers: [EditLayer] = []
    private(set) var undoStack: [EditorSnapshot] = []
    private(set) var redoStack: [EditorSnapshot] = []

    // MARK: - Canvas & Dock UI State
    var selectedTab: ToolTab = .enhance
    var isDockCollapsed: Bool = false
    var isShowingOriginal: Bool = false
    var splitComparisonEnabled: Bool = false
    var showAnalysisOverlay: Bool = false

    // MARK: - Sheet Presentation
    var showEnhanceSheet: Bool = false
    var showStudioSheet: Bool = false
    var showLayersSheet: Bool = false
    var showExportSheet: Bool = false
    var showSettingsSheet: Bool = false

    // MARK: - Vision Analysis & Subject Matte
    var analysisResult: SceneAnalysisResult?
    var foregroundMask: CIImage?
    var isAnalyzingScene: Bool = false

    // MARK: - Multi-Step Pro Enhance State
    var enhanceStages: [ProEnhanceStageState] = ProEnhanceStageState.initialList()
    var isRunningProEnhance: Bool = false
    var proEnhanceProgress: Double = 0
    var activeTaskTitle: String?
    var activeTaskSubtitle: String?
    var activeTaskStep: Int = 0
    var activeTaskTotalSteps: Int = 0

    // MARK: - Studio AI & Magic Eraser State
    var studioPromptDraft: String = ""
    var selectedPreset: StudioPreset? = nil
    var selectedEditRegion: StudioEditRegion = .fullImage
    var maskStrokes: [MaskStroke] = []
    var brushSize: Double = 0.065            // normalized fraction of image width
    var isEraseBrushMode: Bool = false
    var isBrushOverlayActive: Bool = false

    // MARK: - Alerts / Feedback
    var toastMessage: String?
    var errorBanner: String?
    var showMissingTokenAlert: Bool = false

    private var activeAITask: Task<Void, Never>?
    private var renderTask: Task<Void, Never>?
    private var pendingUndoSnapshot: EditorSnapshot?

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var isProcessingAI: Bool { activeTaskTitle != nil }
    var hasMaskStrokes: Bool { !maskStrokes.isEmpty }

    var shouldShowBrushOverlay: Bool {
        selectedTab == .magicEraser || (selectedTab == .studioAI && isBrushOverlayActive)
    }

    // MARK: - Lifecycle & Photo Loading

    func loadImage(_ rawImage: UIImage) {
        let normalized = rawImage.normalizedOrientation()
        activeAITask?.cancel()
        renderTask?.cancel()

        originalImage = normalized
        previewBaseImage = ImagePipelineManager.shared.makePreviewBaseImage(from: normalized)
        renderedImage = previewBaseImage

        parameters = .default
        layers = [
            EditLayer(
                name: "Base Photograph",
                kind: .original,
                isVisible: true,
                opacity: 1.0
            )
        ]
        undoStack.removeAll()
        redoStack.removeAll()
        maskStrokes.removeAll()
        selectedPreset = nil
        studioPromptDraft = ""
        analysisResult = nil
        foregroundMask = nil
        enhanceStages = ProEnhanceStageState.initialList()
        splitComparisonEnabled = false
        isShowingOriginal = false
        showAnalysisOverlay = false
        isBrushOverlayActive = false
        errorBanner = nil

        // Run silent background Vision pre-analysis so portrait sliders and Bokeh respond immediately
        Task {
            await performBackgroundVisionPrep(for: normalized)
        }
    }

    func closePhoto() {
        activeAITask?.cancel()
        renderTask?.cancel()
        originalImage = nil
        previewBaseImage = nil
        renderedImage = nil
        layers.removeAll()
        undoStack.removeAll()
        redoStack.removeAll()
        maskStrokes.removeAll()
    }

    private func performBackgroundVisionPrep(for image: UIImage) async {
        isAnalyzingScene = true
        defer { isAnalyzingScene = false }
        let analyzer = VisionAnalyzerService.shared
        if let analysis = try? await analyzer.analyze(image: image) {
            self.analysisResult = analysis
        }
        let mask = await analyzer.generateForegroundMask(for: image)
        self.foregroundMask = mask
        if parameters.studioBokehAmount > 0.01 {
            scheduleRender()
        }
    }

    // MARK: - Undo / Redo / Reset

    func beginParameterEdit(label: String = "Adjustment") {
        if pendingUndoSnapshot == nil {
            pendingUndoSnapshot = EditorSnapshot(
                parameters: parameters,
                layers: layers,
                actionLabel: label
            )
        }
    }

    func endParameterEdit() {
        guard let snapshot = pendingUndoSnapshot else { return }
        pendingUndoSnapshot = nil
        if snapshot.parameters != parameters || snapshot.layers != layers {
            pushUndoSnapshot(snapshot)
        }
    }

    func commitActionSnapshot(label: String) {
        let snapshot = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: label)
        pushUndoSnapshot(snapshot)
    }

    private func pushUndoSnapshot(_ snapshot: EditorSnapshot) {
        undoStack.append(snapshot)
        if undoStack.count > 40 {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        let current = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: "Undo")
        redoStack.append(current)
        parameters = previous.parameters
        layers = previous.layers
        HapticsManager.selection()
        scheduleRender()
        showToast("Undid \(previous.actionLabel)")
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        let current = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: "Redo")
        undoStack.append(current)
        parameters = next.parameters
        layers = next.layers
        HapticsManager.selection()
        scheduleRender()
        showToast("Redid change")
    }

    func resetAllEdits() {
        guard originalImage != nil else { return }
        commitActionSnapshot(label: "Reset All")
        parameters.reset()
        layers = layers.filter { $0.kind == .original }
        maskStrokes.removeAll()
        selectedPreset = nil
        showAnalysisOverlay = false
        HapticsManager.warning()
        scheduleRender()
        showToast("All edits reset")
    }

    // MARK: - Real-Time Metal Core Image Rendering

    func scheduleRender() {
        guard let base = previewBaseImage else { return }
        let snapshotParams = parameters
        let snapshotLayers = layers
        let snapshotAnalysis = analysisResult
        let snapshotMask = foregroundMask

        renderTask?.cancel()
        renderTask = Task.detached(priority: .userInitiated) {
            // Brief 16ms debounce prevents queueing excess frames during rapid slider scrubbing
            try? await Task.sleep(nanoseconds: 16_000_000)
            guard !Task.isCancelled else { return }

            let rendered = ImagePipelineManager.shared.render(
                baseImage: base,
                layers: snapshotLayers,
                parameters: snapshotParams,
                analysis: snapshotAnalysis,
                foregroundMask: snapshotMask
            )
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self.renderedImage = rendered
            }
        }
    }

    func renderFullResolution(maxDimension: CGFloat?) -> UIImage? {
        guard let original = originalImage else { return nil }
        return ImagePipelineManager.shared.render(
            baseImage: original,
            layers: layers,
            parameters: parameters,
            analysis: analysisResult,
            foregroundMask: foregroundMask,
            maxOutputDimension: maxDimension
        )
    }

    // MARK: - Auto-Straighten & Preset Application

    func autoStraightenFromVision() {
        guard let analysis = analysisResult else {
            showToast("Analyzing horizon… try again in a moment")
            return
        }
        commitActionSnapshot(label: "Auto-Straighten")
        withAnimation(LiquidGlassTheme.fluidSpring) {
            parameters.straightenAngle = min(max(analysis.horizonAngleDegrees, -15), 15)
        }
        HapticsManager.success()
        scheduleRender()
        showToast(
            abs(analysis.horizonAngleDegrees) < 0.2
                ? "Horizon already level"
                : String(format: "Straightened by %+.1f°", analysis.horizonAngleDegrees)
        )
    }

    func applyPresetLocalTone(_ preset: StudioPreset) {
        commitActionSnapshot(label: preset.name)
        selectedPreset = preset
        withAnimation(LiquidGlassTheme.fluidSpring) {
            // Blend preset parameters while preserving crop/perspective geometry
            let savedAngle = parameters.straightenAngle
            let savedV = parameters.verticalSkew
            let savedH = parameters.horizontalSkew
            let savedAspect = parameters.aspectRatio
            let savedGrid = parameters.showRuleOfThirds

            parameters = preset.baseParameters
            parameters.straightenAngle = savedAngle
            parameters.verticalSkew = savedV
            parameters.horizontalSkew = savedH
            parameters.aspectRatio = savedAspect
            parameters.showRuleOfThirds = savedGrid
        }
        HapticsManager.selection()
        scheduleRender()
        showToast("Applied \(preset.name) tone")
    }

    // MARK: - Layer Stack Management

    func toggleLayerVisibility(id: UUID) {
        guard let idx = layers.firstIndex(where: { $0.id == id }), layers[idx].kind != .original else { return }
        commitActionSnapshot(label: "Layer Visibility")
        layers[idx].isVisible.toggle()
        HapticsManager.selection()
        scheduleRender()
    }

    func updateLayerOpacity(id: UUID, opacity: Double) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].opacity = min(max(opacity, 0), 1)
        scheduleRender()
    }

    func deleteLayer(id: UUID) {
        guard let idx = layers.firstIndex(where: { $0.id == id }), layers[idx].kind != .original else { return }
        commitActionSnapshot(label: "Delete Layer")
        let removedName = layers[idx].name
        layers.remove(at: idx)
        HapticsManager.warning()
        scheduleRender()
        showToast("Removed \(removedName)")
    }

    // MARK: - Mask Brush Helpers

    func undoMaskStroke() {
        guard !maskStrokes.isEmpty else { return }
        maskStrokes.removeLast()
        HapticsManager.selection()
    }

    func clearMaskStrokes() {
        guard !maskStrokes.isEmpty else { return }
        maskStrokes.removeAll()
        HapticsManager.selection()
    }

    /// Rasterizes user freehand brush strokes into a binary mask image (`white` = edit/erase, `black` = keep).
    func rasterizeMaskImage(matching image: UIImage) -> UIImage? {
        guard !maskStrokes.isEmpty else { return nil }
        let size = image.size
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = true

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.black.cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setLineCap(.round)
            cg.setLineJoin(.round)

            for stroke in maskStrokes {
                guard let first = stroke.points.first else { continue }
                cg.setStrokeColor(stroke.isErasing ? UIColor.black.cgColor : UIColor.white.cgColor)
                cg.setLineWidth(stroke.normalizedWidth * size.width)
                cg.beginPath()
                cg.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                if stroke.points.count == 1 {
                    cg.addLine(to: CGPoint(x: first.x * size.width + 0.5, y: first.y * size.height))
                } else {
                    for pt in stroke.points.dropFirst() {
                        cg.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                    }
                }
                cg.strokePath()
            }
        }
    }

    // MARK: - 4-Stage Multi-Step "Auto Pro Enhance" Pipeline

    func startAutoProEnhance(config: ModelConfig, allowLocalOnlyFallback: Bool = false) {
        guard let sourceImage = renderedImage ?? originalImage else { return }
        let hasToken = KeychainManager.shared.hasHuggingFaceToken

        if !hasToken && !allowLocalOnlyFallback {
            showMissingTokenAlert = true
            return
        }

        activeAITask?.cancel()
        enhanceStages = ProEnhanceStageState.initialList()
        isRunningProEnhance = true
        proEnhanceProgress = 0.06
        errorBanner = nil
        activeTaskTotalSteps = 4

        let snapshotBefore = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: "Auto Pro Enhance")

        activeAITask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.isRunningProEnhance = false
                self.activeTaskTitle = nil
                self.activeTaskSubtitle = nil
                self.activeTaskStep = 0
                self.activeTaskTotalSteps = 0
            }

            do {
                // Stage 1 — Scene & Face Analysis (Apple Vision on-device)
                self.updateStage(.sceneAndFaceAnalysis, status: .active(detail: "Detecting faces, horizon & histogram…"), progress: 0.14)
                let analysis = try await VisionAnalyzerService.shared.analyze(image: sourceImage)
                let fgMask = await VisionAnalyzerService.shared.generateForegroundMask(for: sourceImage)
                try Task.checkCancellation()

                self.analysisResult = analysis
                self.foregroundMask = fgMask
                self.updateStage(.sceneAndFaceAnalysis, status: .completed(summary: analysis.sceneSummary), progress: 0.28)
                HapticsManager.detent()

                // Stage 2 — Perspective & Composition Correction
                self.updateStage(.perspectiveAndComposition, status: .active(detail: "Leveling horizon & framing balance…"), progress: 0.36)
                var enhancedParams = self.parameters
                if analysis.needsStraightening {
                    enhancedParams.straightenAngle = min(max(analysis.horizonAngleDegrees, -15), 15)
                }
                if analysis.hasFaces && enhancedParams.aspectRatio == .free {
                    enhancedParams.aspectRatio = analysis.suggestedAspectRatio
                }
                enhancedParams.exposure = min(max(analysis.recommendedExposureEV * 0.72, -0.5), 0.65)
                enhancedParams.shadows = analysis.recommendedShadowLift
                enhancedParams.highlights = analysis.recommendedHighlightRecovery
                self.parameters = enhancedParams
                self.scheduleRender()

                let compSummary = analysis.needsStraightening
                    ? String(format: "Leveled %+.1f° · %@", analysis.horizonAngleDegrees, enhancedParams.aspectRatio.rawValue)
                    : "Framing balanced · \(enhancedParams.aspectRatio.rawValue)"
                self.updateStage(.perspectiveAndComposition, status: .completed(summary: compSummary), progress: 0.48)
                HapticsManager.detent()

                // Stage 3 — Face & Portrait Restoration (Hugging Face API)
                let preRestoreImage = self.renderFullResolution(maxDimension: CGFloat(config.maxInferenceDimension)) ?? sourceImage
                var workingAIImage = preRestoreImage

                if hasToken {
                    self.updateStage(.faceAndPortraitRestoration, status: .active(detail: "Calling Hugging Face restoration model…"), progress: 0.56)
                    let restoreResult = try await HuggingFaceService.shared.restorePortrait(
                        image: preRestoreImage,
                        analysis: analysis,
                        config: config,
                        onStatus: { [weak self] status in
                            Task { @MainActor in
                                self?.updateStage(.faceAndPortraitRestoration, status: .active(detail: status), progress: 0.64)
                            }
                        }
                    )
                    try Task.checkCancellation()
                    workingAIImage = restoreResult.image
                    if let pngData = restoreResult.image.jpegData(compressionQuality: 0.92) {
                        self.layers.append(
                            EditLayer(
                                name: "Face Restoration",
                                kind: .faceRestoration,
                                isVisible: true,
                                opacity: 0.85,
                                promptUsed: restoreResult.optimizedPrompt.positivePrompt,
                                negativePromptUsed: restoreResult.optimizedPrompt.negativePrompt,
                                modelUsed: restoreResult.modelID,
                                overlayPNGData: pngData
                            )
                        )
                    }
                    self.updateStage(.faceAndPortraitRestoration, status: .completed(summary: "Natural clarity & skin detail enhanced"), progress: 0.74)
                } else {
                    enhancedParams.faceDetail = max(enhancedParams.faceDetail, 0.36)
                    enhancedParams.eyeBrighten = max(enhancedParams.eyeBrighten, 0.28)
                    enhancedParams.skinToneBalance = 0.08
                    self.parameters = enhancedParams
                    self.updateStage(.faceAndPortraitRestoration, status: .skipped(reason: "Local portrait detail applied (no HF token)"), progress: 0.74)
                }
                HapticsManager.detent()

                // Stage 4 — Studio Relighting & Editorial Color Grade
                self.updateStage(.studioRelightingAndColorGrade, status: .active(detail: "Sculpting studio lighting & tonal grade…"), progress: 0.82)
                if hasToken {
                    do {
                        let relightResult = try await HuggingFaceService.shared.relightPortrait(
                            image: workingAIImage,
                            azimuth: 310,
                            elevation: 0.56,
                            warmth: 0.24,
                            intensity: 0.42,
                            config: config,
                            onStatus: { [weak self] status in
                                Task { @MainActor in
                                    self?.updateStage(.studioRelightingAndColorGrade, status: .active(detail: status), progress: 0.90)
                                }
                            }
                        )
                        try Task.checkCancellation()
                        if let pngData = relightResult.image.jpegData(compressionQuality: 0.92) {
                            self.layers.append(
                                EditLayer(
                                    name: "Pro Studio Relight",
                                    kind: .proEnhance,
                                    isVisible: true,
                                    opacity: 0.78,
                                    promptUsed: relightResult.optimizedPrompt.positivePrompt,
                                    negativePromptUsed: relightResult.optimizedPrompt.negativePrompt,
                                    modelUsed: relightResult.modelID,
                                    overlayPNGData: pngData
                                )
                            )
                        }
                    } catch {
                        // Graceful degradation: still finish Stage 4 with Metal Core Image studio grade
                        if case HuggingFaceError.cancelled = error { throw error }
                    }
                }

                // Editorial finishing pass on Core Image
                enhancedParams.contrast = max(enhancedParams.contrast, 0.12)
                enhancedParams.vibrance = max(enhancedParams.vibrance, 0.14)
                enhancedParams.clarity = max(enhancedParams.clarity, 0.16)
                enhancedParams.sharpening = max(enhancedParams.sharpening, 0.22)
                enhancedParams.vignette = max(enhancedParams.vignette, 0.18)
                enhancedParams.relightEnabled = true
                enhancedParams.relightAzimuth = 310
                enhancedParams.relightElevation = 0.56
                enhancedParams.relightIntensity = 0.35
                enhancedParams.relightWarmth = 0.22
                self.parameters = enhancedParams

                self.pushUndoSnapshot(snapshotBefore)
                self.scheduleRender()
                self.updateStage(.studioRelightingAndColorGrade, status: .completed(summary: "Editorial finish ready"), progress: 1.0)
                HapticsManager.success()
                self.showToast("Auto Pro Enhance complete")

            } catch is CancellationError {
                self.showToast("Pro Enhance cancelled")
            } catch HuggingFaceError.cancelled {
                self.showToast("Pro Enhance cancelled")
            } catch {
                self.errorBanner = error.localizedDescription
                if let activeIdx = self.enhanceStages.firstIndex(where: { $0.status.isActive }) {
                    self.enhanceStages[activeIdx].status = .failed(error.localizedDescription)
                }
                HapticsManager.error()
            }
        }
    }

    private func updateStage(_ stage: ProEnhanceStage, status: StageStatus, progress: Double) {
        if let idx = enhanceStages.firstIndex(where: { $0.stage == stage }) {
            enhanceStages[idx].status = status
        }
        proEnhanceProgress = progress
        activeTaskTitle = "Pro Enhance · \(stage.title)"
        activeTaskStep = stage.stepNumber
        switch status {
        case .active(let detail): activeTaskSubtitle = detail
        case .completed(let summary): activeTaskSubtitle = summary
        case .skipped(let reason): activeTaskSubtitle = reason
        case .failed(let message): activeTaskSubtitle = message
        case .pending: activeTaskSubtitle = stage.subtitle
        }
    }

    // MARK: - Edit with Studio (Prompt-Based Generative Editing)

    func runStudioEdit(
        userPrompt: String,
        region: StudioEditRegion,
        preset: StudioPreset?,
        guidanceScale: Double,
        strength: Double,
        config: ModelConfig
    ) {
        guard KeychainManager.shared.hasHuggingFaceToken else {
            showMissingTokenAlert = true
            return
        }
        guard let sourceImage = renderFullResolution(maxDimension: CGFloat(config.maxInferenceDimension)) ?? originalImage else {
            return
        }

        var optimized = PromptOptimizer.shared.optimize(
            for: .generativeEdit(userPrompt: userPrompt, region: region, preset: preset)
        )
        optimized = OptimizedPrompt(
            positivePrompt: optimized.positivePrompt,
            negativePrompt: optimized.negativePrompt,
            guidanceScale: guidanceScale,
            strength: strength,
            inferenceSteps: optimized.inferenceSteps,
            appliedTechniques: optimized.appliedTechniques
        )

        let maskImage: UIImage?
        switch region {
        case .paintedMask:
            maskImage = rasterizeMaskImage(matching: sourceImage)
            if maskImage == nil {
                errorBanner = "Paint a mask area on the photo first before running a masked edit."
                HapticsManager.warning()
                return
            }
        case .background:
            maskImage = buildBackgroundMaskUIImage(matching: sourceImage)
        default:
            maskImage = nil
        }

        activeAITask?.cancel()
        errorBanner = nil
        activeTaskTitle = "Edit with Studio"
        activeTaskSubtitle = "Optimizing prompt & calling Hugging Face…"
        activeTaskStep = 0
        activeTaskTotalSteps = 0

        let snapshotBefore = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: preset?.name ?? "Studio AI Edit")

        activeAITask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.activeTaskTitle = nil
                self.activeTaskSubtitle = nil
            }

            do {
                let result = try await HuggingFaceService.shared.applyStudioEdit(
                    image: sourceImage,
                    maskImage: maskImage,
                    prompt: optimized,
                    config: config,
                    onStatus: { [weak self] status in
                        Task { @MainActor in
                            self?.activeTaskSubtitle = status
                        }
                    }
                )
                try Task.checkCancellation()

                if let pngData = result.image.jpegData(compressionQuality: 0.92) {
                    let layerName = preset?.name ?? "Studio AI"
                    self.layers.append(
                        EditLayer(
                            name: layerName,
                            kind: region == .background ? .backgroundReplacement : .studioGenerative,
                            isVisible: true,
                            opacity: 1.0,
                            promptUsed: result.optimizedPrompt.positivePrompt,
                            negativePromptUsed: result.optimizedPrompt.negativePrompt,
                            modelUsed: result.modelID,
                            overlayPNGData: pngData
                        )
                    )
                    self.pushUndoSnapshot(snapshotBefore)
                    self.showStudioSheet = false
                    self.maskStrokes.removeAll()
                    self.scheduleRender()
                    HapticsManager.success()
                    self.showToast("\(layerName) layer created")
                }
            } catch is CancellationError {
                self.showToast("Studio edit cancelled")
            } catch HuggingFaceError.cancelled {
                self.showToast("Studio edit cancelled")
            } catch {
                self.errorBanner = error.localizedDescription
                HapticsManager.error()
            }
        }
    }

    // MARK: - Magic Eraser (Inpainting)

    func runMagicEraser(config: ModelConfig) {
        guard !maskStrokes.isEmpty else {
            errorBanner = "Brush over the object or person you want to remove."
            HapticsManager.warning()
            return
        }
        guard KeychainManager.shared.hasHuggingFaceToken else {
            showMissingTokenAlert = true
            return
        }
        guard let sourceImage = renderFullResolution(maxDimension: CGFloat(config.maxInferenceDimension)) ?? originalImage,
              let maskImage = rasterizeMaskImage(matching: sourceImage) else {
            return
        }

        activeAITask?.cancel()
        errorBanner = nil
        activeTaskTitle = "Magic Eraser"
        activeTaskSubtitle = "Preparing inpainting mask…"
        activeTaskStep = 0
        activeTaskTotalSteps = 0

        let snapshotBefore = EditorSnapshot(parameters: parameters, layers: layers, actionLabel: "Magic Eraser")

        activeAITask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.activeTaskTitle = nil
                self.activeTaskSubtitle = nil
            }

            do {
                let result = try await HuggingFaceService.shared.inpaintMagicEraser(
                    image: sourceImage,
                    maskImage: maskImage,
                    config: config,
                    onStatus: { [weak self] status in
                        Task { @MainActor in
                            self?.activeTaskSubtitle = status
                        }
                    }
                )
                try Task.checkCancellation()

                if let pngData = result.image.jpegData(compressionQuality: 0.92) {
                    self.layers.append(
                        EditLayer(
                            name: "Magic Eraser",
                            kind: .magicEraser,
                            isVisible: true,
                            opacity: 1.0,
                            promptUsed: result.optimizedPrompt.positivePrompt,
                            negativePromptUsed: result.optimizedPrompt.negativePrompt,
                            modelUsed: result.modelID,
                            overlayPNGData: pngData
                        )
                    )
                    self.pushUndoSnapshot(snapshotBefore)
                    self.maskStrokes.removeAll()
                    self.scheduleRender()
                    HapticsManager.success()
                    self.showToast("Object erased seamlessly")
                }
            } catch is CancellationError {
                self.showToast("Magic Eraser cancelled")
            } catch HuggingFaceError.cancelled {
                self.showToast("Magic Eraser cancelled")
            } catch {
                self.errorBanner = error.localizedDescription
                HapticsManager.error()
            }
        }
    }

    func cancelActiveTask() {
        activeAITask?.cancel()
        activeAITask = nil
        isRunningProEnhance = false
        activeTaskTitle = nil
        activeTaskSubtitle = nil
        HapticsManager.selection()
    }

    // MARK: - Helpers

    private func buildBackgroundMaskUIImage(matching image: UIImage) -> UIImage? {
        guard let fgMask = foregroundMask else { return nil }
        let targetSize = image.size
        let rect = CGRect(origin: .zero, size: targetSize)
        let sx = targetSize.width / max(fgMask.extent.width, 1)
        let sy = targetSize.height / max(fgMask.extent.height, 1)
        let scaled = fgMask.transformed(by: CGAffineTransform(scaleX: sx, y: sy)).cropped(to: rect)
        let inverted = scaled.applyingFilter("CIColorInvert")
        guard let cg = ImagePipelineManager.shared.ciContext.createCGImage(inverted, from: rect) else {
            return nil
        }
        return UIImage(cgImage: cg)
    }

    func showToast(_ message: String) {
        withAnimation(LiquidGlassTheme.fluidSpring) {
            toastMessage = message
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if self.toastMessage == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    self.toastMessage = nil
                }
            }
        }
    }
}
