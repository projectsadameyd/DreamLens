import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

/// On-device Apple Vision & Core Image analysis service powering Stage 1 of Pro Enhance
/// and foreground subject masking for Studio Bokeh & Background Replacement.
actor VisionAnalyzerService {
    static let shared = VisionAnalyzerService()

    private let ciContext = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.displayP3) as Any])

    /// Analyzes faces, eye/mouth landmarks, horizon tilt, luminance histogram, and recommended auto-corrections.
    func analyze(image: UIImage) async throws -> SceneAnalysisResult {
        let normalized = image.normalizedOrientation()
        guard let cgImage = normalized.cgImage else {
            return .empty
        }

        let faceRequest = VNDetectFaceLandmarksRequest()
        let horizonRequest = VNDetectHorizonRequest()

        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([faceRequest, horizonRequest])

        var faceBoxes: [CGRect] = []
        var eyeBoxes: [CGRect] = []
        var mouthBoxes: [CGRect] = []

        if let faces = faceRequest.results {
            for face in faces {
                let box = face.boundingBox
                faceBoxes.append(box)

                if let leftEye = face.landmarks?.leftEye {
                    eyeBoxes.append(landmarkBoundingRect(points: leftEye.normalizedPoints, inside: box, padding: 0.012))
                }
                if let rightEye = face.landmarks?.rightEye {
                    eyeBoxes.append(landmarkBoundingRect(points: rightEye.normalizedPoints, inside: box, padding: 0.012))
                }
                if let innerLips = face.landmarks?.innerLips {
                    mouthBoxes.append(landmarkBoundingRect(points: innerLips.normalizedPoints, inside: box, padding: 0.010))
                } else if let outerLips = face.landmarks?.outerLips {
                    mouthBoxes.append(landmarkBoundingRect(points: outerLips.normalizedPoints, inside: box, padding: 0.008))
                }
            }
        }

        // Convert Vision horizon radians into degrees, clamping unreasonable extreme detections
        var horizonDegrees: Double = 0
        if let horizon = horizonRequest.results?.first {
            let deg = Double(horizon.angle) * 180.0 / .pi
            if abs(deg) <= 12.0 {
                horizonDegrees = -deg
            }
        }

        // Compute Core Image luminance histogram and clipping statistics
        let ciImage = CIImage(cgImage: cgImage)
        let stats = computeExposureStats(for: ciImage)

        // Recommend exposure, shadow lift, and highlight recovery from scene luminance
        let targetLuminance = 0.50
        let evDelta = (targetLuminance - stats.averageLuminance) * 1.4
        let recommendedEV = min(max(evDelta, -0.55), 0.75)
        let recommendedShadows = stats.shadowClipping > 0.08 ? min(0.42, stats.shadowClipping * 1.8) : (stats.averageLuminance < 0.44 ? 0.22 : 0.10)
        let recommendedHighlights = stats.highlightClipping > 0.06 ? -min(0.45, stats.highlightClipping * 2.0) : -0.14

        // Suggest portrait aspect ratio when faces dominate the composition
        let ratio = normalized.size.width / max(normalized.size.height, 1)
        let suggestedAspect: AspectRatioPreset
        if !faceBoxes.isEmpty && ratio >= 0.62 && ratio <= 0.90 {
            suggestedAspect = .portrait4x5
        } else if !faceBoxes.isEmpty && ratio > 1.35 {
            suggestedAspect = .portrait2x3
        } else {
            suggestedAspect = .free
        }

        var summaryParts: [String] = []
        if faceBoxes.isEmpty {
            summaryParts.append("Scenic frame")
        } else {
            summaryParts.append("\(faceBoxes.count) face\(faceBoxes.count == 1 ? "" : "s") detected")
        }
        if abs(horizonDegrees) >= 0.4 {
            summaryParts.append(String(format: "%.1f° tilt", horizonDegrees))
        }
        if stats.averageLuminance < 0.36 {
            summaryParts.append("Low key exposure")
        } else if stats.averageLuminance > 0.72 {
            summaryParts.append("Bright highlights")
        } else {
            summaryParts.append("Balanced exposure")
        }

        return SceneAnalysisResult(
            faceCount: faceBoxes.count,
            faceBoundingBoxes: faceBoxes,
            eyeRegions: eyeBoxes,
            mouthRegions: mouthBoxes,
            horizonAngleDegrees: horizonDegrees,
            averageLuminance: stats.averageLuminance,
            highlightClipping: stats.highlightClipping,
            shadowClipping: stats.shadowClipping,
            histogramBins: stats.bins,
            suggestedAspectRatio: suggestedAspect,
            recommendedExposureEV: recommendedEV,
            recommendedShadowLift: recommendedShadows,
            recommendedHighlightRecovery: recommendedHighlights,
            sceneSummary: summaryParts.joined(separator: " · "),
            analyzedAt: Date()
        )
    }

    /// Generates an on-device subject foreground matte using iOS 17's Vision foreground instance mask.
    /// Returns `nil` cleanly on unsupported devices or simulators without crashing.
    func generateForegroundMask(for image: UIImage) async -> CIImage? {
        let normalized = image.normalizedOrientation()
        guard let cgImage = normalized.cgImage else { return nil }

        if #available(iOS 17.0, *) {
            do {
                let request = VNGenerateForegroundInstanceMaskRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
                try handler.perform([request])
                guard let result = request.results?.first, !result.allInstances.isEmpty else {
                    return nil
                }
                let pixelBuffer = try result.generateScaledMaskForImage(
                    forInstances: result.allInstances,
                    from: handler
                )
                return CIImage(cvPixelBuffer: pixelBuffer)
            } catch {
                return nil
            }
        }
        return nil
    }

    // MARK: - Helpers

    private func landmarkBoundingRect(points: [CGPoint], inside faceBox: CGRect, padding: CGFloat) -> CGRect {
        guard !points.isEmpty else { return faceBox }
        var minX: CGFloat = 1
        var maxX: CGFloat = 0
        var minY: CGFloat = 1
        var maxY: CGFloat = 0

        for pt in points {
            minX = min(minX, pt.x)
            maxX = max(maxX, pt.x)
            minY = min(minY, pt.y)
            maxY = max(maxY, pt.y)
        }

        let x = faceBox.origin.x + minX * faceBox.width - padding
        let y = faceBox.origin.y + minY * faceBox.height - padding
        let w = (maxX - minX) * faceBox.width + padding * 2
        let h = (maxY - minY) * faceBox.height + padding * 2
        return CGRect(x: max(x, 0), y: max(y, 0), width: min(w, 1), height: min(h, 1))
    }

    private func computeExposureStats(for image: CIImage) -> (averageLuminance: Double, shadowClipping: Double, highlightClipping: Double, bins: [Double]) {
        // Average color luminance
        let avgFilter = CIFilter.areaAverage()
        avgFilter.inputImage = image
        avgFilter.extent = image.extent
        var averageLum = 0.5

        if let avgOutput = avgFilter.outputImage {
            var pixel = [UInt8](repeating: 0, count: 4)
            ciContext.render(
                avgOutput,
                toBitmap: &pixel,
                rowBytes: 4,
                bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                format: .RGBA8,
                colorSpace: CGColorSpaceCreateDeviceRGB()
            )
            let r = Double(pixel[0]) / 255.0
            let g = Double(pixel[1]) / 255.0
            let b = Double(pixel[2]) / 255.0
            averageLum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        }

        // 32-bin histogram
        let binCount = 32
        let histFilter = CIFilter.areaHistogram()
        histFilter.inputImage = image
        histFilter.extent = image.extent
        histFilter.scale = 1.0
        histFilter.count = binCount

        var bins = Array(repeating: 0.0, count: binCount)
        var shadowClip = 0.0
        var highlightClip = 0.0

        if let histOutput = histFilter.outputImage {
            var raw = [UInt8](repeating: 0, count: binCount * 4)
            ciContext.render(
                histOutput,
                toBitmap: &raw,
                rowBytes: binCount * 4,
                bounds: CGRect(x: 0, y: 0, width: binCount, height: 1),
                format: .RGBA8,
                colorSpace: CGColorSpaceCreateDeviceRGB()
            )

            var totalSum = 0.0
            var maxVal = 0.001
            for i in 0..<binCount {
                let offset = i * 4
                let luma = 0.2126 * Double(raw[offset]) + 0.7152 * Double(raw[offset + 1]) + 0.0722 * Double(raw[offset + 2])
                bins[i] = luma
                totalSum += luma
                maxVal = max(maxVal, luma)
            }

            if totalSum > 0 {
                shadowClip = (bins[0] + bins[1]) / totalSum
                highlightClip = (bins[binCount - 1] + bins[binCount - 2]) / totalSum
            }
            bins = bins.map { $0 / maxVal }
        }

        return (averageLum, shadowClip, highlightClip, bins)
    }
}

extension UIImage {
    /// Redraws images with non-`.up` EXIF orientation so Vision, Core Image, and SwiftUI coordinates match exactly.
    func normalizedOrientation() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
