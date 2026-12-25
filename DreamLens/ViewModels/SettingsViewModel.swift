import Foundation
import Observation

/// Manages Hugging Face API token lifecycle (Keychain-backed), live validation,
/// and runtime-editable `ModelConfig` endpoints.
@Observable
@MainActor
final class SettingsViewModel {
    private static let onboardedKey = "com.dreamlens.hasPromptedHFToken.v1"

    var tokenDraft: String = ""
    var hasStoredToken: Bool = false
    var verifiedUsername: String? = nil
    var isValidating: Bool = false
    var validationMessage: String? = nil
    var validationSucceeded: Bool = false
    var errorMessage: String? = nil

    var modelConfig: ModelConfig
    var shouldPromptOnFirstLaunch: Bool = false

    private let keychain: KeychainManager

    init(keychain: KeychainManager = .shared) {
        self.keychain = keychain
        self.modelConfig = ModelConfig.load()
        refreshTokenState()

        let hasPrompted = UserDefaults.standard.bool(forKey: Self.onboardedKey)
        if !hasStoredToken && !hasPrompted {
            shouldPromptOnFirstLaunch = true
        }
    }

    func markFirstLaunchPromptHandled() {
        UserDefaults.standard.set(true, forKey: Self.onboardedKey)
        shouldPromptOnFirstLaunch = false
    }

    func refreshTokenState() {
        if let saved = keychain.loadHuggingFaceToken(), !saved.isEmpty {
            hasStoredToken = true
            if tokenDraft.isEmpty {
                tokenDraft = saved
            }
        } else {
            hasStoredToken = false
        }
    }

    func saveToken() {
        errorMessage = nil
        validationMessage = nil
        do {
            try keychain.saveHuggingFaceToken(tokenDraft)
            refreshTokenState()
            if hasStoredToken {
                validationMessage = "Saved securely to iOS Keychain."
                validationSucceeded = true
                HapticsManager.success()
            } else {
                verifiedUsername = nil
                validationMessage = "Token removed from Keychain."
                validationSucceeded = false
            }
            markFirstLaunchPromptHandled()
        } catch {
            errorMessage = error.localizedDescription
            HapticsManager.error()
        }
    }

    func clearToken() {
        tokenDraft = ""
        verifiedUsername = nil
        validationMessage = nil
        validationSucceeded = false
        errorMessage = nil
        do {
            try keychain.deleteHuggingFaceToken()
            hasStoredToken = false
            HapticsManager.selection()
        } catch {
            errorMessage = error.localizedDescription
            HapticsManager.error()
        }
    }

    func verifyToken() async {
        let candidate = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else {
            errorMessage = "Enter a Hugging Face token starting with 'hf_' first."
            validationSucceeded = false
            HapticsManager.warning()
            return
        }

        isValidating = true
        errorMessage = nil
        validationMessage = nil
        defer { isValidating = false }

        do {
            let username = try await HuggingFaceService.shared.validateToken(candidate)
            try keychain.saveHuggingFaceToken(candidate)
            refreshTokenState()
            verifiedUsername = username
            validationSucceeded = true
            validationMessage = "Connected as \(username)"
            markFirstLaunchPromptHandled()
            HapticsManager.success()
        } catch {
            validationSucceeded = false
            errorMessage = error.localizedDescription
            HapticsManager.error()
        }
    }

    func saveModelConfig() {
        modelConfig.save()
        validationMessage = "Model endpoints updated."
        validationSucceeded = true
        HapticsManager.success()
    }

    func resetModelConfig() {
        modelConfig = ModelConfig.reset()
        validationMessage = "Restored default Hugging Face endpoints."
        validationSucceeded = true
        HapticsManager.selection()
    }
}
