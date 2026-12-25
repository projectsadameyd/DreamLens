import CoreImage
import CoreImage.CIFilterBuiltins
import Metal
import UIKit

/// Metal-backed non-destructive Core Image rendering engine for DreamLens.
/// Composites visible AI/edit layers, then executes the ordered studio filter graph in Display P3.
final class ImagePipelineManager: @unchecked Sendable {
    static let shared = ImagePipelineManager()

    let ciContext: CIContext
    private let workingColorSpace: CGColorSpace

    private init() {
        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        self.workingColorSpace = colorSpace

        var options: [CIContextOption: Any] = [
            .workingColorSpace: colorSpace,
            .outputColorSpace: colorSpace,
            .cacheIntermediates: true,
            .useSoftwareRenderer: false
        ]

        if let metalDevice = MTLCreateSystemDefaultDevice() {
            self.ciContext = CIContext(mtlDevice: metalDevice, options: options)
        } else {
            options[.useSoftwareRenderer] = true
            self.ciContext = CIContext(options: options)
        }
    }

    /// Downscales a source image once for responsive 60fps-style interactive preview editing.
    func makePreviewBaseImage(from source: UIImage, maxDimension: CGFloat = 1440) -> UIImage {
        let normalized = source.normalizedOrientation()
        let longest = max(normalized.size.width, normalized.size.height)
        guard longest > maxDimension else { return normalized }
        let scale = maxDimension / longest
        let targetSize = CGSize(
            width: (normalized.size.width * scale).rounded(),
            height: (normalized.size.height * scale).rounded()
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            normalized.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    /// Renders the complete non-destructive stack into a `UIImage`.
    func render(
        baseImage: UIImage,
        layers: [EditLayer],
        parameters: EditParameters,
        analysis: SceneAnalysisResult?,
        foregroundMask: CIImage?,
        maxOutputDimension: CGFloat? = nil
    ) -> UIImage {
        let normalized = baseImage.normalizedOrientation()
        guard let cgBase = normalized.cgImage else { return normalized }

        var image = CIImage(cgImage: cgBase)
        let baseExtent = image.extent

        // 1. Composite visible non-destructive AI / bitmap layers with individual opacity
        for layer in layers where layer.isVisible && layer.kind != .original {
            guard let data = layer.overlayPNGData,
                  let layerUIImage = UIImage(data: data),
                  let layerCG = layerUIImage.cgImage else {
                continue
            }

            var overlayCI = CIImage(cgImage: layerCG)
            let sx = baseExtent.width / max(overlayCI.extent.width, 1)
            let sy = baseExtent.height / max(overlayCI.extent.height, 1)
            if abs(sx - 1) > 0.001 || abs(sy - 1) > 0.001 {
                overlayCI = overlayCI.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            }
            overlayCI = overlayCI.cropped(to: baseExtent)

            if layer.opacity < 0.999 {
                let alphaMatrix = CIFilter.colorMatrix()
                alphaMatrix.inputImage = overlayCI
                alphaMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: CGFloat(layer.opacity))
                if let faded = alphaMatrix.outputImage {
                    overlayCI = faded
                }
            }

            let over = CIFilter.sourceOverCompositing()
            over.inputImage = overlayCI
            over.backgroundImage = image
            if let composited = over.outputImage {
                image = composited.cropped(to: baseExtent)
            }
        }

        // 2. Perspective Skew (`CIPerspectiveCorrection`)
        if abs(parameters.verticalSkew) > 0.005 || abs(parameters.horizontalSkew) > 0.005 {
            image = applyPerspectiveSkew(image, vertical: parameters.verticalSkew, horizontal: parameters.horizontalSkew)
        }

        // 3. Straighten rotation + auto-fit zoom crop
        if abs(parameters.straightenAngle) > 0.05 {
            image = applyStraighten(image, angleDegrees: parameters.straightenAngle)
        }

        // 4. Aspect Ratio Crop
        if let targetRatio = parameters.aspectRatio.ratio {
            image = applyAspectCrop(image, targetRatio: targetRatio)
        }

        let workingExtent = image.extent

        // 5. Exposure, Highlights/Shadows, Whites/Blacks, Contrast, Vibrance, White Balance, Tone Curve
        image = applyLightAndColor(image, parameters: parameters)

        // 6. Portrait Enhance (Face Detail, Skin Tone Balance, Eye & Teeth Brightening)
        image = applyPortraitEnhancements(image, parameters: parameters, analysis: analysis, extent: workingExtent)

        // 7. Directional Studio Relighting & Foreground-Masked Studio Bokeh
        if parameters.relightEnabled && parameters.relightIntensity > 0.01 {
            image = applyStudioRelight(image, parameters: parameters, extent: workingExtent)
        }

        if parameters.studioBokehAmount > 0.01 {
            image = applyStudioBokeh(image, amount: parameters.studioBokehAmount, foregroundMask: foregroundMask, extent: workingExtent)
        }

        // 8. Clarity, Sharpening, Vignette, Natural Film Grain
        image = applyEffectsAndFinish(image, parameters: parameters, extent: workingExtent)

        // Optional output resize (e.g. export presets)
        if let maxOutputDimension {
            let longest = max(workingExtent.width, workingExtent.height)
            if longest > maxOutputDimension {
                let scale = maxOutputDimension / longest
                image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            }
        }

        let finalExtent = image.extent.integral
        guard let cgOutput = ciContext.createCGImage(image, from: finalExtent, format: .RGBA8, colorSpace: workingColorSpace) else {
            return normalized
        }
        return UIImage(cgImage: cgOutput, scale: 1.0, orientation: .up)
    }

    // MARK: - Stage Implementations

    private func applyPerspectiveSkew(_ image: CIImage, vertical: Double, horizontal: Double) -> CIImage {
        let e = image.extent
        let maxShiftX = e.width * 0.14
        let maxShiftY = e.height * 0.14

        let vShift = CGFloat(vertical) * maxShiftX
        let hShift = CGFloat(horizontal) * maxShiftY

        let filter = CIFilter.perspectiveCorrection()
        filter.inputImage = image
        filter.topLeft = CGPoint(x: e.minX + max(vShift, 0), y: e.maxY - max(hShift, 0))
        filter.topRight = CGPoint(x: e.maxX - max(vShift, 0), y: e.maxY - max(-hShift, 0))
        filter.bottomLeft = CGPoint(x: e.minX + max(-vShift, 0), y: e.minY + max(hShift, 0))
        filter.bottomRight = CGPoint(x: e.maxX - max(-vShift, 0), y: e.minY + max(-hShift, 0))

        guard let out = filter.outputImage else { return image }
        // Re-center and crop softly back to filled rectangle
        let sx = e.width / max(out.extent.width, 1)
        let sy = e.height / max(out.extent.height, 1)
        let uniform = max(sx, sy)
        let transform = CGAffineTransform(translationX: -out.extent.midX, y: -out.extent.midY)
            .scaledBy(x: uniform, y: uniform)
            .translatedBy(x: e.midX, y: e.midY)
        return out.transformed(by: transform).cropped(to: e)
    }

    private func applyStraighten(_ image: CIImage, angleDegrees: Double) -> CIImage {
        let e = image.extent
        let radians = CGFloat(-angleDegrees * .pi / 180.0)
        // Slight scale factor ensures no black corner triangles after rotation
        let scale = abs(cos(radians)) + abs(sin(radians)) * max(e.width / max(e.height, 1), e.height / max(e.width, 1))
        let transform = CGAffineTransform(translationX: -e.midX, y: -e.midY)
            .rotated(by: radians)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: e.midX, y: e.midY)
        return image.transformed(by: transform).cropped(to: e)
    }

