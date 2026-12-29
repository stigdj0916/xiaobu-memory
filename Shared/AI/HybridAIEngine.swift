import Foundation

/// 方法三：端云协同引擎（默认推荐）
/// 流水线：端侧 Vision OCR 秒级提取 → PrivacyRedactor 端侧隐私脱敏 → 云端大模型深度摘要与归类。
/// 若未配置 API Key 或处于离线网络环境，自动无缝降级返回纯端侧分析结果。
public final class HybridAIEngine: MemoryAIEngine, @unchecked Sendable {
    public let mode: AIEngineMode = .hybrid

    private let onDevice: OnDeviceAIEngine
    private let cloud: CloudMultimodalAIEngine
    private let settingsProvider: () -> AIEngineSettings

    public init(
        onDevice: OnDeviceAIEngine = OnDeviceAIEngine(),
        cloud: CloudMultimodalAIEngine = CloudMultimodalAIEngine(),
        settingsProvider: @escaping () -> AIEngineSettings = { AppGroupStore.shared.loadSettings() }
    ) {
        self.onDevice = onDevice
        self.cloud = cloud
        self.settingsProvider = settingsProvider
    }

    public func analyzeCapture(
        _ input: MemoryCaptureInput,
        collections: [MemoryCollection]
    ) async throws -> MemoryAnalysisOutput {
        let settings = settingsProvider()

        // 第一步：端侧 Vision OCR 与快速结构化提取
        var localResult = try await onDevice.analyzeCapture(input, collections: collections)

        // 第二步：若启用端侧脱敏，将敏感信息（身份证/银行卡/手机号/验证码）脱敏后再发往云端
        let sanitizedText: String
        let wasRedacted: Bool
        let redactedLabels: [String]
        if settings.enablePrivacyRedactionInHybrid {
            let redaction = PrivacyRedactor.redact(localResult.rawContent)
            sanitizedText = redaction.sanitizedText
            wasRedacted = redaction.wasRedacted
            redactedLabels = redaction.redactedTypes
        } else {
            sanitizedText = localResult.rawContent
            wasRedacted = false
            redactedLabels = []
        }

        // 第三步：若无云端 API Key，无缝回退端侧结果
        guard KeychainService.shared.hasAPIKey(for: settings.cloudPreset) else {
            localResult.engineUsed = .hybrid
            localResult.wasPrivacyRedacted = wasRedacted
            localResult.pipelineNote = wasRedacted
                ? "端侧提取 + 脱敏(\(redactedLabels.joined(separator: "、")))（未配置云端 Key，已自动使用端侧引擎完成）"
                : "端侧 Vision OCR 完成（未配置云端 Key，已无缝降级至本地引擎）"
            return localResult
        }

        // 第四步：把脱敏后的纯文本 OCR 内容交给云端模型（兼容 DeepSeek 等纯文本高性价比大模型）
        let cloudTextInput = MemoryCaptureInput(
            text: sanitizedText,
            primaryImageData: nil,
            additionalImages: [],
            sourceApp: input.sourceApp,
            sourceURL: input.sourceURL,
            hintCategory: localResult.category
        )

        do {
            var cloudResult = try await cloud.analyzeCapture(cloudTextInput, collections: collections)
            // 融合端侧精准提取的关键码号/金额，避免云端幻觉覆盖
            cloudResult.engineUsed = .hybrid
            cloudResult.wasPrivacyRedacted = wasRedacted
            cloudResult.rawContent = localResult.rawContent
            cloudResult.resolvedSourceURL = localResult.resolvedSourceURL ?? cloudResult.resolvedSourceURL
            cloudResult.downloadedImages = localResult.downloadedImages
            cloudResult.sourceMeta = localResult.sourceMeta ?? cloudResult.sourceMeta
            if cloudResult.pickup == nil { cloudResult.pickup = localResult.pickup }
            if cloudResult.bill == nil { cloudResult.bill = localResult.bill }
            if cloudResult.schedule == nil { cloudResult.schedule = localResult.schedule }
            if cloudResult.contact == nil { cloudResult.contact = localResult.contact }
            if cloudResult.video == nil { cloudResult.video = localResult.video }
            if cloudResult.place == nil { cloudResult.place = localResult.place }
            if cloudResult.product == nil { cloudResult.product = localResult.product }
            if cloudResult.todos.isEmpty { cloudResult.todos = localResult.todos }

            let privacyTag = wasRedacted ? "脱敏(\(redactedLabels.joined(separator: "、"))) → " : ""
            cloudResult.pipelineNote = "端侧 OCR/回源抓取 → \(privacyTag)\(settings.cloudPreset.displayName) 深度摘要"
            return cloudResult
        } catch {
            // 网络异常时无感回退至端侧结果，保证闪记永不失败
            localResult.engineUsed = .hybrid
            localResult.wasPrivacyRedacted = wasRedacted
            localResult.pipelineNote = "端侧提取完成（云端暂不可达，已自动回退端侧结果）"
            return localResult
        }
    }

    public func answerQuestion(
        _ question: String,
        scopeMemories: [MemoryItem],
        persona: PersonaProfile,
        history: [ChatMessage]
    ) async throws -> (answer: String, citations: [MemoryCitation], engineUsed: AIEngineMode) {
        let settings = settingsProvider()
        guard KeychainService.shared.hasAPIKey(for: settings.cloudPreset) else {
            let local = try await onDevice.answerQuestion(question, scopeMemories: scopeMemories, persona: persona, history: history)
            return (local.answer, local.citations, .hybrid)
        }

        // 对送入云端的记忆上下文执行隐私脱敏
        let safeMemories: [MemoryItem]
        if settings.enablePrivacyRedactionInHybrid {
            safeMemories = scopeMemories.map { item in
                var copy = item
                copy.rawContent = PrivacyRedactor.redact(item.rawContent).sanitizedText
                copy.summary = PrivacyRedactor.redact(item.summary).sanitizedText
                return copy
            }
        } else {
            safeMemories = scopeMemories
        }

        do {
            let result = try await cloud.answerQuestion(question, scopeMemories: safeMemories, persona: persona, history: history)
            return (result.answer, result.citations, .hybrid)
        } catch {
            let local = try await onDevice.answerQuestion(question, scopeMemories: scopeMemories, persona: persona, history: history)
            return (local.answer, local.citations, .hybrid)
        }
    }

    public func generateCollectionDigest(
        for collection: MemoryCollection,
        memories: [MemoryItem]
    ) async throws -> String {
        let settings = settingsProvider()
        guard KeychainService.shared.hasAPIKey(for: settings.cloudPreset) else {
            return try await onDevice.generateCollectionDigest(for: collection, memories: memories)
        }

        do {
            return try await cloud.generateCollectionDigest(for: collection, memories: memories)
        } catch {
            return try await onDevice.generateCollectionDigest(for: collection, memories: memories)
        }
    }
}
