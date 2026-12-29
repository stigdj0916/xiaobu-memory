import Foundation
import SwiftUI

/// 演示场景模板（方便用户在无相册截图的模拟器内一键体验全部功能）
struct FlashDemoScenario: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let icon: String
    let accentHex: String
    let sourceApp: String
    let sourceURL: String?
    let hintCategory: MemoryCategory
    let content: String

    static let presets: [FlashDemoScenario] = [
        FlashDemoScenario(
            title: "喜茶取餐码",
            subtitle: "一键识别并登上灵动岛",
            icon: "cup.and.saucer.fill",
            accentHex: "#F59E0B",
            sourceApp: "微信小程序",
            sourceURL: nil,
            hintCategory: .pickup,
            content: "喜茶（万象城GO店）\n制作中 预计等待 8 分钟\n取餐码：B-209\n多肉葡萄（去冰/少糖）x1\n实付：¥19.00"
        ),
        FlashDemoScenario(
            title: "快递取件短信",
            subtitle: "自动脱敏手机号并提取驿站码",
            icon: "shippingbox.fill",
            accentHex: "#FB923C",
            sourceApp: "短信截图",
            sourceURL: nil,
            hintCategory: .pickup,
            content: "【丰巢快递柜】凭取件码 829140 至阳光花园北门1号柜领取您的京东包裹，联系电话 13912345678，24小时内免费寄存。"
        ),
        FlashDemoScenario(
            title: "餐饮小票记账",
            subtitle: "自动归入账单合集统计",
            icon: "yensign.circle.fill",
            accentHex: "#10B981",
            sourceApp: "小票拍照",
            sourceURL: nil,
            hintCategory: .bill,
            content: "瑞幸咖啡\n生椰拿铁（冰/不另外加糖）x1\n小黄油拿铁 x1\n实付金额：¥31.80"
        ),
        FlashDemoScenario(
            title: "微信约见日程",
            subtitle: "识别时间地点并同步日历",
            icon: "calendar.badge.clock",
            accentHex: "#8B5CF6",
            sourceApp: "微信聊天",
            sourceURL: nil,
            hintCategory: .schedule,
            content: "明晚 19:30 在湖滨银泰in77 外婆家餐厅和大学室友聚餐，记得提前网上取号！"
        ),
        FlashDemoScenario(
            title: "B站长视频摘要",
            subtitle: "生成结构化章节时间轴",
            icon: "play.rectangle.fill",
            accentHex: "#EF4444",
            sourceApp: "哔哩哔哩",
            sourceURL: "https://www.bilibili.com/video/BV1demo",
            hintCategory: .video,
            content: "SwiftUI + iOS 17 AppIntents 实战（18:40）\n00:00 为什么动作按钮是最好的 AI 入口\n04:20 用 IntentFile 接收截屏数据\n09:15 ActivityKit 灵动岛实时活动设计规范\n14:50 Share Extension 与 App Group 数据共享"
        ),
        FlashDemoScenario(
            title: "名片联系人",
            subtitle: "一键保存至系统通讯录",
            icon: "person.crop.rectangle.fill",
            accentHex: "#EC4899",
            sourceApp: "名片拍照",
            sourceURL: nil,
            hintCategory: .contact,
            content: "名片识别\n姓名：陈思远\n公司：星图智能科技\n电话：13800138999\n邮箱：siyuan@example.com"
        )
    ]
}

@MainActor
final class MemoryStoreViewModel: ObservableObject {
    @Published var memories: [MemoryItem] = []
    @Published var collections: [MemoryCollection] = []
    @Published var chatMessages: [ChatMessage] = []
    @Published var persona: PersonaProfile = PersonaProfile()
    @Published var settings: AIEngineSettings = AIEngineSettings()

    @Published var searchText: String = ""
    @Published var selectedCategory: MemoryCategory? = nil
    @Published var selectedTab: Int = 0
    @Published var isShowingCaptureSheet: Bool = false
    @Published var captureInitialMode: CaptureInputTab = .quick
    @Published var activeMemoryDetail: MemoryItem? = nil