    private func applyAspectCrop(_ image: CIImage, targetRatio: CGFloat) -> CIImage {
        let e = image.extent
        let currentRatio = e.width / max(e.height, 1)
        let cropRect: CGRect
        if currentRatio > targetRatio {
            let newW = e.height * targetRatio
            cropRect = CGRect(x: e.midX - newW / 2, y: e.minY, width: newW, height: e.height)
        } else {
            let newH = e.width / targetRatio
            cropRect = CGRect(x: e.minX, y: e.midY - newH / 2, width: e.width, height: newH)
        }
        return image.cropped(to: cropRect.integral)
    }

    private func applyLightAndColor(_ input: CIImage, parameters p: EditParameters) -> CIImage {
        var image = input

        if abs(p.exposure) > 0.005 {
            let f = CIFilter.exposureAdjust()
            f.inputImage = image
            f.ev = Float(p.exposure)
            if let out = f.outputImage { image = out }
        }

        if abs(p.highlights) > 0.005 || abs(p.shadows) > 0.005 {
            let f = CIFilter.highlightShadowAdjust()
            f.inputImage = image
            // Core Image highlightAmount: 1.0 neutral, 0.0 pulls bright highlights down
            f.highlightAmount = Float(min(max(1.0 + p.highlights * 0.65, 0.2), 1.0))
            // Core Image shadowAmount: 0.0 neutral, positive lifts shadows
            f.shadowAmount = Float(p.shadows * 0.85)
            if let out = f.outputImage { image = out }
        }

        if abs(p.contrast) > 0.005 || abs(p.whites) > 0.005 || abs(p.blacks) > 0.005 {
            let f = CIFilter.colorControls()
            f.inputImage = image
            f.contrast = Float(1.0 + p.contrast * 0.45)
            f.brightness = Float((p.whites * 0.14) + (p.blacks * 0.14))
            f.saturation = 1.0
            if let out = f.outputImage { image = out }
        }

        if abs(p.temperature) > 0.005 || abs(p.tint) > 0.005 {
            let f = CIFilter.temperatureAndTint()
            f.inputImage = image
            f.neutral = CIVector(x: 6500, y: 0)
            // Inverse target kelvin warms the image when temperature > 0
            f.targetNeutral = CIVector(x: CGFloat(6500 - p.temperature * 2200), y: CGFloat(p.tint * 65))
            if let out = f.outputImage { image = out }
        }

        if abs(p.vibrance) > 0.005 {
            let f = CIFilter.vibrance()
            f.inputImage = image
            f.amount = Float(p.vibrance * 1.1)
            if let out = f.outputImage { image = out }
        }

        if !p.toneCurve.isLinear || abs(p.whites) > 0.005 || abs(p.blacks) > 0.005 {
            let curve = CIFilter.toneCurve()
            curve.inputImage = image
            let blackOffset = min(max(p.toneCurve.blackY - p.blacks * 0.08, 0), 0.35)
            let whiteOffset = min(max(p.toneCurve.whiteY + p.whites * 0.08, 0.65), 1.0)
            curve.point0 = CGPoint(x: 0.0, y: blackOffset)
            curve.point1 = CGPoint(x: 0.25, y: p.toneCurve.shadowY)
            curve.point2 = CGPoint(x: 0.50, y: p.toneCurve.midtoneY)
            curve.point3 = CGPoint(x: 0.75, y: p.toneCurve.highlightY)
            curve.point4 = CGPoint(x: 1.0, y: whiteOffset)
            if let out = curve.outputImage { image = out }
        }

        return image
    }

