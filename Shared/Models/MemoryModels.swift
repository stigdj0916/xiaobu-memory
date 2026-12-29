import Foundation

// MARK: - 记忆分类

public enum MemoryCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case article
    case pickup
    case bill
    case schedule
    case video
    case voice
    case contact
    case place
    case product

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .article: return "图文攻略"
        case .pickup: return "取餐取件"
        case .bill: return "账单消费"
        case .schedule: return "日程待办"
        case .video: return "视频摘要"
        case .voice: return "随口记"
        case .contact: return "联系人"
        case .place: return "探店地点"
        case .product: return "商品好物"
        }
    }

    public var shortTitle: String {
        switch self {
        case .article: return "图文"
        case .pickup: return "码号"
        case .bill: return "账单"
        case .schedule: return "日程"
        case .video: return "视频"
        case .voice: return "随口"
        case .contact: return "名片"
        case .place: return "探店"
        case .product: return "好物"
        }
    }

    public var systemImage: String {
        switch self {
        case .article: return "doc.richtext.fill"
        case .pickup: return "shippingbox.fill"
        case .bill: return "yensign.circle.fill"
        case .schedule: return "calendar.badge.clock"
        case .video: return "play.rectangle.fill"
        case .voice: return "waveform.circle.fill"
        case .contact: return "person.crop.rectangle.fill"
        case .place: return "mappin.and.ellipse"
        case .product: return "bag.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .article: return "#3B82F6"
        case .pickup: return "#F59E0B"
        case .bill: return "#10B981"
        case .schedule: return "#8B5CF6"
        case .video: return "#EF4444"
        case .voice: return "#06B6D4"
        case .contact: return "#EC4899"
        case .place: return "#F97316"
        case .product: return "#E11D48"
        }
    }
}

// MARK: - 三种可切换 AI 引擎模式

public enum AIEngineMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case hybrid
    case cloudMultimodal
    case onDeviceOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hybrid: return "端云协同"
        case .cloudMultimodal: return "纯云端多模态"
        case .onDeviceOnly: return "纯端侧离线"
        }
    }

    public var badgeTitle: String {
        switch self {
        case .hybrid: return "端云协同"
        case .cloudMultimodal: return "云端多模态"
        case .onDeviceOnly: return "纯端侧"
        }
    }

    public var subtitle: String {
        switch self {
        case .hybrid:
            return "端侧 Vision OCR 秒级提取 + 隐私脱敏后调用云端深度摘要（离线自动回退端侧）"
        case .cloudMultimodal:
            return "直传截图与文本给多模态大模型端到端理解、精细归类与深度合集问答"
        case .onDeviceOnly:
            return "100% 离线本地运行，阻断一切外部 AI 网络请求，极致隐私保护"
        }
    }

    public var privacyLevel: String {
        switch self {
        case .hybrid: return "高隐私（端侧脱敏）"
        case .cloudMultimodal: return "依赖云端服务商协议"
        case .onDeviceOnly: return "极致隐私（数据不出机）"
        }
    }

    public var systemImage: String {
        switch self {
        case .hybrid: return "cpu.fill"
        case .cloudMultimodal: return "cloud.fill"
        case .onDeviceOnly: return "lock.shield.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .hybrid: return "#6366F1"
        case .cloudMultimodal: return "#0EA5E9"
        case .onDeviceOnly: return "#10B981"
        }
    }
}

// MARK: - 云端 OpenAI 兼容服务预设