    @Published var isProcessingCapture: Bool = false
    @Published var isAskingQuestion: Bool = false
    @Published var generatingDigestCollectionID: UUID? = nil
    @Published var toastMessage: String? = nil
    @Published var lastErrorMessage: String? = nil

    private let store = AppGroupStore.shared

    init() {
        reloadAll()
    }

    func reloadAll() {
        memories = store.loadMemories()
        collections = store.loadCollections()
        chatMessages = store.loadChatHistory()
        persona = store.loadPersona()
        settings = store.loadSettings()
        LiveActivityManager.shared.syncActiveActivities()
    }

    // MARK: - 筛选与建议

    var filteredMemories: [MemoryItem] {
        memories.filter { item in
            if let cat = selectedCategory, item.category != cat {
                return false
            }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else { return true }
            return item.title.localizedCaseInsensitiveContains(q)
                || item.summary.localizedCaseInsensitiveContains(q)
                || item.rawContent.localizedCaseInsensitiveContains(q)
                || item.tags.contains(where: { $0.localizedCaseInsensitiveContains(q) })
                || (item.pickup?.code.localizedCaseInsensitiveContains(q) ?? false)
        }
    }

    var suggestionCards: [SuggestionCard] {
        PersonaEngine.buildSuggestions(memories: memories, collections: collections, persona: persona)
    }

    func memories(in collection: MemoryCollection) -> [MemoryItem] {
        memories.filter { item in
            item.collectionID == collection.id || collection.linkedCategories.contains(item.category)
        }
    }

    func collection(for id: UUID?) -> MemoryCollection? {
        guard let id else { return nil }
        return collections.first { $0.id == id }
    }

    // MARK: - 三模式 AI 引擎实时切换

    func switchEngineMode(_ mode: AIEngineMode) {
        settings.mode = mode
        store.saveSettings(settings)
        showToast("已切换至「\(mode.title)」引擎")
    }

    func updateSettings(_ newSettings: AIEngineSettings) {
        settings = newSettings
        store.saveSettings(settings)
    }

