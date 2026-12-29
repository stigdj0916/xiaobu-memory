import Foundation

// MARK: - AI 引擎配置（持久化于 AppGroupStore，三端共享）

public struct AIEngineSettings: Codable, Hashable, Sendable {
    public var mode: AIEngineMode
    public var cloudPreset: CloudProviderPreset
    public var baseURL: String
    public var modelName: String
    public var enablePrivacyRedactionInHybrid: Bool
    public var autoStartLiveActivityForCodes: Bool
    public var allowSourceLinkDeepFetch: Bool
    public var customMediaParserEndpoint: String

    public init(
        mode: AIEngineMode = .hybrid,
        cloudPreset: CloudProviderPreset = .deepseek,
        baseURL: String = CloudProviderPreset.deepseek.defaultBaseURL,
        modelName: String = CloudProviderPreset.deepseek.defaultModelName,
        enablePrivacyRedactionInHybrid: Bool = true,
        autoStartLiveActivityForCodes: Bool = true,
        allowSourceLinkDeepFetch: Bool = true,
        customMediaParserEndpoint: String = ""
    ) {
        self.mode = mode
        self.cloudPreset = cloudPreset
        self.baseURL = baseURL
        self.modelName = modelName
        self.enablePrivacyRedactionInHybrid = enablePrivacyRedactionInHybrid
        self.autoStartLiveActivityForCodes = autoStartLiveActivityForCodes
        self.allowSourceLinkDeepFetch = allowSourceLinkDeepFetch
        self.customMediaParserEndpoint = customMediaParserEndpoint
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.mode = try c.decodeIfPresent(AIEngineMode.self, forKey: .mode) ?? .hybrid
        self.cloudPreset = try c.decodeIfPresent(CloudProviderPreset.self, forKey: .cloudPreset) ?? .deepseek
        self.baseURL = try c.decodeIfPresent(String.self, forKey: .baseURL) ?? CloudProviderPreset.deepseek.defaultBaseURL
        self.modelName = try c.decodeIfPresent(String.self, forKey: .modelName) ?? CloudProviderPreset.deepseek.defaultModelName
        self.enablePrivacyRedactionInHybrid = try c.decodeIfPresent(Bool.self, forKey: .enablePrivacyRedactionInHybrid) ?? true
        self.autoStartLiveActivityForCodes = try c.decodeIfPresent(Bool.self, forKey: .autoStartLiveActivityForCodes) ?? true
        self.allowSourceLinkDeepFetch = try c.decodeIfPresent(Bool.self, forKey: .allowSourceLinkDeepFetch) ?? true
        self.customMediaParserEndpoint = try c.decodeIfPresent(String.self, forKey: .customMediaParserEndpoint) ?? ""
    }

    public mutating func applyPreset(_ preset: CloudProviderPreset) {
        self.cloudPreset = preset
        if preset != .custom {
            self.baseURL = preset.defaultBaseURL
            self.modelName = preset.defaultModelName
        }
    }
}

// MARK: - 闪记输入与解析输出

public struct MemoryCaptureInput: Sendable {
    public var text: String
    public var primaryImageData: Data?
    public var additionalImages: [Data]
    public var mediaFileURL: URL?
    public var sourceApp: String
    public var sourceURL: String?
    public var hintCategory: MemoryCategory?

    public init(
        text: String = "",
        primaryImageData: Data? = nil,
        additionalImages: [Data] = [],
        mediaFileURL: URL? = nil,
        sourceApp: String = "一键闪记",
        sourceURL: String? = nil,
        hintCategory: MemoryCategory? = nil
    ) {
        self.text = text
        self.primaryImageData = primaryImageData
        self.additionalImages = additionalImages
        self.mediaFileURL = mediaFileURL
        self.sourceApp = sourceApp
        self.sourceURL = sourceURL
        self.hintCategory = hintCategory
    }

    public var allImages: [Data] {
        var result: [Data] = []
        if let primaryImageData {
            result.append(primaryImageData)
        }
        result.append(contentsOf: additionalImages)
        return result
    }
}

