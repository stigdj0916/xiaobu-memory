import Foundation
import AppIntents

/// iOS 系统快捷指令 Intent：配合「动作按钮 (Action Button)」或「轻点背面 (Back Tap)」实现屏幕一键闪记
/// 推荐系统快捷指令组合：
/// 1. 截屏（Take Screenshot）
/// 2. 用小布记忆一键闪记（FlashCaptureScreenshotIntent，传入「截屏」）
struct FlashCaptureScreenshotIntent: AppIntent {
    static var title: LocalizedStringResource = "用小布记忆一键闪记"
    static var description = IntentDescription("识别当前屏幕截图中的图文、取餐码、取件码、账单或日程，自动生成摘要并归入智能合集。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "屏幕截图")
    var screenshot: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let imageData = screenshot.data
        let store = AppGroupStore.shared
        let collections = store.loadCollections()

        let input = MemoryCaptureInput(
            text: "",
            primaryImageData: imageData,
            sourceApp: "动作按钮闪记"
        )

        let analysis = try await AIEngineRouter.shared.analyzeCapture(input, collections: collections)
        var filenames: [String] = []
        if let saved = store.saveImageData(imageData, prefix: "shot") {
            filenames.append(saved)
        }

        let item = MemoryItem(
            title: analysis.title,
            summary: analysis.summary,
            rawContent: analysis.rawContent,
            markdownPoints: analysis.markdownPoints,
            category: analysis.category,
            tags: analysis.tags,
            collectionID: analysis.suggestedCollectionID,
            sourceApp: "动作按钮闪记",
            imageFilenames: filenames,
            engineUsed: analysis.engineUsed,
            wasPrivacyRedacted: analysis.wasPrivacyRedacted,
            processingPipelineNote: analysis.pipelineNote,
            pickup: analysis.pickup,
            bill: analysis.bill,
            schedule: analysis.schedule,
            video: analysis.video,
            contact: analysis.contact,
            todos: analysis.todos
        )
        store.appendMemory(item)

        if let pickup = item.pickup, store.loadSettings().autoStartLiveActivityForCodes {
            await MainActor.run {
                LiveActivityManager.shared.startOrUpdate(for: item)
            }
            return .result(dialog: "已闪记「\(pickup.merchantOrStation)」\(pickup.kind.title) \(pickup.code)，并已推送至灵动岛！")
        }

        return .result(dialog: "已闪记：\(item.title)（使用\(item.engineUsed.badgeTitle)引擎）")
    }
}

/// 快速文字 / 剪贴板一键闪记 Intent
struct QuickTextFlashIntent: AppIntent {
    static var title: LocalizedStringResource = "小布记忆快速记文本"
    static var description = IntentDescription("将传入的文本、快递短信、会议消息或随口灵感智能摘要并存入小布记忆。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "要记录的内容")
    var content: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = AppGroupStore.shared
        let collections = store.loadCollections()
        let analysis = try await AIEngineRouter.shared.analyzeCapture(
            MemoryCaptureInput(text: content, sourceApp: "快捷指令"),
            collections: collections
        )

        let item = MemoryItem(
            title: analysis.title,
            summary: analysis.summary,
            rawContent: analysis.rawContent,
            markdownPoints: analysis.markdownPoints,
            category: analysis.category,
            tags: analysis.tags,
            collectionID: analysis.suggestedCollectionID,
            sourceApp: "快捷指令",
            engineUsed: analysis.engineUsed,
            wasPrivacyRedacted: analysis.wasPrivacyRedacted,
            processingPipelineNote: analysis.pipelineNote,
            pickup: analysis.pickup,
            bill: analysis.bill,
            schedule: analysis.schedule,
            video: analysis.video,
            contact: analysis.contact,
            todos: analysis.todos
        )
        store.appendMemory(item)

        if let pickup = item.pickup, store.loadSettings().autoStartLiveActivityForCodes {
            await MainActor.run {
                LiveActivityManager.shared.startOrUpdate(for: item)
            }
        }
        return .result(dialog: "已记下：\(item.title)")
    }
}

/// 在 Siri 或快捷指令中直接向小布记忆提问
struct AskXiaobuShortcutIntent: AppIntent {
    static var title: LocalizedStringResource = "问小布记忆"
    static var description = IntentDescription("用自然语言检索并问答你保存过的所有记忆。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "问题")
    var question: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = AppGroupStore.shared
        let result = try await AIEngineRouter.shared.answerQuestion(
            question,
            scopeMemories: store.loadMemories(),
            persona: store.loadPersona(),
            history: []
        )
        let plain = result.answer
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
        return .result(dialog: "\(plain)")
    }
}

/// 向 iOS 系统注册预置 Siri 与快捷指令入口
struct XiaobuShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: QuickTextFlashIntent(),
            phrases: [
                "用\(.applicationName)记一下",
                "打开\(.applicationName)快速闪记"
            ],
            shortTitle: "小布快速闪记",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: AskXiaobuShortcutIntent(),
            phrases: [
                "问一下\(.applicationName)",
                "用\(.applicationName)查记忆"
            ],
            shortTitle: "问小布记忆",
            systemImageName: "bubble.left.and.text.bubble.right.fill"
        )
    }
}