    private func applyPortraitEnhancements(
        _ input: CIImage,
        parameters p: EditParameters,
        analysis: SceneAnalysisResult?,
        extent: CGRect
    ) -> CIImage {
        var image = input

        // Gentle overall micro-detail enhancement weighted to face regions when detected
        if p.faceDetail > 0.01 {
            let sharp = CIFilter.unsharpMask()
            sharp.inputImage = image
            sharp.radius = 2.0
            sharp.intensity = Float(p.faceDetail * 0.55)
            if let sharpened = sharp.outputImage {
                if let boxes = analysis?.faceBoundingBoxes, !boxes.isEmpty,
                   let mask = buildSoftRegionMask(boxes: boxes, extent: extent, blurRadius: extent.width * 0.03) {
                    let blend = CIFilter.blendWithMask()
                    blend.inputImage = sharpened
                    blend.backgroundImage = image
                    blend.maskImage = mask
                    if let out = blend.outputImage { image = out }
                } else {
                    image = sharpened
                }
            }
        }

        // Skin tone balance (cool porcelain <-> warm golden)
        if abs(p.skinToneBalance) > 0.01 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = image
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: CGFloat(6500 - p.skinToneBalance * 950), y: CGFloat(p.skinToneBalance * -12))
            if let toned = temp.outputImage {
                if let boxes = analysis?.faceBoundingBoxes, !boxes.isEmpty,
                   let mask = buildSoftRegionMask(boxes: boxes, extent: extent, blurRadius: extent.width * 0.05) {
                    let blend = CIFilter.blendWithMask()
                    blend.inputImage = toned
                    blend.backgroundImage = image
                    blend.maskImage = mask
                    if let out = blend.outputImage { image = out }
                } else {
                    image = toned
                }
            }
        }

        // Eye brightening using detected Vision eye regions
        if p.eyeBrighten > 0.01, let eyes = analysis?.eyeRegions, !eyes.isEmpty,
           let eyeMask = buildSoftRegionMask(boxes: eyes, extent: extent, blurRadius: extent.width * 0.008) {
            let exp = CIFilter.exposureAdjust()
            exp.inputImage = image
            exp.ev = Float(p.eyeBrighten * 0.55)
            let sharp = CIFilter.unsharpMask()
            sharp.inputImage = exp.outputImage ?? image
            sharp.radius = 1.4
            sharp.intensity = Float(p.eyeBrighten * 0.45)

            if let brightened = sharp.outputImage {
                let blend = CIFilter.blendWithMask()
                blend.inputImage = brightened
                blend.backgroundImage = image
                blend.maskImage = eyeMask
                if let out = blend.outputImage { image = out }
            }
        }

        // Teeth natural brightening (slight lift + gentle desaturation to remove yellow cast)
        if p.teethBrighten > 0.01, let mouths = analysis?.mouthRegions, !mouths.isEmpty,
           let mouthMask = buildSoftRegionMask(boxes: mouths, extent: extent, blurRadius: extent.width * 0.009) {
            let controls = CIFilter.colorControls()
            controls.inputImage = image
            controls.brightness = Float(p.teethBrighten * 0.14)
            controls.saturation = Float(1.0 - p.teethBrighten * 0.25)
            if let brightened = controls.outputImage {
                let blend = CIFilter.blendWithMask()
                blend.inputImage = brightened
                blend.backgroundImage = image
                blend.maskImage = mouthMask
                if let out = blend.outputImage { image = out }
            }
        }

        return image
    }

    private func applyStudioRelight(_ input: CIImage, parameters p: EditParameters, extent: CGRect) -> CIImage {
        let radians = (p.relightAzimuth - 90.0) * .pi / 180.0
        let lightX = extent.midX + cos(radians) * extent.width * 0.45 * p.relightElevation
        let lightY = extent.midY - sin(radians) * extent.height * 0.45 * p.relightElevation

        let warm = p.relightWarmth
        let tintColor: CIColor
        if warm >= 0 {
            tintColor = CIColor(red: 1.0, green: 0.94 - warm * 0.16, blue: 0.85 - warm * 0.36, alpha: 0.35 * p.relightIntensity)
        } else {
            let c = abs(warm)
            tintColor = CIColor(red: 0.84 - c * 0.25, green: 0.92 - c * 0.06, blue: 1.0, alpha: 0.32 * p.relightIntensity)
        }

        let grad = CIFilter.radialGradient()
        grad.center = CGPoint(x: lightX, y: lightY)
        grad.radius0 = Float(min(extent.width, extent.height) * 0.08)
        grad.radius1 = Float(max(extent.width, extent.height) * 0.95)
        grad.color0 = tintColor
        grad.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 0)

        guard let lightMap = grad.outputImage?.cropped(to: extent) else { return input }

        let screen = CIFilter(name: "CIScreenBlendMode")
        screen?.setValue(lightMap, forKey: kCIInputImageKey)
        screen?.setValue(input, forKey: kCIInputBackgroundImageKey)
        return screen?.outputImage?.cropped(to: extent) ?? input
    }

    private func applyStudioBokeh(_ input: CIImage, amount: Double, foregroundMask: CIImage?, extent: CGRect) -> CIImage {
        let radius = Float(amount * max(extent.width, extent.height) * 0.018)
        let maskToUse: CIImage

        if let foregroundMask {
            // Invert foreground mask so background (0 -> 1) blurs while subject stays sharp
            let sx = extent.width / max(foregroundMask.extent.width, 1)
            let sy = extent.height / max(foregroundMask.extent.height, 1)
            let scaled = foregroundMask.transformed(by: CGAffineTransform(scaleX: sx, y: sy)).cropped(to: extent)
            let invert = CIFilter.colorInvert()
            invert.inputImage = scaled
            maskToUse = invert.outputImage ?? scaled
        } else {
            // Radial portrait bokeh fallback when Vision mask isn't available
            let radial = CIFilter.radialGradient()
            radial.center = CGPoint(x: extent.midX, y: extent.midY * 1.06)
            radial.radius0 = Float(min(extent.width, extent.height) * 0.28)
            radial.radius1 = Float(max(extent.width, extent.height) * 0.62)
            radial.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)
            radial.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
            guard let fallbackMask = radial.outputImage?.cropped(to: extent) else { return input }
            maskToUse = fallbackMask
        }

        let blur = CIFilter.maskedVariableBlur()
        blur.inputImage = input.clampedToExtent()
        blur.mask = maskToUse
        blur.radius = radius
        return blur.outputImage?.cropped(to: extent) ?? input
    }

    private func applyEffectsAndFinish(_ input: CIImage, parameters p: EditParameters, extent: CGRect) -> CIImage {
        var image = input

        // Clarity (mid-frequency local contrast)
        if abs(p.clarity) > 0.01 {
            let f = CIFilter.unsharpMask()
            f.inputImage = image
            f.radius = Float(max(extent.width, extent.height) * 0.015)
            f.intensity = Float(p.clarity * 0.55)
            if let out = f.outputImage { image = out }
        }

        // Fine sharpening
        if p.sharpening > 0.01 {
            let f = CIFilter.unsharpMask()
            f.inputImage = image
            f.radius = 1.6
            f.intensity = Float(p.sharpening * 0.9)
            if let out = f.outputImage { image = out }
        }

        // Optical Vignette
        if p.vignette > 0.01 {
            let f = CIFilter.vignette()
            f.inputImage = image
            f.intensity = Float(p.vignette * 1.45)
            f.radius = 1.65
            if let out = f.outputImage { image = out }
        }

        // Organic Film Grain
        if p.filmGrain > 0.01 {
            let noise = CIFilter.randomGenerator()
            if let rawNoise = noise.outputImage?.cropped(to: extent) {
                let mono = CIFilter.colorControls()
                mono.inputImage = rawNoise
                mono.saturation = 0
                mono.contrast = 1.35

                let matrix = CIFilter.colorMatrix()
                matrix.inputImage = mono.outputImage ?? rawNoise
                let strength = CGFloat(p.filmGrain * 0.14)
                matrix.aVector = CIVector(x: 0, y: 0, z: 0, w: strength)

                let overlay = CIFilter(name: "CISoftLightBlendMode")
                overlay?.setValue(matrix.outputImage?.cropped(to: extent), forKey: kCIInputImageKey)
                overlay?.setValue(image, forKey: kCIInputBackgroundImageKey)
                if let out = overlay?.outputImage?.cropped(to: extent) {
                    image = out
                }
            }
        }

        return image.cropped(to: extent)
    }

    private func buildSoftRegionMask(boxes: [CGRect], extent: CGRect, blurRadius: CGFloat) -> CIImage? {
        guard !boxes.isEmpty else { return nil }
        var mask = CIImage(color: .black).cropped(to: extent)

        for box in boxes {
            let rect = CGRect(
                x: extent.minX + box.origin.x * extent.width,
                y: extent.minY + box.origin.y * extent.height,
                width: box.width * extent.width,
                height: box.height * extent.height
            )
            let grad = CIFilter.radialGradient()
            grad.center = CGPoint(x: rect.midX, y: rect.midY)
            grad.radius0 = Float(min(rect.width, rect.height) * 0.35)
            grad.radius1 = Float(max(rect.width, rect.height) * 0.65 + blurRadius)
            grad.color0 = CIColor.white
            grad.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 0)
            if let spot = grad.outputImage?.cropped(to: extent) {
                let maxBlend = CIFilter(name: "CIMaximumCompositing")
                maxBlend?.setValue(spot, forKey: kCIInputImageKey)
                maxBlend?.setValue(mask, forKey: kCIInputBackgroundImageKey)
                if let merged = maxBlend?.outputImage?.cropped(to: extent) {
                    mask = merged
                }
            }
        }
        return mask
    }
}

