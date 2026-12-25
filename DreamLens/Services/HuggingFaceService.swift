import Foundation
import UIKit

/// Typed errors surfaced by `HuggingFaceService`.
enum HuggingFaceError: LocalizedError {
    case missingToken
    case invalidEndpoint(String)
    case encodingFailed
    case unauthorized(status: Int)
    case rateLimited
    case coldStartTimeout(model: String)
    case serverError(status: Int, message: String)
    case invalidImageResponse
    case cancelled

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "No Hugging Face API token found. Open Settings to add your fine-grained token."
        case .invalidEndpoint(let model):
            return "Invalid Hugging Face endpoint URL for model '\(model)'."
        case .encodingFailed:
            return "Could not encode image data for upload."
        case .unauthorized(let status):
            return "Authentication failed (HTTP \(status)). Ensure your Hugging Face token has 'Make calls to Inference Providers' permission."
        case .rateLimited:
            return "Hugging Face rate limit reached. Wait a moment and try again."
        case .coldStartTimeout(let model):
            return "Model '\(model)' is still warming up on Hugging Face. Try again in a few seconds."
        case .serverError(let status, let message):
            return "Hugging Face API error (HTTP \(status)): \(message)"
        case .invalidImageResponse:
            return "The model responded, but the output could not be decoded as an image."
        case .cancelled:
            return "Request cancelled."
        }
    }
}

/// Async result returned by image inference calls.
struct HFInferenceResult: Sendable {
    let image: UIImage
    let modelID: String
    let optimizedPrompt: OptimizedPrompt
}