    func saveAPIKey(_ key: String, for preset: CloudProviderPreset) {
        do {
            try KeychainService.shared.saveAPIKey(key, for: preset)
            showToast("已安全保存 \(preset.displayName) API Key")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func hasAPIKey(for preset: CloudProviderPreset) -> Bool {
        KeychainService.shared.hasAPIKey(for: preset)
    }

    // MARK: - 核心「一键闪记」执行流

    @discardableResult
    func captureMemory(
        text: String,
        images: [Data] = [],
        mediaFileURL: URL? = nil,
        sourceApp: String = "一键闪记",
        sourceURL: String? = nil,
        hintCategory: MemoryCategory? = nil,
        overrideMode: AIEngineMode? = nil
    ) async -> MemoryItem? {
        isProcessingCapture = true
        lastErrorMessage = nil
        defer { isProcessingCapture = false }

        let input = MemoryCaptureInput(
            text: text,
            primaryImageData: images.first,
            additionalImages: images.count > 1 ? Array(images.dropFirst()) : [],
            mediaFileURL: mediaFileURL,
            sourceApp: sourceApp,
            sourceURL: sourceURL,
            hintCategory: hintCategory
        )

        do {
            let output = try await AIEngineRouter.shared.analyzeCapture(
                input,
                collections: collections,
                overrideMode: overrideMode
            )

            var filenames: [String] = []
            for img in (images + output.downloadedImages).prefix(9) {
                if let saved = store.saveImageData(img, prefix: "flash") {
                    filenames.append(saved)
                }
            }

            let resolvedSourceApp = output.sourceMeta?.platformRaw
                .flatMap(SupportedAppPlatform.init(rawValue:))?.displayName ?? sourceApp

            let newItem = MemoryItem(
                title: output.title,
                summary: output.summary,
                rawContent: output.rawContent,
                markdownPoints: output.markdownPoints,
                category: output.category,
                tags: output.tags,
                collectionID: output.suggestedCollectionID,
                sourceApp: resolvedSourceApp,
                sourceURL: output.resolvedSourceURL ?? sourceURL,
                imageFilenames: filenames,
                createdAt: .now,
                engineUsed: output.engineUsed,
                wasPrivacyRedacted: output.wasPrivacyRedacted,
                processingPipelineNote: output.pipelineNote,
                pickup: output.pickup,
                bill: output.bill,
                schedule: output.schedule,
                video: output.video,
                contact: output.contact,
                place: output.place,
                product: output.product,
                sourceMeta: output.sourceMeta,
                todos: output.todos
            )

            store.appendMemory(newItem)
            memories = store.loadMemories()
            persona = PersonaEngine.rebuildPersona(from: memories, current: persona)
            store.savePersona(persona)

            if newItem.pickup != nil && settings.autoStartLiveActivityForCodes {
                LiveActivityManager.shared.startOrUpdate(for: newItem)
            }

            let badge = newItem.sourceMeta?.isFullContentFetched == true ? "已抓全文" : newItem.engineUsed.badgeTitle
            showToast("闪记成功 · \(badge)")
            return newItem
        } catch {
            lastErrorMessage = error.localizedDescription
            return nil
        }
    }

    func importBillCSV(_ csvText: String) {
        let billColID = collections.first { $0.linkedCategories.contains(.bill) }?.id
        let imported = BillStatementImporter.importCSV(csvText, billCollectionID: billColID)
        guard !imported.items.isEmpty else {
            lastErrorMessage = "未识别到有效的微信/支付宝账单 CSV 行，请确认包含「交易时间、交易对方、金额」表头。"
            return
        }
        var current = store.loadMemories()
        current.insert(contentsOf: imported.items, at: 0)
        store.saveMemories(current)
        memories = store.loadMemories()
        persona = PersonaEngine.rebuildPersona(from: memories, current: persona)
        store.savePersona(persona)
        showToast("已导入 \(imported.items.count) 笔「\(imported.detectedPlatform)」账单")
    }

    func importSampleBillCSV() {
        importBillCSV(BillStatementImporter.sampleWeChatAlipayCSV)
    }

    // MARK: - 记忆编辑与联动

    func deleteMemory(_ item: MemoryItem) {
        if item.pickup != nil {
            LiveActivityManager.shared.end(memoryID: item.id)
        }
        store.deleteMemory(id: item.id)
        memories = store.loadMemories()
        if activeMemoryDetail?.id == item.id {
            activeMemoryDetail = nil
        }
        showToast("已删除该记忆")
    }

    func togglePickupCompleted(_ item: MemoryItem) {
        guard var updated = memories.first(where: { $0.id == item.id }),
              var pickup = updated.pickup else { return }
        pickup.isCompleted.toggle()
        updated.pickup = pickup
        store.updateMemory(updated)
        memories = store.loadMemories()
        if pickup.isCompleted {
            LiveActivityManager.shared.end(memoryID: updated.id)
            showToast("已标记领取，并从灵动岛收起")
        } else {
            LiveActivityManager.shared.startOrUpdate(for: updated)
            showToast("已恢复待领取状态")
        }
    }

    func toggleTodo(_ item: MemoryItem, todoID: UUID) {
        guard var updated = memories.first(where: { $0.id == item.id }),
              let idx = updated.todos.firstIndex(where: { $0.id == todoID }) else { return }
        updated.todos[idx].isDone.toggle()
        store.updateMemory(updated)
        memories = store.loadMemories()
    }

    func assignCollection(_ collectionID: UUID?, to item: MemoryItem) {
        guard var updated = memories.first(where: { $0.id == item.id }) else { return }
        updated.collectionID = collectionID
        store.updateMemory(updated)
        memories = store.loadMemories()
        showToast("已更新所属合集")
    }

    func syncScheduleToCalendar(_ item: MemoryItem) async {
        guard var updated = memories.first(where: { $0.id == item.id }),
              var schedule = updated.schedule else { return }
        do {
            try await SystemIntegrationService.shared.addCalendarEvent(from: schedule)
            schedule.syncedToCalendar = true
            updated.schedule = schedule
            store.updateMemory(updated)
            memories = store.loadMemories()
            showToast("已写入 iOS 系统日历")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func syncScheduleToReminders(_ item: MemoryItem) async {
        guard var updated = memories.first(where: { $0.id == item.id }),
              var schedule = updated.schedule else { return }
        do {
            try await SystemIntegrationService.shared.addReminder(
                title: schedule.eventTitle,
                dueDate: schedule.startDate,
                notes: schedule.notes
            )
            schedule.syncedToReminders = true
            updated.schedule = schedule
            store.updateMemory(updated)
            memories = store.loadMemories()
            showToast("已写入系统提醒事项")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    func saveContactToAddressBook(_ item: MemoryItem) async {
        guard let contact = item.contact else { return }
        do {
            try await SystemIntegrationService.shared.saveContact(from: contact)
            showToast("已保存联系人「\(contact.name)」")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - 合集与 AI 精华总结

    func createCollection(name: String, icon: String, accentHex: String, description: String, keywords: [String]) {
        let col = MemoryCollection(
            name: name,
            icon: icon,
            accentHex: accentHex,
            description: description,
            autoMatchKeywords: keywords,
            isSystem: false
        )
        collections.append(col)
        store.saveCollections(collections)
        showToast("已新建合集「\(name)」")
    }

    func generateDigest(for collection: MemoryCollection) async {
        generatingDigestCollectionID = collection.id
        lastErrorMessage = nil
        defer { generatingDigestCollectionID = nil }

        let scoped = memories(in: collection)
        do {
            let markdown = try await AIEngineRouter.shared.generateCollectionDigest(
                for: collection,
                memories: scoped,
                overrideMode: settings.mode
            )
            if let idx = collections.firstIndex(where: { $0.id == collection.id }) {
                collections[idx].aiDigestMarkdown = markdown
                collections[idx].digestUpdatedAt = .now
                store.saveCollections(collections)
            }
            showToast("合集精华总结已更新")
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - 「问小布」记忆问答

    func sendQuestion(_ question: String, scopeCollectionID: UUID? = nil) async {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let userMsg = ChatMessage(role: .user, content: trimmed)
        chatMessages.append(userMsg)
        store.saveChatHistory(chatMessages)

        isAskingQuestion = true
        lastErrorMessage = nil
        defer { isAskingQuestion = false }

        let scope: [MemoryItem]
        if let colID = scopeCollectionID, let col = collection(for: colID) {
            scope = memories(in: col)
        } else {
            scope = memories
        }

        do {
            let result = try await AIEngineRouter.shared.answerQuestion(
                trimmed,
                scopeMemories: scope,
                persona: persona,
                history: chatMessages,
                overrideMode: settings.mode
            )
            let botMsg = ChatMessage(
                role: .assistant,
                content: result.answer,
                citations: result.citations,
                engineUsed: result.engineUsed
            )
            chatMessages.append(botMsg)
            store.saveChatHistory(chatMessages)
        } catch {
            lastErrorMessage = error.localizedDescription
            let errMsg = ChatMessage(
                role: .assistant,
                content: "抱歉，当前问答遇到问题：\(error.localizedDescription)",
                engineUsed: settings.mode
            )
            chatMessages.append(errMsg)
            store.saveChatHistory(chatMessages)
        }
    }

    func clearChatHistory() {
        chatMessages.removeAll()
        store.saveChatHistory([])
        showToast("已清空问答记录")
    }

    func resetDemoData() {
        store.resetToSampleData()
        reloadAll()
        showToast("已重置演示数据")
    }

    func exportJSONData() -> Data? {
        store.exportAllAsJSON()
    }

    func showToast(_ message: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            toastMessage = message
        }
        Task {
            try? await Task.sleep(for: .seconds(2.2))
            if toastMessage == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    toastMessage = nil
                }
            }
        }
    }
}

enum CaptureInputTab: String, CaseIterable, Identifiable {
    case quick = "文字/场景"
    case screenshot = "截图识别"
    case voice = "随口记"
    case video = "视频链接"

    var id: String { rawValue }
}
