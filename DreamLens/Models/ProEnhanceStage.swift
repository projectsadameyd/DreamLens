import Foundation

/// Execution status for a single stage of the Auto Pro Enhance pipeline.
enum StageStatus: Equatable, Sendable {
    case pending
    case active(detail: String)
    case completed(summary: String)
    case skipped(reason: String)
    case failed(String)

    var isFinished: Bool {
        switch self {
        case .completed, .skipped, .failed: return true
        default: return false
        }
    }

    var isActive: Bool {
        if case .active = self { return true }
        return false
    }
}

/// The 4-stage "Auto Pro Enhance" AI pipeline combining Apple Vision, Core Image, and Hugging Face.
enum ProEnhanceStage: Int, CaseIterable, Identifiable, Sendable {
    case sceneAndFaceAnalysis = 1
    case perspectiveAndComposition = 2
    case faceAndPortraitRestoration = 3
    case studioRelightingAndColorGrade = 4

    var id: Int { rawValue }

    var stepNumber: Int { rawValue }

    var title: String {
        switch self {
        case .sceneAndFaceAnalysis:
            return "Scene & Face Analysis"
        case .perspectiveAndComposition:
            return "Perspective & Composition"
        case .faceAndPortraitRestoration:
            return "Face & Portrait Restoration"
        case .studioRelightingAndColorGrade:
            return "Studio Relighting & Grade"
        }
    }

    var subtitle: String {
        switch self {
        case .sceneAndFaceAnalysis:
            return "On-device Vision landmarks, horizon tilt & exposure histogram"
        case .perspectiveAndComposition:
            return "Auto-straighten, lens balance & portrait framing suggestion"
        case .faceAndPortraitRestoration:
            return "Hugging Face clarity, eye catchlights & natural skin micro-texture"
        case .studioRelightingAndColorGrade:
            return "Directional key light, dynamic range recovery & editorial grade"
        }
    }

    var symbolName: String {
        switch self {
        case .sceneAndFaceAnalysis: return "viewfinder.circle.fill"
        case .perspectiveAndComposition: return "crop.rotate"
        case .faceAndPortraitRestoration: return "face.smiling.inverse"
        case .studioRelightingAndColorGrade: return "sun.max.trianglebadge.exclamationmark.fill"
        }
    }

    var engineBadge: String {
        switch self {
        case .sceneAndFaceAnalysis, .perspectiveAndComposition:
            return "On-Device Vision"
        case .faceAndPortraitRestoration:
            return "Hugging Face AI"
        case .studioRelightingAndColorGrade:
            return "HF + Metal Core Image"
        }
    }
}

/// Trackable progress row for UI sheets and the floating glass progress pill.
struct ProEnhanceStageState: Identifiable, Equatable, Sendable {
    let stage: ProEnhanceStage
    var status: StageStatus

    var id: Int { stage.id }

    static func initialList() -> [ProEnhanceStageState] {
        ProEnhanceStage.allCases.map { ProEnhanceStageState(stage: $0, status: .pending) }
    }
}
