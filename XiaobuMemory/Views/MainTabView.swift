import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $viewModel.selectedTab) {
                MemoriesHomeView()
                    .tabItem {
                        Label("记忆", systemImage: "sparkles.rectangle.stack.fill")
                    }
                    .tag(0)

                CollectionsView()
                    .tabItem {
                        Label("合集", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(1)

                AskMemoryView()
                    .tabItem {
                        Label("问小布", systemImage: "bubble.left.and.text.bubble.right.fill")
                    }
                    .tag(2)

                SettingsAndEngineView()
                    .tabItem {
                        Label("引擎", systemImage: "slider.horizontal.3")
                    }
                    .tag(3)
            }
            .tint(Color(hex: "#6366F1"))

            // 悬浮一键闪记 / 长按随口记按钮（仅在记忆/合集页显示，避免遮挡对话输入框）
            if viewModel.selectedTab == 0 || viewModel.selectedTab == 1 {
                FloatingFlashCaptureButton()
                    .padding(.trailing, 18)
                    .padding(.bottom, 64)
            }

            // 顶部 Toast 反馈
            if let toast = viewModel.toastMessage {
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(toast)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 6)
                    .padding(.top, 8)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $viewModel.isShowingCaptureSheet) {
            CaptureSheetView(initialMode: viewModel.captureInitialMode)
                .environmentObject(viewModel)
        }
        .sheet(item: $viewModel.activeMemoryDetail) { item in
            NavigationStack {
                MemoryDetailView(memoryID: item.id)
                    .environmentObject(viewModel)
            }
        }
        .alert("操作提示", isPresented: Binding(
            get: { viewModel.lastErrorMessage != nil },
            set: { if !$0 { viewModel.lastErrorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {
                viewModel.lastErrorMessage = nil
            }
        } message: {
            Text(viewModel.lastErrorMessage ?? "")
        }
    }
}

private struct FloatingFlashCaptureButton: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel

    var body: some View {
        Button {
            viewModel.captureInitialMode = .quick
            viewModel.isShowingCaptureSheet = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.bold))
                Text("闪记")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: [Color(hex: "#6366F1"), Color(hex: "#06B6D4")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .shadow(color: Color(hex: "#6366F1").opacity(0.45), radius: 12, x: 0, y: 6)
        }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                viewModel.captureInitialMode = .voice
                viewModel.isShowingCaptureSheet = true
            }
        )
        .accessibilityLabel("一键闪记，长按打开随口记语音")
    }
}
