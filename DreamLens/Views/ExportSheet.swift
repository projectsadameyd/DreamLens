import SwiftUI

/// High-resolution export studio sheet supporting HEIC, JPEG, and PNG, Display P3 / sRGB profiles,
/// resolution presets, Photos Library saving, and system Share Sheet handoff.
struct ExportSheet: View {
    @Bindable var editorVM: StudioEditorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var options = ExportOptions()
    @State private var isExporting = false
    @State private var statusMessage: String?
    @State private var isError = false
    @State private var exportedURL: URL?

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassTheme.canvasBackground.ignoresSafeArea()
                LiquidGlassTheme.studioBackdropGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Format Selector
                        GlassContainer(cornerRadius: 22, padding: 14) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("FORMAT")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .tracking(1.4)
                                    .foregroundStyle(LiquidGlassTheme.secondaryInk)

                                HStack(spacing: 8) {
                                    ForEach(ExportFormat.allCases) { format in
                                        let selected = options.format == format
                                        Button {
                                            HapticsManager.selection()
                                            options.format = format
                                            exportedURL = nil
                                        } label: {
                                            VStack(spacing: 3) {
                                                Text(format.rawValue)
                                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                                Text(format == .heic ? "P3 Best" : (format == .png ? "Lossless" : "Universal"))
                                                    .font(.system(size: 9, weight: .medium, design: .rounded))
                                            }
                                            .foregroundStyle(selected ? Color.black.opacity(0.9) : LiquidGlassTheme.primaryInk)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 10)
                                            .background(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .fill(selected ? AnyShapeStyle(LiquidGlassTheme.accentGradient) : AnyShapeStyle(Color.white.opacity(0.08)))
                                            )
                                        }
                                        .buttonStyle(GlassPressButtonStyle())
                                    }
                                }

                                Text(options.format.subtitle)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.tertiaryInk)
                            }
                        }

                        // Quality, Resolution & Color Space
                        GlassContainer(cornerRadius: 22, padding: 14) {
                            VStack(spacing: 14) {
                                if options.format.supportsQualitySlider {
                                    GlassSlider(
                                        title: "Compression Quality",
                                        value: $options.quality,
                                        range: 0.5...1.0,
                                        defaultValue: 0.92,
                                        step: 0.01,
                                        symbolName: "sparkles.rectangle.stack",
                                        format: .unsignedPercent
                                    )
                                }

                                HStack {
                                    Text("Resolution")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    Spacer()
                                    Picker("Resolution", selection: $options.resolution) {
                                        ForEach(ExportResolution.allCases) { res in
                                            Text(res.rawValue).tag(res)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .tint(LiquidGlassTheme.accentCyan)
                                }

                                Divider().overlay(LiquidGlassTheme.hairlineSeparator)

                                HStack {
                                    Text("Color Space")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    Spacer()
                                    Picker("Color Space", selection: $options.colorSpace) {
                                        ForEach(ExportColorSpace.allCases) { cs in
                                            Text(cs.rawValue).tag(cs)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                    .frame(width: 175)
                                }

                                Divider().overlay(LiquidGlassTheme.hairlineSeparator)

                                Toggle(isOn: $options.preserveMetadata) {
                                    Text("Embed 300 DPI Studio Metadata")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(LiquidGlassTheme.primaryInk)
                                }
                                .tint(LiquidGlassTheme.accentCyan)
                            }
                        }

                        if let statusMessage {
                            HStack(spacing: 8) {
                                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                    .foregroundStyle(isError ? LiquidGlassTheme.alertCoral : LiquidGlassTheme.successMint)
                                Text(statusMessage)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                Spacer()
                            }
                            .padding(12)
                            .liquidGlass(cornerRadius: 16, intensity: 0.95)
                        }

                        // Export Actions
                        VStack(spacing: 10) {
                            Button {
                                Task { await exportAndSaveToPhotos() }
                            } label: {
                                HStack(spacing: 8) {
                                    if isExporting {
                                        ProgressView().tint(.black)
                                    } else {
                                        Image(systemName: "square.and.arrow.down.fill")
                                    }
                                    Text(isExporting ? "Rendering Master…" : "Save to Photos")
                                }
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.9))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .background(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(LiquidGlassTheme.accentGradient)
                                )
                            }
                            .buttonStyle(GlassPressButtonStyle())
                            .disabled(isExporting)

                            if let exportedURL {
                                ShareLink(item: exportedURL) {
                                    HStack(spacing: 8) {
                                        Image(systemName: "square.and.arrow.up")
                                        Text("Share Exported File")
                                    }
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .liquidGlass(cornerRadius: 16, intensity: 0.95)
                                }
                            } else {
                                Button {
                                    Task { await prepareShareFile() }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "doc.badge.arrow.up")
                                        Text("Prepare File for Sharing")
                                    }
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(LiquidGlassTheme.primaryInk)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .liquidGlass(cornerRadius: 16, intensity: 0.95)
                                }
                                .buttonStyle(GlassPressButtonStyle())
                                .disabled(isExporting)
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Export Master")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func exportAndSaveToPhotos() async {
        isExporting = true
        statusMessage = nil
        isError = false
        defer { isExporting = false }

        do {
            guard let rendered = editorVM.renderFullResolution(maxDimension: options.resolution.maxDimension) else {
                throw PhotoExportError.encodingFailed
            }
            let data = try await PhotoExportService.shared.encode(image: rendered, options: options)
            let url = try await PhotoExportService.shared.writeTemporaryFile(data: data, format: options.format)
            try await PhotoExportService.shared.saveToPhotoLibrary(data: data)

            exportedURL = url
            let sizeMB = Double(data.count) / (1024.0 * 1024.0)
            statusMessage = String(format: "Saved %@ (%.2f MB) to Photos", options.format.rawValue, sizeMB)
            HapticsManager.success()
        } catch {
            isError = true
            statusMessage = error.localizedDescription
            HapticsManager.error()
        }
    }

    private func prepareShareFile() async {
        isExporting = true
        statusMessage = nil
        isError = false
        defer { isExporting = false }

        do {
            guard let rendered = editorVM.renderFullResolution(maxDimension: options.resolution.maxDimension) else {
                throw PhotoExportError.encodingFailed
            }
            let data = try await PhotoExportService.shared.encode(image: rendered, options: options)
            let url = try await PhotoExportService.shared.writeTemporaryFile(data: data, format: options.format)
            exportedURL = url
            let sizeMB = Double(data.count) / (1024.0 * 1024.0)
            statusMessage = String(format: "Ready to share (%@ · %.2f MB)", options.format.rawValue, sizeMB)
            HapticsManager.success()
        } catch {
            isError = true
            statusMessage = error.localizedDescription
            HapticsManager.error()
        }
    }
}
