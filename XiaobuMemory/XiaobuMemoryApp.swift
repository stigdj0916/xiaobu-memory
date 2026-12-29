import SwiftUI

@main
struct XiaobuMemoryApp: App {
    @StateObject private var viewModel = MemoryStoreViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(viewModel)
                .onOpenURL { url in
                    handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        viewModel.reloadAll()
                    }
                }
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "xiaobumemory" else { return }
        switch url.host {
        case "capture":
            viewModel.captureInitialMode = .screenshot
            viewModel.isShowingCaptureSheet = true
        case "voice":
            viewModel.captureInitialMode = .voice
            viewModel.isShowingCaptureSheet = true
        case "ask":
            viewModel.selectedTab = 2
        case "collections":
            viewModel.selectedTab = 1
        case "memory":
            let idString = url.lastPathComponent
            if let uuid = UUID(uuidString: idString),
               let found = viewModel.memories.first(where: { $0.id == uuid }) {
                viewModel.selectedTab = 0
                viewModel.activeMemoryDetail = found
            }
        default:
            break
        }
    }
}
