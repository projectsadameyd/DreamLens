import Foundation

/// Centralized configuration for Hugging Face Inference Router endpoints and network limits.
/// All model identifiers can be edited at runtime from Settings and persisted in UserDefaults.
struct ModelConfig: Codable, Equatable, Sendable {
    static let storageKey = "com.dreamlens.modelConfig.v1"

    /// Primary Hugging Face Inference Router base URL.
    /// Individual requests append `/<model-id>` unless a custom full endpoint override is provided.
    var baseRouterURL: String

    /// Optional full custom endpoint URL override (e.g., dedicated Hugging Face Inference Endpoint).
    /// When empty, `baseRouterURL` + model ID is used.
    var customEndpointOverride: String

    /// Stage 3 — Face & Portrait Restoration (image-to-image instruction editing).
    var faceRestorationModel: String

    /// Fallback refiner model used if the primary restoration model is unavailable.
    var faceRestorationFallbackModel: String

    /// Studio AI — Natural-language prompt-based generative editing.
    var studioEditModel: String

    /// Magic Eraser & localized masked inpainting model.
    var inpaintingModel: String

    /// Cloud fallback foreground segmentation model (Apple Vision runs on-device first).
    var segmentationModel: String

    /// Stage 4 — Directional studio relighting & color finish model.
    var studioRelightModel: String

    /// Maximum pixel dimension (longest side) sent to cloud inference to keep payloads responsive.
    var maxInferenceDimension: Int

    /// Request timeout in seconds per inference attempt.
    var requestTimeoutSeconds: TimeInterval

    /// Maximum retries for HTTP 503 model cold starts.
    var maxColdStartRetries: Int

    static let `default` = ModelConfig(
        baseRouterURL: "https://router.huggingface.co/hf-inference/models",
        customEndpointOverride: "",
        faceRestorationModel: "black-forest-labs/FLUX.1-Kontext-dev",
        faceRestorationFallbackModel: "stabilityai/stable-diffusion-xl-refiner-1.0",
        studioEditModel: "black-forest-labs/FLUX.1-Kontext-dev",
        inpaintingModel: "diffusers/stable-diffusion-xl-1.0-inpainting-0.1",
        segmentationModel: "briaai/RMBG-1.4",
        studioRelightModel: "black-forest-labs/FLUX.1-Kontext-dev",
        maxInferenceDimension: 1024,
        requestTimeoutSeconds: 90,
        maxColdStartRetries: 4
    )

    /// Returns the resolved endpoint URL for a given Hugging Face model repository ID.
    func endpointURL(for modelID: String) -> URL? {
        let overrideTrimmed = customEndpointOverride.trimmingCharacters(in: .whitespacesAndNewlines)
        if !overrideTrimmed.isEmpty, let overrideURL = URL(string: overrideTrimmed) {
            return overrideURL
        }

        let cleanBase = baseRouterURL
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cleanModel = modelID
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard !cleanBase.isEmpty, !cleanModel.isEmpty else { return nil }
        return URL(string: "\(cleanBase)/\(cleanModel)")
    }

    static func load(from defaults: UserDefaults = .standard) -> ModelConfig {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(ModelConfig.self, from: data) else {
            return .default
        }
        return decoded
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    static func reset(in defaults: UserDefaults = .standard) -> ModelConfig {
        defaults.removeObject(forKey: storageKey)
        return .default
    }
}
