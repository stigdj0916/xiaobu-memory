import SwiftUI

/// 顶部 AI 引擎模式快捷切换胶囊（随时在「端云协同 / 纯云端多模态 / 纯端侧离线」之间切换）
struct EngineModeSwitcherPill: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel

    var body: some View {
        Menu {
            ForEach(AIEngineMode.allCases) { mode in
                Button {
                    viewModel.switchEngineMode(mode)
                } label: {
                    Label {
                        VStack(alignment: .leading) {
                            Text(mode.title)
                            Text(mode.privacyLevel)
                        }
                    } icon: {
                        Image(systemName: viewModel.settings.mode == mode ? "checkmark.circle.fill" : mode.systemImage)
                    }
                }
            }
            Divider()
            Button {
                viewModel.selectedTab = 3
            } label: {
                Label("配置云端 API Key 与脱敏", systemImage: "slider.horizontal.3")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: viewModel.settings.mode.systemImage)
                    .font(.caption.weight(.semibold))
                Text(viewModel.settings.mode.badgeTitle)
                    .font(.caption.weight(.semibold))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(viewModel.settings.mode.accentColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(viewModel.settings.mode.accentColor.opacity(0.12), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(viewModel.settings.mode.accentColor.opacity(0.32), lineWidth: 1)
            )
        }
    }
}

/// 分类与来源小标签
struct MemoryBadgeView: View {
    let text: String
    let icon: String?
    let color: Color

    init(text: String, icon: String? = nil, color: Color) {
        self.text = text
        self.icon = icon
        self.color = color
    }

    var body: some View {
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2)
            }
            Text(text)
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
    }
}

/// 流体光场卡片背景修饰器（致敬 ColorOS 16/17 风格）
struct FluidCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func fluidCard(cornerRadius: CGFloat = 18) -> some View {
        modifier(FluidCardModifier(cornerRadius: cornerRadius))
    }
}
