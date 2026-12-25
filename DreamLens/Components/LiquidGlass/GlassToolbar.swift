import SwiftUI

/// Primary editing categories inside the floating collapsible Liquid Glass dock.
enum ToolTab: String, CaseIterable, Identifiable, Sendable {
    case enhance = "Enhance"
    case studioAI = "Studio AI"
    case magicEraser = "Eraser"
    case perspective = "Crop"
    case lightColor = "Light"
    case effects = "Effects"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .enhance: return "sparkles"
        case .studioAI: return "wand.and.stars"
        case .magicEraser: return "eraser.fill"
        case .perspective: return "crop.rotate"
        case .lightColor: return "slider.horizontal.3"
        case .effects: return "camera.filters"
        }
    }

    var fullTitle: String {
        switch self {
        case .enhance: return "Enhance"
        case .studioAI: return "Studio AI"
        case .magicEraser: return "Magic Eraser"
        case .perspective: return "Perspective & Crop"
        case .lightColor: return "Light & Color"
        case .effects: return "Effects & Finish"
        }
    }
}

/// Floating collapsible Liquid Glass bottom dock with fluid `matchedGeometryEffect` selection indicator.
struct GlassToolbar: View {
    @Binding var selectedTab: ToolTab
    @Binding var isCollapsed: Bool
    @Namespace private var pillNamespace

    var body: some View {
        VStack(spacing: 6) {
            // Subtle collapse/expand handle above the dock
            Button {
                HapticsManager.selection()
                withAnimation(LiquidGlassTheme.fluidSpring) {
                    isCollapsed.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: isCollapsed ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                    Text(isCollapsed ? selectedTab.fullTitle : "Hide Tools")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(LiquidGlassTheme.secondaryInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .liquidGlassCapsule(intensity: 0.85)
            }
            .buttonStyle(GlassPressButtonStyle())

            // Tab strip
            HStack(spacing: 2) {
                ForEach(ToolTab.allCases) { tab in
                    let isSelected = tab == selectedTab
                    Button {
                        HapticsManager.selection()
                        withAnimation(LiquidGlassTheme.fluidSpring) {
                            if selectedTab == tab && !isCollapsed {
                                // Tapping active tab keeps it expanded gently
                                return
                            }
                            selectedTab = tab
                            isCollapsed = false
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 16, weight: isSelected ? .semibold : .regular))
                                .symbolEffect(.bounce.down, value: isSelected)
                            Text(tab.rawValue)
                                .font(.system(size: 10, weight: isSelected ? .semibold : .medium, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }
                        .foregroundStyle(
                            isSelected ? Color.white : LiquidGlassTheme.secondaryInk
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                LiquidGlassTheme.accentCyan.opacity(0.28),
                                                LiquidGlassTheme.accentIris.opacity(0.24)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .strokeBorder(LiquidGlassTheme.specularBorder, lineWidth: 0.9)
                                    }
                                    .matchedGeometryEffect(id: "activeToolPill", in: pillNamespace)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
            .liquidGlass(cornerRadius: 24, intensity: 1.05, interactiveGlow: true)
        }
    }
}