public enum CloudProviderPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case deepseek
    case openai
    case gemini
    case qwenVL
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI GPT-4o"
        case .gemini: return "Google Gemini"
        case .qwenVL: return "通义千问 Qwen-VL"
        case .custom: return "自定义兼容接口"
        }
    }

    public var defaultBaseURL: String {
        switch self {
        case .deepseek: return "https://api.deepseek.com/v1"
        case .openai: return "https://api.openai.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta/openai"
        case .qwenVL: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .custom: return "https://api.openai.com/v1"
        }
    }

    public var defaultModelName: String {
        switch self {
        case .deepseek: return "deepseek-chat"
        case .openai: return "gpt-4o"
        case .gemini: return "gemini-2.5-flash"
        case .qwenVL: return "qwen-vl-max"
        case .custom: return "gpt-4o-mini"
        }
    }

    public var supportsVisionImages: Bool {
        switch self {
        case .deepseek: return false
        case .openai, .gemini, .qwenVL, .custom: return true
        }
    }

    public var hint: String {
        switch self {
        case .deepseek:
            return "文本推理性价比极高；搭配「端云协同」模式可由端侧 Vision OCR 提取截图文字后交由 DeepSeek 深度摘要。"
        case .openai:
            return "原生多模态视觉理解与结构化 JSON 输出表现稳定。"
        case .gemini:
            return "通过 OpenAI 兼容端点高速处理图文、长视频章节摘要与合集问答。"
        case .qwenVL:
            return "对中文小红书截图、小票账单、取餐码排版识别尤为精准。"
        case .custom:
            return "支持任何兼容 /chat/completions 的私有部署或聚合网关（如 Ollama / vLLM / OneAPI）。"
        }
    }
}

// MARK: - 结构化附属载荷

public enum PickupKind: String, Codable, Hashable, Sendable {
    case meal
    case parcel

    public var title: String {
        switch self {
        case .meal: return "取餐码"
        case .parcel: return "取件码"
        }
    }

    public var systemImage: String {
        switch self {
        case .meal: return "cup.and.saucer.fill"
        case .parcel: return "shippingbox.fill"
        }
    }
}

public struct PickupCodePayload: Codable, Hashable, Sendable {
    public var code: String
    public var kind: PickupKind
    public var merchantOrStation: String
    public var addressOrLocker: String?
    public var isCompleted: Bool

    public init(
        code: String,
        kind: PickupKind,
        merchantOrStation: String,
        addressOrLocker: String? = nil,
        isCompleted: Bool = false
    ) {
        self.code = code
        self.kind = kind
        self.merchantOrStation = merchantOrStation
        self.addressOrLocker = addressOrLocker
        self.isCompleted = isCompleted
    }
}

public struct BillPayload: Codable, Hashable, Sendable {
    public var amount: Double
    public var currency: String
    public var merchant: String
    public var expenseCategory: String
    public var transactionDate: Date

    public init(
        amount: Double,
        currency: String = "CNY",
        merchant: String,
        expenseCategory: String,
        transactionDate: Date = .now
    ) {
        self.amount = amount
        self.currency = currency
        self.merchant = merchant
        self.expenseCategory = expenseCategory
        self.transactionDate = transactionDate
    }

    public var formattedAmount: String {
        let symbol = currency == "USD" ? "$" : "¥"
        return String(format: "%@%.2f", symbol, amount)
    }
}

public struct SchedulePayload: Codable, Hashable, Sendable {
    public var eventTitle: String
    public var startDate: Date
    public var endDate: Date?
    public var location: String?
    public var notes: String?
    public var syncedToCalendar: Bool
    public var syncedToReminders: Bool

    public init(
        eventTitle: String,
        startDate: Date,
        endDate: Date? = nil,
        location: String? = nil,
        notes: String? = nil,
        syncedToCalendar: Bool = false,
        syncedToReminders: Bool = false
    ) {
        self.eventTitle = eventTitle
        self.startDate = startDate
        self.endDate = endDate
        self.location = location
        self.notes = notes
        self.syncedToCalendar = syncedToCalendar
        self.syncedToReminders = syncedToReminders
    }
}

public struct VideoChapter: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var timestamp: String
    public var seconds: Int?
    public var heading: String
    public var summary: String

    public init(
        id: UUID = UUID(),
        timestamp: String,
        seconds: Int? = nil,
        heading: String,
        summary: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.seconds = seconds
        self.heading = heading
        self.summary = summary
    }
}

public struct VideoSummaryPayload: Codable, Hashable, Sendable {
    public var platform: String
    public var durationText: String?
    public var author: String?
    public var fullTranscript: String?
    public var bvid: String?
    public var chapters: [VideoChapter]

    public init(
        platform: String,
        durationText: String? = nil,
        author: String? = nil,
        fullTranscript: String? = nil,
        bvid: String? = nil,
        chapters: [VideoChapter]
    ) {
        self.platform = platform
        self.durationText = durationText
        self.author = author
        self.fullTranscript = fullTranscript
        self.bvid = bvid
        self.chapters = chapters
    }
}

