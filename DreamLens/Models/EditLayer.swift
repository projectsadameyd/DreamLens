import Foundation

/// Categorizes each non-destructive layer inside the DreamLens edit stack.
enum LayerKind: String, Codable, Sendable {
    case original
    case proEnhance
    case faceRestoration
    case studioGenerative
    case magicEraser
    case backgroundReplacement
    case adjustmentSnapshot

    var displayLabel: String {
        switch self {
        case .original: return "Base Photo"
        case .proEnhance: return "Pro Enhance"
        case .faceRestoration: return "Face Restore"
        case .studioGenerative: return "Studio AI"
        case .magicEraser: return "Magic Eraser"
        case .backgroundReplacement: return "Background"
        case .adjustmentSnapshot: return "Color Grade"
        }
    }

    var symbolName: String {
        switch self {
        case .original: return "photo"
        case .proEnhance: return "sparkles"
        case .faceRestoration: return "face.smiling"
        case .studioGenerative: return "wand.and.stars"
        case .magicEraser: return "eraser.fill"
        case .backgroundReplacement: return "person.and.background.dotted"
        case .adjustmentSnapshot: return "slider.horizontal.3"
        }
    }
}

/// A single non-destructive layer composited above the base photograph.
/// Generative and AI layers store compressed PNG/JPEG bitmap data alongside metadata.
struct EditLayer: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var kind: LayerKind
    var isVisible: Bool
    var opacity: Double
    let createdAt: Date
    var promptUsed: String?
    var negativePromptUsed: String?
    var modelUsed: String?
    var overlayPNGData: Data?
    var parametersSnapshot: EditParameters?

    init(
        id: UUID = UUID(),
        name: String,
        kind: LayerKind,
        isVisible: Bool = true,
        opacity: Double = 1.0,
        createdAt: Date = Date(),
        promptUsed: String? = nil,
        negativePromptUsed: String? = nil,
        modelUsed: String? = nil,
        overlayPNGData: Data? = nil,
        parametersSnapshot: EditParameters? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.isVisible = isVisible
        self.opacity = min(max(opacity, 0.0), 1.0)
        self.createdAt = createdAt
        self.promptUsed = promptUsed
        self.negativePromptUsed = negativePromptUsed
        self.modelUsed = modelUsed
        self.overlayPNGData = overlayPNGData
        self.parametersSnapshot = parametersSnapshot
    }
}

/// Immutable editor state snapshot pushed to the Undo/Redo stacks.
struct EditorSnapshot: Equatable, Sendable {
    let parameters: EditParameters
    let layers: [EditLayer]
    let actionLabel: String
}
