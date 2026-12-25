# DreamLens — AI Photo Studio (iOS / SwiftUI)

**DreamLens** is a dark-mode-first, Apple Liquid Glass–inspired AI photo editing studio written in pure **Swift / SwiftUI** (iOS 17.0+), powered by on-device **Apple Vision**, **Metal-backed Core Image (Display P3)**, and the **Hugging Face Inference Router API**. It is pre-configured to archive and export as a sideloadable `.ipa` for **AltStore**, **SideStore**, or **Sideloadly**.

---

## Project Folder Structure

```text
DreamLens/
├── DreamLens.xcodeproj/
│   ├── project.pbxproj
│   └── xcshareddata/xcschemes/DreamLens.xcscheme
├── .github/workflows/build-ipa.yml
├── README.md
└── DreamLens/
    ├── App/
    │   └── DreamLensApp.swift
    ├── Models/
    │   ├── ModelConfig.swift
    │   ├── EditParameters.swift
    │   ├── EditLayer.swift
    │   ├── ProEnhanceStage.swift
    │   ├── StudioPreset.swift
    │   ├── SceneAnalysisResult.swift
    │   └── ExportOptions.swift
    ├── Components/LiquidGlass/
    │   ├── LiquidGlassTheme.swift
    │   ├── GlassContainer.swift
    │   ├── GlassToolbar.swift
    │   ├── GlassSlider.swift
    │   ├── GlassPillProgress.swift
    │   ├── BeforeAfterCanvas.swift
    │   └── RelightDirectionPad.swift
    ├── Services/
    │   ├── HapticsManager.swift
    │   ├── KeychainManager.swift
    │   ├── PromptOptimizer.swift
    │   ├── HuggingFaceService.swift
    │   ├── VisionAnalyzerService.swift
    │   ├── ImagePipelineManager.swift
    │   └── PhotoExportService.swift
    ├── ViewModels/
    │   ├── SettingsViewModel.swift
    │   └── StudioEditorViewModel.swift
    ├── Views/
    │   ├── HomeGalleryView.swift
    │   ├── StudioEditorView.swift
    │   ├── MultiStepEnhanceSheet.swift
    │   ├── EditWithStudioSheet.swift
    │   ├── MagicEraserOverlayView.swift
    │   ├── LayerStackSheet.swift
    │   ├── ExportSheet.swift
    │   ├── SettingsView.swift
    │   ├── CameraCaptureView.swift
    │   └── ToolPanels/
    │       ├── EnhanceToolPanel.swift
    │       ├── StudioAIToolPanel.swift
    │       ├── MagicEraserToolPanel.swift
    │       ├── PerspectiveCropToolPanel.swift
    │       ├── LightColorToolPanel.swift
    │       └── EffectsFinishToolPanel.swift
    └── Resources/
        ├── Info.plist
        └── Assets.xcassets/
            ├── Contents.json
            ├── AccentColor.colorset/Contents.json
            └── AppIcon.appiconset/Contents.json
```

---

## Configurable Hugging Face Model Endpoints

All endpoints are centralized in [`ModelConfig.swift`](DreamLens/Models/ModelConfig.swift) and can be modified live inside **Settings → Model Endpoints** (persisted in `UserDefaults` with one-tap reset).

| Pipeline Task | Default Endpoint / Model ID | Notes |
|---|---|---|
| Router Base URL | `https://router.huggingface.co/hf-inference/models` | Supports custom dedicated HF Inference Endpoint override |
| Stage 3 — Face & Portrait Restoration | `black-forest-labs/FLUX.1-Kontext-dev` | Automatic fallback to `stabilityai/stable-diffusion-xl-refiner-1.0` |
| Studio AI — Prompt Editing | `black-forest-labs/FLUX.1-Kontext-dev` | Meta-Prompt enriched via `PromptOptimizer` |
| Magic Eraser — Inpainting | `diffusers/stable-diffusion-xl-1.0-inpainting-0.1` | Binary brush mask (`white = erase`) |
| Cloud Segmentation Fallback | `briaai/RMBG-1.4` | On-device `VNGenerateForegroundInstanceMaskRequest` runs first |
| Stage 4 — Studio Relighting | `black-forest-labs/FLUX.1-Kontext-dev` | Paired with local Metal/Core Image editorial grade |

### First-Launch API Token Setup
1. Open [huggingface.co/settings/tokens](https://huggingface.co/settings/tokens) and create a **Fine-grained** access token.
2. Enable **"Make calls to Inference Providers"**.
3. Launch DreamLens — on first launch, the Settings sheet prompts you to paste and verify your token. It is stored strictly in the **iOS Keychain** (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) and never hardcoded.

> **Tip:** Without a Hugging Face token, you can still explore the entire studio, load the built-in sample portrait, run **on-device Vision + Core Image** Pro Enhance, edit with all Light/Color/Curve/Crop/Effects tools, and export full-resolution HEIC/JPEG/PNG files.

---

## Building & Exporting a Sideloadable `.ipa`

### Option A: Xcode GUI (macOS)
1. Open `DreamLens/DreamLens.xcodeproj` in **Xcode 15.4 / 16+**.
2. Select the **DreamLens** target → **Signing & Capabilities**.
3. Update **Bundle Identifier** from `com.yourname.dreamlens` to your own unique reverse-DNS ID (e.g. `com.alex.dreamlens`).
4. Select your Apple ID / Team (free Personal Team works for sideloading) and select destination **Any iOS Device (arm64)**.
5. Run **Product → Archive**.
6. In the Organizer window:
   - Choose **Distribute App → Custom → Debugging / Ad Hoc** (or copy `DreamLens.app` out of the archive's `Products/Applications/` folder).
   - To create an **unsigned `.ipa`**, place `DreamLens.app` inside a folder named `Payload/`, compress it to `Payload.zip`, and rename it to `DreamLens.ipa`.

### Option B: Command-Line Unsigned `.ipa` (macOS)
```bash
xcodebuild clean archive \
  -project DreamLens.xcodeproj \
  -scheme DreamLens \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath ./build/DreamLens.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  AD_HOC_CODE_SIGNING_ALLOWED=YES

mkdir -p ./build/ipa/Payload
cp -R ./build/DreamLens.xcarchive/Products/Applications/DreamLens.app ./build/ipa/Payload/
(cd ./build/ipa && zip -qry ../DreamLens-unsigned.ipa Payload)
```

### Option C: GitHub Actions (No Mac Needed)
1. Push this `DreamLens/` folder to a GitHub repository.
2. Open the **Actions** tab → select **Build DreamLens Unsigned IPA** → click **Run workflow**.
3. Download the `DreamLens-unsigned-ipa` artifact when finished.

---

## Sideloading the `.ipa`

- **AltStore / SideStore:** Transfer `DreamLens-unsigned.ipa` to your iPhone → open **My Apps → `+`** → choose the `.ipa`. AltStore/SideStore automatically signs it with your Apple ID and refreshes it every 7 days.
- **Sideloadly (macOS/Windows):** Connect your iPhone → drag `DreamLens-unsigned.ipa` into Sideloadly → enter your Apple ID → click **Start**.

---

## Verification Status

> This project was authored in a Linux environment without `xcodebuild` / `swiftc`. All Swift files, `project.pbxproj` UUID references, `Info.plist` XML, `DreamLens.xcscheme`, and `Assets.xcassets` JSON manifests passed automated structural & API static audits. Compile once on macOS/Xcode or via the included GitHub Actions workflow to produce the signed or unsigned `.ipa`.