public struct PlaceOrDealPayload: Codable, Hashable, Sendable {
    public var shopName: String
    public var platformName: String
    public var rating: Double?
    public var priceText: String?
    public var address: String?
    public var businessHours: String?
    public var phoneNumber: String?
    public var categoryOrCuisine: String?
    public var highlights: [String]

    public init(
        shopName: String,
        platformName: String,
        rating: Double? = nil,
        priceText: String? = nil,
        address: String? = nil,
        businessHours: String? = nil,
        phoneNumber: String? = nil,
        categoryOrCuisine: String? = nil,
        highlights: [String] = []
    ) {
        self.shopName = shopName
        self.platformName = platformName
        self.rating = rating
        self.priceText = priceText
        self.address = address
        self.businessHours = businessHours
        self.phoneNumber = phoneNumber
        self.categoryOrCuisine = categoryOrCuisine
        self.highlights = highlights
    }
}

public struct ProductPayload: Codable, Hashable, Sendable {
    public var productName: String
    public var priceText: String?
    public var shopName: String?
    public var platformName: String
    public var specsOrPromo: String?

    public init(
        productName: String,
        priceText: String? = nil,
        shopName: String? = nil,
        platformName: String,
        specsOrPromo: String? = nil
    ) {
        self.productName = productName
        self.priceText = priceText
        self.shopName = shopName
        self.platformName = platformName
        self.specsOrPromo = specsOrPromo
    }
}

public struct SourceFetchMetadata: Codable, Hashable, Sendable {
    public var platformRaw: String?
    public var authorName: String?
    public var isFullContentFetched: Bool
    public var fetchedImageCount: Int
    public var fetchMethodDescription: String
    public var deepLinkURL: String?

    public init(
        platformRaw: String? = nil,
        authorName: String? = nil,
        isFullContentFetched: Bool = false,
        fetchedImageCount: Int = 0,
        fetchMethodDescription: String,
        deepLinkURL: String? = nil
    ) {
        self.platformRaw = platformRaw
        self.authorName = authorName
        self.isFullContentFetched = isFullContentFetched
        self.fetchedImageCount = fetchedImageCount
        self.fetchMethodDescription = fetchMethodDescription
        self.deepLinkURL = deepLinkURL
    }
}

public struct ContactPayload: Codable, Hashable, Sendable {
    public var name: String
    public var phone: String?
    public var email: String?
    public var organization: String?

    public init(name: String, phone: String? = nil, email: String? = nil, organization: String? = nil) {
        self.name = name
        self.phone = phone
        self.email = email
        self.organization = organization
    }
}

public struct TodoCheckItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var text: String
    public var isDone: Bool

    public init(id: UUID = UUID(), text: String, isDone: Bool = false) {
        self.id = id
        self.text = text
        self.isDone = isDone
    }
}

// MARK: - 核心记忆条目

public struct MemoryItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var summary: String
    public var rawContent: String
    public var markdownPoints: [String]
    public var category: MemoryCategory
    public var tags: [String]
    public var collectionID: UUID?
    public var sourceApp: String
    public var sourceURL: String?
    public var imageFilenames: [String]
    public var createdAt: Date
    public var engineUsed: AIEngineMode
    public var wasPrivacyRedacted: Bool
    public var processingPipelineNote: String?

    public var pickup: PickupCodePayload?
    public var bill: BillPayload?
    public var schedule: SchedulePayload?
    public var video: VideoSummaryPayload?
    public var contact: ContactPayload?
    public var place: PlaceOrDealPayload?
    public var product: ProductPayload?
    public var sourceMeta: SourceFetchMetadata?
    public var todos: [TodoCheckItem]

    public init(
        id: UUID = UUID(),
        title: String,
        summary: String,
        rawContent: String,
        markdownPoints: [String] = [],
        category: MemoryCategory,
        tags: [String] = [],
        collectionID: UUID? = nil,
        sourceApp: String = "一键闪记",
        sourceURL: String? = nil,
        imageFilenames: [String] = [],
        createdAt: Date = .now,
        engineUsed: AIEngineMode = .hybrid,
        wasPrivacyRedacted: Bool = false,
        processingPipelineNote: String? = nil,
        pickup: PickupCodePayload? = nil,
        bill: BillPayload? = nil,
        schedule: SchedulePayload? = nil,
        video: VideoSummaryPayload? = nil,
        contact: ContactPayload? = nil,
        place: PlaceOrDealPayload? = nil,
        product: ProductPayload? = nil,
        sourceMeta: SourceFetchMetadata? = nil,
        todos: [TodoCheckItem] = []
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.rawContent = rawContent
        self.markdownPoints = markdownPoints
        self.category = category
        self.tags = tags
        self.collectionID = collectionID
        self.sourceApp = sourceApp
        self.sourceURL = sourceURL
        self.imageFilenames = imageFilenames
        self.createdAt = createdAt
        self.engineUsed = engineUsed
        self.wasPrivacyRedacted = wasPrivacyRedacted
        self.processingPipelineNote = processingPipelineNote
        self.pickup = pickup
        self.bill = bill
        self.schedule = schedule
        self.video = video
        self.contact = contact
        self.place = place
        self.product = product
        self.sourceMeta = sourceMeta
        self.todos = todos
    }
}