/// Thread-safe actor managing authenticated requests to the Hugging Face Inference Router,
/// automatic image resizing, HTTP 503 cold-start retries with backoff, and flexible response decoding.
actor HuggingFaceService {
    static let shared = HuggingFaceService()

    private let session: URLSession
    private let keychain: KeychainManager

    init(session: URLSession = .shared, keychain: KeychainManager = .shared) {
        self.session = session
        self.keychain = keychain
    }

    // MARK: - Public Inference Endpoints

    /// Validates a user-provided Hugging Face access token via `/api/whoami-v2`.
    func validateToken(_ rawToken: String) async throws -> String {
        let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { throw HuggingFaceError.missingToken }
        guard let url = URL(string: "https://huggingface.co/api/whoami-v2") else {
            throw HuggingFaceError.invalidEndpoint("whoami-v2")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw HuggingFaceError.serverError(status: 0, message: "No HTTP response")
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw HuggingFaceError.unauthorized(status: http.statusCode)
        }
        guard (200...299).contains(http.statusCode) else {
            throw HuggingFaceError.serverError(status: http.statusCode, message: parseErrorMessage(from: data))
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let name = json["name"] as? String {
            return name
        }
        return "Verified User"
    }

    /// Stage 3 — Face & Portrait Restoration (with automatic fallback model attempt if primary fails).
    func restorePortrait(
        image: UIImage,
        analysis: SceneAnalysisResult,
        config: ModelConfig,
        onStatus: @Sendable @escaping (String) -> Void
    ) async throws -> HFInferenceResult {
        let prompt = PromptOptimizer.shared.optimize(for: .faceRestoration(analysis: analysis))
        do {
            let output = try await runImageToImage(
                modelID: config.faceRestorationModel,
                image: image,
                maskImage: nil,
                prompt: prompt,
                config: config,
                onStatus: onStatus
            )
            return HFInferenceResult(image: output, modelID: config.faceRestorationModel, optimizedPrompt: prompt)
        } catch let error as HuggingFaceError {
            if case .cancelled = error { throw error }
            if case .missingToken = error { throw error }
            if case .unauthorized = error { throw error }

            let fallback = config.faceRestorationFallbackModel
            guard !fallback.isEmpty && fallback != config.faceRestorationModel else {
                throw error
            }
            onStatus("Switching to backup restoration model…")
            let output = try await runImageToImage(
                modelID: fallback,
                image: image,
                maskImage: nil,
                prompt: prompt,
                config: config,
                onStatus: onStatus
            )
            return HFInferenceResult(image: output, modelID: fallback, optimizedPrompt: prompt)
        }
    }

    /// Stage 4 — Studio Relighting & Editorial Color Finish.
    func relightPortrait(
        image: UIImage,
        azimuth: Double,
        elevation: Double,
        warmth: Double,
        intensity: Double,
        config: ModelConfig,
        onStatus: @Sendable @escaping (String) -> Void
    ) async throws -> HFInferenceResult {
        let prompt = PromptOptimizer.shared.optimize(
            for: .studioRelighting(
                azimuth: azimuth,
                elevation: elevation,
                warmth: warmth,
                intensity: intensity
            )
        )
        let output = try await runImageToImage(
            modelID: config.studioRelightModel,
            image: image,
            maskImage: nil,
            prompt: prompt,
            config: config,
            onStatus: onStatus
        )
        return HFInferenceResult(image: output, modelID: config.studioRelightModel, optimizedPrompt: prompt)
    }

    /// "Edit with Studio" — Prompt-based generative editing with optional mask and preset tuning.
    func applyStudioEdit(
        image: UIImage,
        maskImage: UIImage?,
        prompt: OptimizedPrompt,
        config: ModelConfig,
        onStatus: @Sendable @escaping (String) -> Void
    ) async throws -> HFInferenceResult {
        let modelID = maskImage != nil ? config.inpaintingModel : config.studioEditModel
        let output = try await runImageToImage(
            modelID: modelID,
            image: image,
            maskImage: maskImage,
            prompt: prompt,
            config: config,
            onStatus: onStatus
        )
        return HFInferenceResult(image: output, modelID: modelID, optimizedPrompt: prompt)
    }

    /// Magic Eraser — Inpainting unwanted objects/people inside a binary mask image (white = erase).
    func inpaintMagicEraser(
        image: UIImage,
        maskImage: UIImage,
        config: ModelConfig,
        onStatus: @Sendable @escaping (String) -> Void
    ) async throws -> HFInferenceResult {
        let prompt = PromptOptimizer.shared.optimize(for: .magicEraserInpaint)
        let output = try await runImageToImage(
            modelID: config.inpaintingModel,
            image: image,
            maskImage: maskImage,
            prompt: prompt,
            config: config,
            onStatus: onStatus
        )
        return HFInferenceResult(image: output, modelID: config.inpaintingModel, optimizedPrompt: prompt)
    }

    // MARK: - Core HTTP Engine with 503 Cold-Start Backoff

    private func runImageToImage(
        modelID: String,
        image: UIImage,
        maskImage: UIImage?,
        prompt: OptimizedPrompt,
        config: ModelConfig,
        onStatus: @Sendable @escaping (String) -> Void
    ) async throws -> UIImage {
        guard let token = keychain.loadHuggingFaceToken(), !token.isEmpty else {
            throw HuggingFaceError.missingToken
        }
        guard let url = config.endpointURL(for: modelID) else {
            throw HuggingFaceError.invalidEndpoint(modelID)
        }

        let preparedImage = resizeForInference(image, maxDimension: config.maxInferenceDimension)
        guard let imageJPEG = preparedImage.jpegData(compressionQuality: 0.90) else {
            throw HuggingFaceError.encodingFailed
        }

        var payload: [String: Any] = [
            "inputs": imageJPEG.base64EncodedString(),
            "parameters": [
                "prompt": prompt.positivePrompt,
                "negative_prompt": prompt.negativePrompt,
                "guidance_scale": prompt.guidanceScale,
                "strength": prompt.strength,
                "num_inference_steps": prompt.inferenceSteps
            ]
        ]

        if let maskImage {
            let alignedMask = resizeExact(maskImage, to: preparedImage.size)
            guard let maskPNG = alignedMask.pngData() else {
                throw HuggingFaceError.encodingFailed
            }
            var params = payload["parameters"] as? [String: Any] ?? [:]
            params["mask_image"] = maskPNG.base64EncodedString()
            payload["parameters"] = params
        }

        let bodyData = try JSONSerialization.data(withJSONObject: payload, options: [])

        var attempt = 0
        let maxAttempts = max(config.maxColdStartRetries, 1)

        while attempt < maxAttempts {
            try Task.checkCancellation()
            attempt += 1

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = config.requestTimeoutSeconds
            request.httpBody = bodyData
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("image/png, application/json", forHTTPHeaderField: "Accept")

            onStatus(attempt == 1 ? "Sending image to \(shortModelName(modelID))…" : "Retrying \(shortModelName(modelID)) (\(attempt)/\(maxAttempts))…")

            let (data, response): (Data, URLResponse)
            do {
                (data, response) = try await session.data(for: request)
            } catch is CancellationError {
                throw HuggingFaceError.cancelled
            } catch let urlError as URLError where urlError.code == .cancelled {
                throw HuggingFaceError.cancelled
            }

            guard let http = response as? HTTPURLResponse else {
                throw HuggingFaceError.serverError(status: 0, message: "Invalid network response.")
            }

            switch http.statusCode {
            case 200...299:
                return try await decodeImageResponse(data: data, contentType: http.value(forHTTPHeaderField: "Content-Type"))

            case 503:
                let estimated = parseEstimatedTime(from: data) ?? Double(attempt * 5)
                let delaySeconds = min(max(estimated, 2.0), 20.0)
                if attempt >= maxAttempts {
                    throw HuggingFaceError.coldStartTimeout(model: shortModelName(modelID))
                }
                onStatus("Model warming up… waiting \(Int(delaySeconds.rounded()))s (\(attempt)/\(maxAttempts))")
                try await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))

            case 401, 403:
                throw HuggingFaceError.unauthorized(status: http.statusCode)

            case 429:
                if attempt >= maxAttempts {
                    throw HuggingFaceError.rateLimited
                }
                let backoff = Double(attempt * 4)
                onStatus("Rate limited · retrying in \(Int(backoff))s…")
                try await Task.sleep(nanoseconds: UInt64(backoff * 1_000_000_000))

            default:
                let msg = parseErrorMessage(from: data)
                throw HuggingFaceError.serverError(status: http.statusCode, message: msg)
            }
        }

        throw HuggingFaceError.coldStartTimeout(model: shortModelName(modelID))
    }

    // MARK: - Response Decoding & Image Sizing

    private func decodeImageResponse(data: Data, contentType: String?) async throws -> UIImage {
        // Primary path: raw PNG / JPEG / WebP binary payload
        if let direct = UIImage(data: data) {
            return direct.normalizedOrientation()
        }

        // Fallback path: JSON wrapper containing base64 string or temporary URL
        if let json = try? JSONSerialization.jsonObject(with: data) {
            if let dict = json as? [String: Any] {
                if let b64 = (dict["image"] as? String) ?? (dict["b64_json"] as? String) {
                    let stripped = b64.components(separatedBy: ",").last ?? b64
                    if let decoded = Data(base64Encoded: stripped), let img = UIImage(data: decoded) {
                        return img.normalizedOrientation()
                    }
                }
                if let urlString = dict["url"] as? String, let remoteURL = URL(string: urlString) {
                    let (remoteData, _) = try await session.data(from: remoteURL)
                    if let img = UIImage(data: remoteData) {
                        return img.normalizedOrientation()
                    }
                }
                if let errMsg = dict["error"] as? String {
                    throw HuggingFaceError.serverError(status: 200, message: errMsg)
                }
            } else if let array = json as? [[String: Any]], let first = array.first,
                      let b64 = (first["image"] as? String) ?? (first["b64_json"] as? String) {
                let stripped = b64.components(separatedBy: ",").last ?? b64
                if let decoded = Data(base64Encoded: stripped), let img = UIImage(data: decoded) {
                    return img.normalizedOrientation()
                }
            }
        }

        if let contentType, contentType.contains("json") {
            let msg = parseErrorMessage(from: data)
            throw HuggingFaceError.serverError(status: 200, message: msg)
        }
        throw HuggingFaceError.invalidImageResponse
    }

    private func resizeForInference(_ image: UIImage, maxDimension: Int) -> UIImage {
        let normalized = image.normalizedOrientation()
        let maxSide = CGFloat(max(maxDimension, 256))
        let original = normalized.size
        let longest = max(original.width, original.height)
        guard longest > 0 else { return normalized }

        let scale = longest > maxSide ? (maxSide / longest) : 1.0
        // Round dimensions to multiples of 8 for latent diffusion / FLUX compatibility
        let targetW = max(CGFloat((Int(original.width * scale) / 8) * 8), 64)
        let targetH = max(CGFloat((Int(original.height * scale) / 8) * 8), 64)

        return resizeExact(normalized, to: CGSize(width: targetW, height: targetH))
    }

    private func resizeExact(_ image: UIImage, to size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func parseEstimatedTime(from data: Data) -> Double? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["estimated_time"] as? Double
    }

    private func parseErrorMessage(from data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let errorText = (json["error"] as? String) ?? (json["message"] as? String) {
            return errorText
        }
        if let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return String(text.prefix(180))
        }
        return "Unexpected response from server."
    }

    private func shortModelName(_ modelID: String) -> String {
        modelID.split(separator: "/").last.map(String.init) ?? modelID
    }
}
