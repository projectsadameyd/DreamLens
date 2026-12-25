import CoreGraphics
import Foundation

/// Results emitted by Stage 1 (`VisionAnalyzerService`) using Apple's on-device Vision & Core Image frameworks.
/// Normalized bounding boxes use Core Image / Vision lower-left origin `(0...1, 0...1)`.
struct SceneAnalysisResult: Equatable, Sendable {
    var faceCount: Int
    var faceBoundingBoxes: [CGRect]
    var eyeRegions: [CGRect]
    var mouthRegions: [CGRect]
    var horizonAngleDegrees: Double
    var averageLuminance: Double          // 0 ... 1
    var highlightClipping: Double         // fraction of pixels near white
    var shadowClipping: Double            // fraction of pixels near black
    var histogramBins: [Double]           // 32 normalized bins for UI histogram preview
    var suggestedAspectRatio: AspectRatioPreset
    var recommendedExposureEV: Double
    var recommendedShadowLift: Double
    var recommendedHighlightRecovery: Double
    var sceneSummary: String
    var analyzedAt: Date

    var isUnderexposed: Bool { averageLuminance < 0.36 }
    var isOverexposed: Bool { averageLuminance > 0.72 }
    var needsStraightening: Bool { abs(horizonAngleDegrees) >= 0.4 }
    var hasFaces: Bool { faceCount > 0 }

    static let empty = SceneAnalysisResult(
        faceCount: 0,
        faceBoundingBoxes: [],
        eyeRegions: [],
        mouthRegions: [],
        horizonAngleDegrees: 0,
        averageLuminance: 0.5,
        highlightClipping: 0,
        shadowClipping: 0,
        histogramBins: Array(repeating: 0.0, count: 32),
        suggestedAspectRatio: .free,
        recommendedExposureEV: 0,
        recommendedShadowLift: 0,
        recommendedHighlightRecovery: 0,
        sceneSummary: "Not yet analyzed",
        analyzedAt: Date()
    )
}
