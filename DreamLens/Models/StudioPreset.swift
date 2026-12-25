import Foundation
import SwiftUI

/// Targeted area for localized "Edit with Studio" generative prompts.
enum StudioEditRegion: String, CaseIterable, Identifiable, Sendable {
    case fullImage = "Full Photo"
    case paintedMask = "Mask Brush"
    case background = "Background"
    case subject = "Subject"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .fullImage: return "photo.fill"
        case .paintedMask: return "paintbrush.pointed.fill"
        case .background: return "square.stack.3d.down.right.fill"
        case .subject: return "person.crop.rectangle.fill"
        }
    }

    var promptHint: String {
        switch self {
        case .fullImage:
            return "Preserve composition and identity across the entire frame"
        case .paintedMask:
            return "Modify only the brushed region with seamless feathered blending"
        case .background:
            return "Replace or relight only the background while keeping subject edges natural"
        case .subject:
            return "Refine lighting, wardrobe, or detail on the primary subject"
        }
    }
}

/// Curated Pro Studio Presets available inside "Edit with Studio".
struct StudioPreset: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let tagline: String
    let symbolName: String
    let promptTemplate: String
    let guidanceScale: Double
    let strength: Double
    let accentHex: String
    let secondaryHex: String
    let baseParameters: EditParameters

    var accentColor: Color { Color(hex: accentHex) }
    var secondaryColor: Color { Color(hex: secondaryHex) }

    static let curated: [StudioPreset] = [
        StudioPreset(
            id: "editorial-portrait",
            name: "Editorial Portrait",
            tagline: "85mm magazine polish",
            symbolName: "camera.aperture",
            promptTemplate: "Transform into a high-fashion editorial portrait shot on a medium-format camera with an 85mm f/1.4 lens, sculpted softbox key lighting, clean tonal separation, natural skin pores, and crisp eye catchlights",
            guidanceScale: 6.5,
            strength: 0.42,
            accentHex: "D8C3A5",
            secondaryHex: "5C5470",
            baseParameters: {
                var p = EditParameters()
                p.contrast = 0.14
                p.highlights = -0.18
                p.shadows = 0.16
                p.clarity = 0.18
                p.sharpening = 0.25
                p.faceDetail = 0.35
                p.eyeBrighten = 0.25
                p.vignette = 0.22
                p.filmGrain = 0.12
                return p
            }()
        ),
        StudioPreset(
            id: "golden-hour",
            name: "Golden Hour",
            tagline: "Warm sunset rim light",
            symbolName: "sun.horizon.fill",
            promptTemplate: "Add rich warm golden-hour sunlight grazing from the left side with luminous hair rim light, gentle amber atmospheric glow, lifted natural shadows, and balanced sunlit skin tones",
            guidanceScale: 6.8,
            strength: 0.46,
            accentHex: "F5A623",
            secondaryHex: "D94F30",
            baseParameters: {
                var p = EditParameters()
                p.temperature = 0.28
                p.tint = 0.06
                p.exposure = 0.12
                p.highlights = -0.15
                p.shadows = 0.22
                p.vibrance = 0.18
                p.relightEnabled = true
                p.relightAzimuth = 285
                p.relightElevation = 0.62
                p.relightIntensity = 0.52
                p.relightWarmth = 0.72
                p.vignette = 0.18
                return p
            }()
        ),
        StudioPreset(
            id: "high-key-studio",
            name: "High-Key Studio",
            tagline: "Clean luminous beauty",
            symbolName: "light.max",
            promptTemplate: "Place in an airy high-key commercial studio with wrap-around octabox lighting, clean soft white backdrop, luminous even skin illumination, crisp micro-contrast, and subtle natural shadows under the chin",
            guidanceScale: 6.2,
            strength: 0.48,
            accentHex: "A8E6FF",
            secondaryHex: "F5F7FA",
            baseParameters: {
                var p = EditParameters()
                p.exposure = 0.32
                p.whites = 0.22
                p.shadows = 0.34
                p.highlights = -0.24
                p.contrast = -0.06
                p.skinToneBalance = 0.05
                p.eyeBrighten = 0.30
                p.teethBrighten = 0.22
                p.clarity = 0.12
                return p
            }()
        ),
        StudioPreset(
            id: "moody-cinema",
            name: "Moody Cinema",
            tagline: "35mm dramatic grade",
            symbolName: "film.fill",
            promptTemplate: "Grade like a cinematic 35mm film still with dramatic directional chiaroscuro lighting, rich deep shadows, cool slate-teal shadow undertones, warm tungsten highlights, and authentic organic film grain",
            guidanceScale: 7.0,
            strength: 0.48,
            accentHex: "3E92CC",
            secondaryHex: "1C2541",
            baseParameters: {
                var p = EditParameters()
                p.exposure = -0.14
                p.contrast = 0.28
                p.blacks = -0.16
                p.highlights = -0.20
                p.temperature = -0.14
                p.vibrance = -0.08
                p.clarity = 0.22
                p.filmGrain = 0.26
                p.vignette = 0.36
                p.relightEnabled = true
                p.relightAzimuth = 315
                p.relightElevation = 0.58
                p.relightIntensity = 0.55
                p.relightWarmth = -0.35
                return p
            }()
        ),
        StudioPreset(
            id: "natural-daylight",
            name: "Natural Daylight",
            tagline: "True-to-life clarity",
            symbolName: "sun.max.fill",
            promptTemplate: "Enhance with crisp diffused north-facing window daylight, true-to-life neutral color balance, refined dynamic range, natural complexion texture, and soft optical depth separation",
            guidanceScale: 5.8,
            strength: 0.34,
            accentHex: "7CD992",
            secondaryHex: "3B8EA5",
            baseParameters: {
                var p = EditParameters()
                p.exposure = 0.08
                p.highlights = -0.16
                p.shadows = 0.20
                p.vibrance = 0.14
                p.clarity = 0.12
                p.sharpening = 0.20
                p.faceDetail = 0.25
                return p
            }()
        ),
        StudioPreset(
            id: "fashion-rim",
            name: "Fashion Rim Light",
            tagline: "Sculpted edge glow",
            symbolName: "sparkles",
            promptTemplate: "Apply sleek studio edge rim lighting from behind-left and behind-right with subtle cool magenta-silver specular contours, rich dark studio backdrop, razor-sharp hair strands, and editorial color harmony",
            guidanceScale: 7.2,
            strength: 0.50,
            accentHex: "C77DFF",
            secondaryHex: "5A189A",
            baseParameters: {
                var p = EditParameters()
                p.contrast = 0.22
                p.blacks = -0.12
                p.highlights = -0.10
                p.tint = 0.14
                p.clarity = 0.24
                p.vignette = 0.32
                p.relightEnabled = true
                p.relightAzimuth = 225
                p.relightElevation = 0.72
                p.relightIntensity = 0.65
                p.relightWarmth = -0.25
                return p
            }()
        )
    ]
}

extension Color {
    /// Parses a 6-digit hexadecimal color string (with or without leading `#`).
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}
