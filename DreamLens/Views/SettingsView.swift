import SwiftUI

/// Settings & Hugging Face API Token screen.
/// Securely stores the user's token in iOS Keychain and allows customizing every model endpoint in `ModelConfig`.
struct SettingsView: View {
    @Bindable var settingsVM: SettingsViewModel
    var isFirstLaunchPrompt: Bool = false
    @Environment(\.dismiss) private var dismiss

    @State private var showEndpointsEditor = false

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassTheme.canvasBackground.ignoresSafeArea()
                LiquidGlassTheme.studioBackdropGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if isFirstLaunchPrompt {
                            GlassContainer(cornerRadius: 24, padding: 16, interactiveGlow: true) {
                                HStack(spacing: 12) {
                                    Image(systemName: "key.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Connect Hugging Face")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                                        Text("Add your free or PRO Hugging Face token to unlock Auto Pro Enhance, Studio AI, and Magic Eraser. Stored exclusively in your iOS Keychain.")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    }
                                }
                            }
                        }

                        // HF Token Card
                        GlassContainer(cornerRadius: 24, padding: 16, interactiveGlow: true) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Label("Hugging Face API Token", systemImage: "lock.shield.fill")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.accentCyan)
                                    Spacer()
                                    if settingsVM.hasStoredToken {
                                        Label("Keychain", systemImage: "checkmark.seal.fill")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.successMint)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(LiquidGlassTheme.successMint.opacity(0.16)))
                                    }
                                }

                                SecureField("hf_ •••••••• (paste token)", text: $settingsVM.tokenDraft)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.35)))

                                Text("Required scope: Fine-grained token with \"Make calls to Inference Providers\" enabled at huggingface.co/settings/tokens.")
                                    .font(.system(size: 11, weight: .regular, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.tertiaryInk)

                                HStack(spacing: 8) {
                                    Button {
                                        Task { await settingsVM.verifyToken() }
                                    } label: {
                                        HStack(spacing: 6) {
                                            if settingsVM.isValidating {
                                                ProgressView().tint(.black)
                                            } else {
                                                Image(systemName: "checkmark.circle.fill")
                                            }
                                            Text(settingsVM.isValidating ? "Verifying…" : "Verify & Save")
                                        }
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.9))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(RoundedRectangle(cornerRadius: 14).fill(LiquidGlassTheme.accentGradient))
                                    }
                                    .buttonStyle(GlassPressButtonStyle())
                                    .disabled(settingsVM.isValidating)

                                    Button {
                                        settingsVM.saveToken()
                                    } label: {
                                        Text("Save")
                                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 12)
                                            .liquidGlass(cornerRadius: 14, intensity: 0.9)
                                    }
                                    .buttonStyle(GlassPressButtonStyle())

                                    if settingsVM.hasStoredToken {
                                        Button {
                                            settingsVM.clearToken()
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(LiquidGlassTheme.alertCoral)
                                                .padding(12)
                                                .liquidGlass(cornerRadius: 14, intensity: 0.9)
                                        }
                                        .buttonStyle(GlassPressButtonStyle())
                                    }
                                }

                                if let msg = settingsVM.validationMessage {
                                    HStack(spacing: 6) {
                                        Image(systemName: settingsVM.validationSucceeded ? "checkmark.circle.fill" : "info.circle.fill")
                                            .foregroundStyle(settingsVM.validationSucceeded ? LiquidGlassTheme.successMint : LiquidGlassTheme.warmStudioGold)
                                        Text(msg)
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    }
                                }

                                if let err = settingsVM.errorMessage {
                                    HStack(spacing: 6) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundStyle(LiquidGlassTheme.alertCoral)
                                        Text(err)
                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.alertCoral)
                                    }
                                }
                            }
                        }

                        // Configurable Model Endpoints (`ModelConfig.swift`)
                        GlassContainer(cornerRadius: 24, padding: 16) {
                            VStack(alignment: .leading, spacing: 12) {
                                Button {
                                    withAnimation(LiquidGlassTheme.fluidSpring) {
                                        showEndpointsEditor.toggle()
                                    }
                                } label: {
                                    HStack {
                                        Label("Model Endpoints", systemImage: "network")
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundStyle(LiquidGlassTheme.accentIris)
                                        Spacer()
                                        Image(systemName: showEndpointsEditor ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    }
                                }
                                .buttonStyle(.plain)

                                if showEndpointsEditor {
                                    endpointField("Router Base URL", text: $settingsVM.modelConfig.baseRouterURL)
                                    endpointField("Custom Override URL (Optional)", text: $settingsVM.modelConfig.customEndpointOverride)
                                    endpointField("Face Restoration Model", text: $settingsVM.modelConfig.faceRestorationModel)
                                    endpointField("Restoration Fallback Model", text: $settingsVM.modelConfig.faceRestorationFallbackModel)
                                    endpointField("Studio AI Edit Model", text: $settingsVM.modelConfig.studioEditModel)
                                    endpointField("Magic Eraser Inpainting Model", text: $settingsVM.modelConfig.inpaintingModel)
                                    endpointField("Studio Relight Model", text: $settingsVM.modelConfig.studioRelightModel)

                                    HStack(spacing: 10) {
                                        Button {
                                            settingsVM.saveModelConfig()
                                        } label: {
                                            Text("Save Endpoints")
                                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                                .foregroundStyle(.black.opacity(0.9))
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 10)
                                                .background(RoundedRectangle(cornerRadius: 12).fill(LiquidGlassTheme.accentGradient))
                                        }
                                        .buttonStyle(GlassPressButtonStyle())

                                        Button {
                                            settingsVM.resetModelConfig()
                                        } label: {
                                            Text("Reset Defaults")
                                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 10)
                                                .liquidGlass(cornerRadius: 12, intensity: 0.9)
                                        }
                                        .buttonStyle(GlassPressButtonStyle())
                                    }
                                } else {
                                    Text("Customize Hugging Face Inference Router models or point to your own dedicated Inference Endpoint.")
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                }
                            }
                        }

                        // Privacy & Build Info
                        GlassContainer(cornerRadius: 20, padding: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("Privacy & Security", systemImage: "hand.raised.fill")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.successMint)
                                Text("Your token never leaves your device except over TLS directly to Hugging Face. On-device Vision analysis and Core Image grading execute 100% locally using Metal GPU acceleration.")
                                    .font(.system(size: 11, weight: .regular, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isFirstLaunchPrompt ? "Skip for Now" : "Done") {
                        settingsVM.markFirstLaunchPromptHandled()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func endpointField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(LiquidGlassTheme.tertiaryInk)
            TextField(label, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(LiquidGlassTheme.primaryInk)
                .padding(9)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.32)))
        }
    }
}
