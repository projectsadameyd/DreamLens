import SwiftUI

/// Entry point for DreamLens — configured in a dark-mode-first Liquid Glass photography studio theme.
@main
struct DreamLensApp: App {
    @State private var editorVM = StudioEditorViewModel()
    @State private var settingsVM = SettingsViewModel()

    var body: some Scene {
        WindowGroup {
            ZStack {
                LiquidGlassTheme.canvasBackground
                    .ignoresSafeArea()

                if editorVM.originalImage == nil {
                    HomeGalleryView(editorVM: editorVM, settingsVM: settingsVM)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                } else {
                    StudioEditorView(editorVM: editorVM, settingsVM: settingsVM)
                        .transition(.opacity.combined(with: .scale(scale: 1.01)))
                }
            }
            .animation(LiquidGlassTheme.fluidSpring, value: editorVM.originalImage != nil)
            .preferredColorScheme(.dark)
            .tint(LiquidGlassTheme.accentCyan)
            .sheet(isPresented: $settingsVM.shouldPromptOnFirstLaunch) {
                SettingsView(settingsVM: settingsVM, isFirstLaunchPrompt: true)
                    .presentationBackground(.ultraThinMaterial)
            }
        }
    }
}
