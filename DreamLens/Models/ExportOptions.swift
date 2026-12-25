import Foundation
import UniformTypeIdentifiers

/// Supported high-resolution export formats.
enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case heic = "HEIC"
    case jpeg = "JPEG"
    case png = "PNG"

    var id: String { rawValue }

    var utType: UTType {
        switch self {
        case .heic: return .heic
        case .jpeg: return .jpeg
        case .png: return .png
        }
    }

    var fileExtension: String {
        switch self {
        case .heic: return "heic"
        case .jpeg: return "jpg"
        case .png: return "png"
        }
    }

    var supportsQualitySlider: Bool {
        self != .png
    }

    var subtitle: String {
        switch self {
        case .heic: return "10-bit Display P3 · Compact"
        case .jpeg: return "Universal compatibility"
        case .png: return "Lossless studio master"
        }
    }
}

/// Output pixel resolution target.
enum ExportResolution: String, CaseIterable, Identifiable, Sendable {
    case original = "Original"
    case uhd4K = "4K (3840px)"
    case px2048 = "2048px"
    case px1080 = "1080px"

    var id: String { rawValue }

    var maxDimension: CGFloat? {
        switch self {
        case .original: return nil
        case .uhd4K: return 3840
        case .px2048: return 2048
        case .px1080: return 1080
        }
    }
}

/// Color profile embedded during export.
enum ExportColorSpace: String, CaseIterable, Identifiable, Sendable {
    case displayP3 = "Display P3"
    case sRGB = "sRGB"

    var id: String { rawValue }
}

/// User-selected configuration inside `ExportSheet`.
struct ExportOptions: Equatable, Sendable {
    var format: ExportFormat = .heic
    var resolution: ExportResolution = .original
    var colorSpace: ExportColorSpace = .displayP3
    var quality: Double = 0.92
    var preserveMetadata: Bool = true
}