public struct MemoryAnalysisOutput: Sendable {
    public var title: String
    public var summary: String
    public var rawContent: String
    public var markdownPoints: [String]
    public var category: MemoryCategory
    public var tags: [String]
    public var suggestedCollectionID: UUID?
    public var suggestedCollectionName: String?
    public var engineUsed: AIEngineMode
    public var wasPrivacyRedacted: Bool
    public var pipelineNote: String
    public var resolvedSourceURL: String?

    public var pickup: PickupCodePayload?
    public var bill: BillPayload?
    public var schedule: SchedulePayload?
    public var video: VideoSummaryPayload?
    public var contact: ContactPayload?
    public var place: PlaceOrDealPayload?
    public var product: ProductPayload?
    public var sourceMeta: SourceFetchMetadata?
    public var downloadedImages: [Data]
    public var todos: [TodoCheckItem]

    public init(
        title: String,
        summary: String,
        rawContent: String,
        markdownPoints: [String] = [],
        category: MemoryCategory,
        tags: [String] = [],
        suggestedCollectionID: UUID? = nil,
        suggestedCollectionName: String? = nil,
        engineUsed: AIEngineMode,
        wasPrivacyRedacted: Bool = false,
        pipelineNote: String = "",
        resolvedSourceURL: String? = nil,
        pickup: PickupCodePayload? = nil,
        bill: BillPayload? = nil,
        schedule: SchedulePayload? = nil,
        video: VideoSummaryPayload? = nil,
        contact: ContactPayload? = nil,
        place: PlaceOrDealPayload? = nil,
        product: ProductPayload? = nil,
        sourceMeta: SourceFetchMetadata? = nil,
        downloadedImages: [Data] = [],
        todos: [TodoCheckItem] = []
    ) {
        self.title = title
        self.summary = summary
        self.rawContent = rawContent
        self.markdownPoints = markdownPoints
        self.category = category
        self.tags = tags
        self.suggestedCollectionID = suggestedCollectionID
        self.suggestedCollectionName = suggestedCollectionName
        self.engineUsed = engineUsed
        self.wasPrivacyRedacted = wasPrivacyRedacted
        self.pipelineNote = pipelineNote
        self.resolvedSourceURL = resolvedSourceURL
        self.pickup = pickup
        self.bill = bill
        self.schedule = schedule
        self.video = video
        self.contact = contact
        self.place = place
        self.product = product
        self.sourceMeta = sourceMeta
        self.downloadedImages = downloadedImages
        self.todos = todos
    }
}

// MARK: - AI 引擎协议与错误

public protocol MemoryAIEngine: Sendable {
    var mode: AIEngineMode { get }

    func analyzeCapture(
        _ input: MemoryCaptureInput,
        collections: [MemoryCollection]
    ) async throws -> MemoryAnalysisOutput

    func answerQuestion(
        _ question: String,
        scopeMemories: [MemoryItem],
        persona: PersonaProfile,
        history: [ChatMessage]
    ) async throws -> (answer: String, citations: [MemoryCitation], engineUsed: AIEngineMode)

    func generateCollectionDigest(
        for collection: MemoryCollection,
        memories: [MemoryItem]
    ) async throws -> String
}

public enum AIEngineError: LocalizedError {
    case missingAPIKey(CloudProviderPreset)
    case invalidEndpoint(String)
    case emptyInput
    case networkFailure(String)
    case invalidResponse(String)
    case apiError(Int, String)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey(let preset):
            return "尚未配置 \(preset.displayName) 的 API Key。请在「引擎与设置」中填入 Key，或切换为「端云协同 / 纯端侧离线」模式。"
        case .invalidEndpoint(let url):
            return "云端接口地址无效：\(url)"
        case .emptyInput:
            return "未检测到可识别的文字、图片或链接内容。"
        case .networkFailure(let message):
            return "云端请求失败：\(message)"
        case .invalidResponse(let detail):
            return "大模型返回格式异常：\(detail)"
        case .apiError(let status, let body):
            return "云端服务返回错误（HTTP \(status)）：\(body.prefix(180))"
        }
    }
}
