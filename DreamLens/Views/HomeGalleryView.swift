import PhotosUI
import SwiftUI

/// Studio launch screen featuring Liquid Glass hero card, photo library picker,
/// camera capture trigger, sample portrait loader, and curated preset preview strip.
struct HomeGalleryView: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Bindable var settingsVM: SettingsViewModel

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showSettings = false
    @State private var isLoadingPhoto = false

    var body: some View {
        ZStack {
            // Ambient Liquid Glass optical backdrop
            LiquidGlassTheme.studioBackdropGradient
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top brand & HF status bar
                HStack {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(LiquidGlassTheme.accentGradient)
                                .frame(width: 36, height: 36)
                            Image(systemName: "camera.aperture")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.black.opacity(0.85))
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("DreamLens")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.primaryInk)
                            Text("AI PHOTO STUDIO")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                        }
                    }

                    Spacer()

                    // API Token status chip
                    Button {
                        HapticsManager.selection()
                        showSettings = true
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(settingsVM.hasStoredToken ? LiquidGlassTheme.successMint : LiquidGlassTheme.warmStudioGold)
                                .frame(width: 7, height: 7)
                            Text(settingsVM.hasStoredToken ? "HF Ready" : "Add HF Key")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(LiquidGlassTheme.primaryInk)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .liquidGlassCapsule(intensity: 1.0)
                    }
                    .buttonStyle(GlassPressButtonStyle())
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        // Hero Studio Card
                        GlassContainer(cornerRadius: 30, padding: 22, interactiveGlow: true) {
                            VStack(alignment: .leading, spacing: 18) {
                                HStack {
                                    Text("PRO AI WORKFLOW")
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .tracking(1.8)
                                        .foregroundStyle(LiquidGlassTheme.accentCyan)
                                    Spacer()
                                    Image(systemName: "sparkles")
                                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                }

                                Text("Full-frame polish.\nLiquid Glass precision.")
                                    .font(.system(size: 29, weight: .bold, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    .lineSpacing(2)

                                Text("4-stage Auto Pro Enhance, prompt-driven Studio AI editing, Magic Eraser inpainting, and Metal-accelerated non-destructive grading.")
                                    .font(.system(size: 14, weight: .regular, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                    .lineSpacing(3)

                                // Primary Import CTA
                                PhotosPicker(
                                    selection: $selectedPhotoItem,
                                    matching: .images,
                                    photoLibrary: .shared()
                                ) {
                                    HStack(spacing: 10) {
                                        if isLoadingPhoto {
                                            ProgressView()
                                                .tint(.black)
                                        } else {
                                            Image(systemName: "photo.on.rectangle.angled")
                                                .font(.system(size: 17, weight: .semibold))
                                        }
                                        Text(isLoadingPhoto ? "Opening Photo…" : "Open from Library")
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                    }
                                    .foregroundStyle(Color.black.opacity(0.9))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(LiquidGlassTheme.accentGradient)
                                    )
                                    .shadow(color: LiquidGlassTheme.accentCyan.opacity(0.32), radius: 14, x: 0, y: 6)
                                }
                                .buttonStyle(GlassPressButtonStyle())

                                // Secondary actions row
                                HStack(spacing: 10) {
                                    Button {
                                        HapticsManager.selection()
                                        showCamera = true
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "camera.fill")
                                            Text("Shoot")
                                        }
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.primaryInk)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .liquidGlass(cornerRadius: 15, intensity: 0.95)
                                    }
                                    .buttonStyle(GlassPressButtonStyle())

                                    Button {
                                        HapticsManager.impact(.medium)
                                        let sample = SamplePortraitGenerator.generateStudioSampleImage()
                                        editorVM.loadImage(sample)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "wand.and.stars")
                                            Text("Try Sample")
                                        }
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.warmStudioGold)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .liquidGlass(cornerRadius: 15, intensity: 0.95)
                                    }
                                    .buttonStyle(GlassPressButtonStyle())
                                }
                            }
                        }

                        // Capabilities Bento Strip
                        VStack(alignment: .leading, spacing: 10) {
                            Text("STUDIO PIPELINE")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                .padding(.horizontal, 4)

                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                capabilityTile(symbol: "viewfinder.circle.fill", title: "Vision Analysis", subtitle: "Faces, horizon & histogram", tint: LiquidGlassTheme.accentCyan)
                                capabilityTile(symbol: "face.smiling.inverse", title: "Portrait Restore", subtitle: "Natural texture & catchlights", tint: LiquidGlassTheme.accentIris)
                                capabilityTile(symbol: "sun.horizon.fill", title: "Studio Relight", subtitle: "2D key light + bokeh", tint: LiquidGlassTheme.warmStudioGold)
                                capabilityTile(symbol: "eraser.fill", title: "Magic Eraser", subtitle: "HF inpainting cleanup", tint: LiquidGlassTheme.successMint)
                            }
                        }

                        // Curated Presets Preview
                        VStack(alignment: .leading, spacing: 10) {
                            Text("CURATED STUDIO PRESETS")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                .padding(.horizontal, 4)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(StudioPreset.curated) { preset in
                                        VStack(alignment: .leading, spacing: 10) {
                                            ZStack {
                                                Circle()
                                                    .fill(
                                                        LinearGradient(
                                                            colors: [preset.accentColor, preset.secondaryColor],
                                                            startPoint: .topLeading,
                                                            endPoint: .bottomTrailing
                                                        )
                                                    )
                                                    .frame(width: 36, height: 36)
                                                Image(systemName: preset.symbolName)
                                                    .font(.system(size: 15, weight: .semibold))
                                                    .foregroundStyle(.white)
                                            }
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(preset.name)
                                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                                Text(preset.tagline)
                                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                                    .foregroundStyle(LiquidGlassTheme.secondaryInk)
                                            }
                                        }
                                        .frame(width: 148, alignment: .leading)
                                        .padding(14)
                                        .liquidGlass(cornerRadius: 20, intensity: 0.9)
                                    }
                                }
                                .padding(.horizontal, 2)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 34)
                }
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            isLoadingPhoto = true
            Task {
                defer { isLoadingPhoto = false }
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    editorVM.loadImage(image)
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraCaptureView { captured in
                editorVM.loadImage(captured)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(settingsVM: settingsVM, isFirstLaunchPrompt: false)
                .presentationBackground(.ultraThinMaterial)
        }
    }

    private func capabilityTile(symbol: String, title: String, subtitle: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(LiquidGlassTheme.primaryInk)
            Text(subtitle)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .liquidGlass(cornerRadius: 20, intensity: 0.9)
    }
}