// MARK: - 智能记忆合集

public struct MemoryCollection: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var icon: String
    public var accentHex: String
    public var description: String
    public var autoMatchKeywords: [String]
    public var linkedCategories: [MemoryCategory]
    public var aiDigestMarkdown: String?
    public var digestUpdatedAt: Date?
    public var isSystem: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String,
        accentHex: String,
        description: String,
        autoMatchKeywords: [String] = [],
        linkedCategories: [MemoryCategory] = [],
        aiDigestMarkdown: String? = nil,
        digestUpdatedAt: Date? = nil,
        isSystem: Bool = false
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.accentHex = accentHex
        self.description = description
        self.autoMatchKeywords = autoMatchKeywords
        self.linkedCategories = linkedCategories
        self.aiDigestMarkdown = aiDigestMarkdown
        self.digestUpdatedAt = digestUpdatedAt
        self.isSystem = isSystem
    }
}

// MARK: - Persona X 用户记忆画像与问答

public struct PersonaProfile: Codable, Hashable, Sendable {
    public var traits: [String]
    public var favoriteTopics: [String]
    public var spendingMonthlyBudget: Double
    public var lastUpdated: Date

    public init(
        traits: [String] = ["喜欢高效率碎片整理", "注重端侧隐私", "关注旅行攻略与 AI 科技"],
        favoriteTopics: [String] = ["杭州旅行", "咖啡茶饮", "AI效率"],
        spendingMonthlyBudget: Double = 3000,
        lastUpdated: Date = .now
    ) {
        self.traits = traits
        self.favoriteTopics = favoriteTopics
        self.spendingMonthlyBudget = spendingMonthlyBudget
        self.lastUpdated = lastUpdated
    }
}

public struct MemoryCitation: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var memoryID: UUID
    public var title: String
    public var category: MemoryCategory
    public var snippet: String

    public init(
        id: UUID = UUID(),
        memoryID: UUID,
        title: String,
        category: MemoryCategory,
        snippet: String
    ) {
        self.id = id
        self.memoryID = memoryID
        self.title = title
        self.category = category
        self.snippet = snippet
    }
}

public struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    public enum Role: String, Codable, Sendable {
        case user
        case assistant
    }

    public var id: UUID
    public var role: Role
    public var content: String
    public var citations: [MemoryCitation]
    public var engineUsed: AIEngineMode?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        role: Role,
        content: String,
        citations: [MemoryCitation] = [],
        engineUsed: AIEngineMode? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.citations = citations
        self.engineUsed = engineUsed
        self.createdAt = createdAt
    }
}

// MARK: - 首页「小布建议」卡片

public struct SuggestionCard: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case pickupActive
        case upcomingSchedule
        case spendingInsight
        case collectionDigest
    }

    public var id: UUID
    public var kind: Kind
    public var title: String
    public var subtitle: String
    public var badge: String
    public var icon: String
    public var accentHex: String
    public var targetMemoryID: UUID?
    public var targetCollectionID: UUID?

    public init(
        id: UUID = UUID(),
        kind: Kind,
        title: String,
        subtitle: String,
        badge: String,
        icon: String,
        accentHex: String,
        targetMemoryID: UUID? = nil,
        targetCollectionID: UUID? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.icon = icon
        self.accentHex = accentHex
        self.targetMemoryID = targetMemoryID
        self.targetCollectionID = targetCollectionID
    }
}