/// Generates a rich studio-lit sample photograph so users can immediately test DreamLens
/// without importing from the photo library (ideal for Simulator or first-run evaluation).
enum SamplePortraitGenerator {
    static func generateStudioSampleImage(size: CGSize = CGSize(width: 1200, height: 1500)) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let bounds = CGRect(origin: .zero, size: size)

            // Deep twilight studio gradient backdrop
            let bgColors = [
                UIColor(red: 0.09, green: 0.11, blue: 0.19, alpha: 1).cgColor,
                UIColor(red: 0.16, green: 0.12, blue: 0.24, alpha: 1).cgColor,
                UIColor(red: 0.05, green: 0.06, blue: 0.10, alpha: 1).cgColor
            ] as CFArray
            if let bgGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0, 0.45, 1]) {
                cg.drawLinearGradient(bgGradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }

            // Warm key light wash from upper left
            let glowColors = [
                UIColor(red: 0.98, green: 0.72, blue: 0.42, alpha: 0.42).cgColor,
                UIColor(red: 0.48, green: 0.84, blue: 0.94, alpha: 0.12).cgColor,
                UIColor.clear.cgColor
            ] as CFArray
            if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0, 0.45, 1]) {
                cg.drawRadialGradient(
                    glow,
                    startCenter: CGPoint(x: size.width * 0.22, y: size.height * 0.24),
                    startRadius: 10,
                    endCenter: CGPoint(x: size.width * 0.35, y: size.height * 0.36),
                    endRadius: size.width * 0.85,
                    options: []
                )
            }

            // Soft bokeh studio circles in the distance
            let bokehSpots: [(CGFloat, CGFloat, CGFloat, UIColor)] = [
                (0.18, 0.62, 130, UIColor(red: 0.48, green: 0.84, blue: 0.94, alpha: 0.16)),
                (0.84, 0.30, 170, UIColor(red: 0.96, green: 0.68, blue: 0.36, alpha: 0.18)),
                (0.76, 0.66, 110, UIColor(red: 0.62, green: 0.52, blue: 0.96, alpha: 0.20)),
                (0.32, 0.18, 95, UIColor(red: 1.0, green: 0.84, blue: 0.62, alpha: 0.15)),
                (0.60, 0.16, 140, UIColor(red: 0.42, green: 0.78, blue: 0.92, alpha: 0.12))
            ]
            for (rx, ry, r, color) in bokehSpots {
                cg.setFillColor(color.cgColor)
                cg.fillEllipse(in: CGRect(x: size.width * rx - r, y: size.height * ry - r, width: r * 2, height: r * 2))
            }

            // Subtle architectural horizon line (slightly tilted so Stage 2 auto-straighten has character)
            cg.saveGState()
            cg.translateBy(x: size.width / 2, y: size.height * 0.74)
            cg.rotate(by: -0.025)
            cg.setFillColor(UIColor(white: 1.0, alpha: 0.06).cgColor)
            cg.fill(CGRect(x: -size.width, y: 0, width: size.width * 2, height: size.height * 0.4))
            cg.restoreGState()

            // Minimalist editorial silhouette & rim highlight (geometric sculpture portrait stand-in)
            let shoulders = UIBezierPath()
            shoulders.move(to: CGPoint(x: size.width * 0.12, y: size.height))
            shoulders.addQuadCurve(
                to: CGPoint(x: size.width * 0.43, y: size.height * 0.58),
                controlPoint: CGPoint(x: size.width * 0.18, y: size.height * 0.62)
            )
            shoulders.addLine(to: CGPoint(x: size.width * 0.57, y: size.height * 0.58))
            shoulders.addQuadCurve(
                to: CGPoint(x: size.width * 0.88, y: size.height),
                controlPoint: CGPoint(x: size.width * 0.82, y: size.height * 0.62)
            )
            shoulders.close()

            cg.setFillColor(UIColor(red: 0.12, green: 0.13, blue: 0.18, alpha: 0.96).cgColor)
            cg.addPath(shoulders.cgPath)
            cg.fillPath()

            // Rim contour glow on shoulders
            cg.setStrokeColor(UIColor(red: 0.98, green: 0.78, blue: 0.52, alpha: 0.55).cgColor)
            cg.setLineWidth(5)
            cg.addPath(shoulders.cgPath)
            cg.strokePath()

            // Stylized backlit head/sphere with warm studio key lighting
            let headRect = CGRect(x: size.width * 0.35, y: size.height * 0.25, width: size.width * 0.30, height: size.width * 0.37)
            cg.saveGState()
            cg.addEllipse(in: headRect)
            cg.clip()
            let skinColors = [
                UIColor(red: 0.96, green: 0.80, blue: 0.64, alpha: 1).cgColor,
                UIColor(red: 0.46, green: 0.34, blue: 0.38, alpha: 1).cgColor,
                UIColor(red: 0.15, green: 0.14, blue: 0.22, alpha: 1).cgColor
            ] as CFArray
            if let headGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: skinColors, locations: [0, 0.55, 1]) {
                cg.drawRadialGradient(
                    headGrad,
                    startCenter: CGPoint(x: headRect.minX + headRect.width * 0.24, y: headRect.minY + headRect.height * 0.34),
                    startRadius: 12,
                    endCenter: CGPoint(x: headRect.midX + 40, y: headRect.midY + 40),
                    endRadius: headRect.width * 0.9,
                    options: []
                )
            }
            cg.restoreGState()

            // Subtle lens vignette frame
            let vigColors = [
                UIColor.clear.cgColor,
                UIColor(red: 0.02, green: 0.02, blue: 0.04, alpha: 0.52).cgColor
            ] as CFArray
            if let vig = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: vigColors, locations: [0.5, 1]) {
                cg.drawRadialGradient(
                    vig,
                    startCenter: CGPoint(x: bounds.midX, y: bounds.midY),
                    startRadius: bounds.width * 0.25,
                    endCenter: CGPoint(x: bounds.midX, y: bounds.midY),
                    endRadius: bounds.height * 0.68,
                    options: []
                )
            }
        }
    }
}
