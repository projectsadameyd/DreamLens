import CoreGraphics
import Foundation
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

enum PhotoExportError: LocalizedError {
    case encodingFailed
    case permissionDenied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Could not encode the image in the selected format."
        case .permissionDenied:
            return "Photo library add permission is denied. Enable it in Settings > DreamLens."
        case .saveFailed(let msg):
            return "Could not save photo: \(msg)"
        }
    }
}

/// Encodes high-resolution studio renders into HEIC, JPEG, or PNG with Display P3 / sRGB color profiles,
/// saves to the iOS Photo Library, and generates temporary URLs for system Share Sheets.
actor PhotoExportService {
    static let shared = PhotoExportService()

    func encode(
        image: UIImage,
        options: ExportOptions
    ) throws -> Data {
        guard let cgImage = image.cgImage else {
            throw PhotoExportError.encodingFailed
        }

        let targetColorSpace: CGColorSpace
        switch options.colorSpace {
        case .displayP3:
            targetColorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        case .sRGB:
            targetColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        }

        let convertedCG = cgImage.copy(colorSpace: targetColorSpace) ?? cgImage

        let mutableData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            mutableData,
            options.format.utType.identifier as CFString,
            1,
            nil
        ) else {
            throw PhotoExportError.encodingFailed
        }

        var properties: [CFString: Any] = [:]
        if options.format.supportsQualitySlider {
            properties[kCGImageDestinationLossyCompressionQuality] = options.quality
        }
        if options.preserveMetadata {
            properties[kCGImagePropertyOrientation] = 1
            properties[kCGImagePropertyDPIWidth] = 300
            properties[kCGImagePropertyDPIHeight] = 300
        }

        CGImageDestinationAddImage(destination, convertedCG, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw PhotoExportError.encodingFailed
        }

        return mutableData as Data
    }

    func writeTemporaryFile(data: Data, format: ExportFormat) throws -> URL {
        let filename = "DreamLens_\(Int(Date().timeIntervalSince1970)).\(format.fileExtension)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    func saveToPhotoLibrary(data: Data) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoExportError.permissionDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoExportError.saveFailed(error?.localizedDescription ?? "Unknown error"))
                }
            }
        }
    }
}
