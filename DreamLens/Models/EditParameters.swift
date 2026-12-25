import CoreGraphics
import Foundation

/// Standard photography aspect ratios for framing and crop composition.
enum AspectRatioPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case free = "Original"
    case square = "1:1"
    case portrait4x5 = "4:5"
    case portrait2x3 = "2:3"
    case landscape3x2 = "3:2"
    case cinema16x9 = "16:9"
    case editorial9x16 = "9:16"

    var id: String { rawValue }

    /// Target width / height ratio, or `nil` when keeping the image's natural aspect ratio.
    var ratio: CGFloat? {
        switch self {
        case .free: return nil
        case .square: return 1.0
        case .portrait4x5: return 4.0 / 5.0
        case .portrait2x3: return 2.0 / 3.0
        case .landscape3x2: return 3.0 / 2.0
        case .cinema16x9: return 16.0 / 9.0
        case .editorial9x16: return 9.0 / 16.0
        }
    }

    var symbolName: String {
        switch self {
        case .free: return "aspectratio"
        case .square: return "square"
        case .portrait4x5: return "rectangle.portrait"
        case .portrait2x3: return "rectangle.portrait"
        case .landscape3x2: return "rectangle"
        case .cinema16x9: return "rectangle.ratio.16.to.9"
        case .editorial9x16: return "rectangle.portrait"
        }
    }
}

/// 5-point spline curve used by Core Image `CIToneCurve`.
/// Coordinates live in normalized `[0, 1]` space where `x` is input luminance and `y` is output luminance.
struct ToneCurvePoints: Codable, Equatable, Sendable {
    var blackY: Double = 0.0        // x = 0.0
    var shadowY: Double = 0.25      // x = 0.25
    var midtoneY: Double = 0.50     // x = 0.50
    var highlightY: Double = 0.75   // x = 0.75
    var whiteY: Double = 1.0        // x = 1.0

    static let linear = ToneCurvePoints()

    var isLinear: Bool {
        abs(blackY - 0.0) < 0.002 &&
        abs(shadowY - 0.25) < 0.002 &&
        abs(midtoneY - 0.50) < 0.002 &&
        abs(highlightY - 0.75) < 0.002 &&
        abs(whiteY - 1.0) < 0.002
    }

    var controlPoints: [CGPoint] {
        [
            CGPoint(x: 0.0, y: min(max(blackY, 0.0), 1.0)),
            CGPoint(x: 0.25, y: min(max(shadowY, 0.0), 1.0)),
            CGPoint(x: 0.50, y: min(max(midtoneY, 0.0), 1.0)),
            CGPoint(x: 0.75, y: min(max(highlightY, 0.0), 1.0)),
            CGPoint(x: 1.0, y: min(max(whiteY, 0.0), 1.0))
        ]
    }

    subscript(index: Int) -> Double {
        get {
            switch index {
            case 0: return blackY
            case 1: return shadowY
            case 2: return midtoneY
            case 3: return highlightY
            default: return whiteY
            }
        }
        set {
            let clamped = min(max(newValue, 0.0), 1.0)
            switch index {
            case 0: blackY = clamped
            case 1: shadowY = clamped
            case 2: midtoneY = clamped
            case 3: highlightY = clamped
            default: whiteY = clamped
            }
        }
    }
}

/// Complete non-destructive parameter state for the DreamLens Metal/Core Image studio engine.
struct EditParameters: Codable, Equatable, Sendable {
    // MARK: - Enhance
    var faceDetail: Double = 0.0            // 0 ... 1
    var skinToneBalance: Double = 0.0       // -1 ... 1 (cool ... warm golden)
    var eyeBrighten: Double = 0.0           // 0 ... 1
    var teethBrighten: Double = 0.0         // 0 ... 1

    // MARK: - Perspective & Crop
    var straightenAngle: Double = 0.0       // -15 ... 15 degrees
    var verticalSkew: Double = 0.0          // -1 ... 1
    var horizontalSkew: Double = 0.0        // -1 ... 1
    var aspectRatio: AspectRatioPreset = .free
    var showRuleOfThirds: Bool = false

    // MARK: - Light & Color
    var exposure: Double = 0.0              // -2 ... 2 EV
    var contrast: Double = 0.0              // -1 ... 1
    var highlights: Double = 0.0            // -1 ... 1
    var shadows: Double = 0.0               // -1 ... 1
    var whites: Double = 0.0                // -1 ... 1
    var blacks: Double = 0.0                // -1 ... 1
    var temperature: Double = 0.0           // -1 ... 1 (cool ... warm)
    var tint: Double = 0.0                  // -1 ... 1 (green ... magenta)
    var vibrance: Double = 0.0              // -1 ... 1
    var toneCurve: ToneCurvePoints = .linear

    // MARK: - Studio Relight & Bokeh
    var relightEnabled: Bool = false
    var relightAzimuth: Double = 315.0      // 0 ... 360 degrees (315° = top-left key light)
    var relightElevation: Double = 0.55     // 0 ... 1 (distance from center on pad)
    var relightIntensity: Double = 0.45     // 0 ... 1
    var relightWarmth: Double = 0.25        // -1 ... 1 (cool blue ... golden amber)
    var studioBokehAmount: Double = 0.0     // 0 ... 1

    // MARK: - Effects & Finish
    var filmGrain: Double = 0.0             // 0 ... 1
    var vignette: Double = 0.0              // 0 ... 1
    var clarity: Double = 0.0               // -1 ... 1
    var sharpening: Double = 0.0            // 0 ... 1

    static let `default` = EditParameters()

    var isDefault: Bool {
        self == Self.default
    }

    var hasLightColorEdits: Bool {
        exposure != 0 || contrast != 0 || highlights != 0 || shadows != 0 ||
        whites != 0 || blacks != 0 || temperature != 0 || tint != 0 ||
        vibrance != 0 || !toneCurve.isLinear
    }

    var hasPerspectiveEdits: Bool {
        straightenAngle != 0 || verticalSkew != 0 || horizontalSkew != 0 || aspectRatio != .free
    }

    var hasEffectsEdits: Bool {
        filmGrain != 0 || vignette != 0 || clarity != 0 || sharpening != 0
    }

    mutating func reset() {
        self = Self.default
    }

    mutating func resetLightAndColor() {
        exposure = 0
        contrast = 0
        highlights = 0
        shadows = 0
        whites = 0
        blacks = 0
        temperature = 0
        tint = 0
        vibrance = 0
        toneCurve = .linear
    }

    mutating func resetPerspective() {
        straightenAngle = 0
        verticalSkew = 0
        horizontalSkew = 0
        aspectRatio = .free
    }

    mutating func resetEffects() {
        filmGrain = 0
        vignette = 0
        clarity = 0
        sharpening = 0
    }
}
