import Foundation

/// App Group 共享存储层（主 App、Share Extension、Widget Extension 三端共享）
/// 若在未配置签名的模拟器中 App Group 不可用，会自动优雅回退至沙盒 Documents 目录，确保开箱即运行。
public final class AppGroupStore: @unchecked Sendable {
    public static let appGroupID = "group.com.stigdj0916.xiaobumemory"
    public static let shared = AppGroupStore()

    private let lock = NSRecursiveLock()
    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public let containerURL: URL
    public let attachmentsURL: URL
    public let isUsingAppGroup: Bool

    private var memoriesURL: URL { containerURL.appendingPathComponent("memories.json") }
    private var collectionsURL: URL { containerURL.appendingPathComponent("collections.json") }
    private var chatHistoryURL: URL { containerURL.appendingPathComponent("chat_history.json") }
    private var personaURL: URL { containerURL.appendingPathComponent("persona.json") }
    private var settingsURL: URL { containerURL.appendingPathComponent("ai_settings.json") }
    private var seededFlagURL: URL { containerURL.appendingPathComponent(".seeded_v1") }

    private init() {
        if let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Self.appGroupID
        ) {
            self.containerURL = groupURL
            self.isUsingAppGroup = true
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.containerURL = docs.appendingPathComponent("XiaobuMemoryShared", isDirectory: true)
            self.isUsingAppGroup = false
        }

        self.attachmentsURL = containerURL.appendingPathComponent("Attachments", isDirectory: true)

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        ensureDirectories()
        seedIfNeeded()
    }

    private func ensureDirectories() {
        try? fileManager.createDirectory(at: containerURL, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: attachmentsURL, withIntermediateDirectories: true)
    }

    // MARK: - 记忆 CRUD

    public func loadMemories() -> [MemoryItem] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: memoriesURL),
              let items = try? decoder.decode([MemoryItem].self, from: data) else {
            return []
        }
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveMemories(_ items: [MemoryItem]) {
        lock.lock()
        defer { lock.unlock() }
        let sorted = items.sorted { $0.createdAt > $1.createdAt }
        writeAtomically(sorted, to: memoriesURL)
    }

    public func appendMemory(_ item: MemoryItem) {
        lock.lock()
        defer { lock.unlock() }
        var items = loadMemories()
        items.insert(item, at: 0)
        saveMemories(items)
    }

    public func updateMemory(_ item: MemoryItem) {
        lock.lock()
        defer { lock.unlock() }
        var items = loadMemories()
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index] = item
            saveMemories(items)
        }
    }

    public func deleteMemory(id: UUID) {
        lock.lock()
        defer { lock.unlock() }
        var items = loadMemories()
        if let target = items.first(where: { $0.id == id }) {
            for filename in target.imageFilenames {
                try? fileManager.removeItem(at: attachmentsURL.appendingPathComponent(filename))
            }
            items.removeAll { $0.id == id }
            saveMemories(items)
        }
    }

    // MARK: - 合集 CRUD

    public func loadCollections() -> [MemoryCollection] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: collectionsURL),
              let items = try? decoder.decode([MemoryCollection].self, from: data) else {
            return SampleDataSeeder.defaultCollections()
        }
        return items
    }

    public func saveCollections(_ collections: [MemoryCollection]) {
        lock.lock()
        defer { lock.unlock() }
        writeAtomically(collections, to: collectionsURL)
    }

    // MARK: - 问答历史

    public func loadChatHistory() -> [ChatMessage] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: chatHistoryURL),
              let messages = try? decoder.decode([ChatMessage].self, from: data) else {
            return []
        }
        return messages
    }

    public func saveChatHistory(_ messages: [ChatMessage]) {
        lock.lock()
        defer { lock.unlock() }
        writeAtomically(messages, to: chatHistoryURL)
    }

    // MARK: - Persona X 画像

    public func loadPersona() -> PersonaProfile {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: personaURL),
              let profile = try? decoder.decode(PersonaProfile.self, from: data) else {
            return PersonaProfile()
        }
        return profile
    }

    public func savePersona(_ persona: PersonaProfile) {
        lock.lock()
        defer { lock.unlock() }
        writeAtomically(persona, to: personaURL)
    }

    // MARK: - AI 引擎设置（三模式实时切换）

    public func loadSettings() -> AIEngineSettings {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: settingsURL),
              let settings = try? decoder.decode(AIEngineSettings.self, from: data) else {
            return AIEngineSettings()
        }
        return settings
    }

    public func saveSettings(_ settings: AIEngineSettings) {
        lock.lock()
        defer { lock.unlock() }
        writeAtomically(settings, to: settingsURL)
    }

    // MARK: - 图片附件存储

    public func saveImageData(_ data: Data, prefix: String = "flash") -> String? {
        ensureDirectories()
        let filename = "\(prefix)_\(UUID().uuidString.prefix(8)).jpg"
        let url = attachmentsURL.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return filename
        } catch {
            return nil
        }
    }

    public func loadImageData(filename: String) -> Data? {
        let url = attachmentsURL.appendingPathComponent(filename)
        return try? Data(contentsOf: url)
    }

    // MARK: - 导出与重置

    public func exportAllAsJSON() -> Data? {
        struct ExportBundle: Codable {
            let exportedAt: Date
            let memories: [MemoryItem]
            let collections: [MemoryCollection]
            let persona: PersonaProfile
        }
        let bundle = ExportBundle(
            exportedAt: .now,
            memories: loadMemories(),
            collections: loadCollections(),
            persona: loadPersona()
        )
        return try? encoder.encode(bundle)
    }

    public func resetToSampleData() {
        lock.lock()
        defer { lock.unlock() }
        let collections = SampleDataSeeder.defaultCollections()
        let memories = SampleDataSeeder.defaultMemories(collections: collections)
        saveCollections(collections)
        saveMemories(memories)
        saveChatHistory([])
        savePersona(PersonaProfile())
        try? "v1".data(using: .utf8)?.write(to: seededFlagURL, options: .atomic)
    }

    // MARK: - Private Helpers

    private func seedIfNeeded() {
        guard !fileManager.fileExists(atPath: seededFlagURL.path) else { return }
        if !fileManager.fileExists(atPath: memoriesURL.path) {
            resetToSampleData()
        } else {
            try? "v1".data(using: .utf8)?.write(to: seededFlagURL, options: .atomic)
        }
    }

    private func writeAtomically<T: Encodable>(_ value: T, to url: URL) {
        ensureDirectories()
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - 演示种子数据（首次启动即可完整体验所有功能）

public enum SampleDataSeeder {
    public static let travelCollectionID = UUID(uuidString: "11111111-1111-1111-1111-111111111101")!
    public static let billCollectionID = UUID(uuidString: "11111111-1111-1111-1111-111111111102")!
    public static let pickupCollectionID = UUID(uuidString: "11111111-1111-1111-1111-111111111103")!
    public static let learningCollectionID = UUID(uuidString: "11111111-1111-1111-1111-111111111104")!
    public static let voiceCollectionID = UUID(uuidString: "11111111-1111-1111-1111-111111111105")!

    public static func defaultCollections() -> [MemoryCollection] {
        [
            MemoryCollection(
                id: travelCollectionID,
                name: "杭州周末旅行攻略",
                icon: "airplane.departure",
                accentHex: "#3B82F6",
                description: "自动汇总旅行路线、景点避坑、网红餐厅与住宿笔记，支持一键生成专属行程攻略。",
                autoMatchKeywords: ["杭州", "西湖", "旅行", "攻略", "景点", "餐厅", "灵隐寺", "美食"],
                linkedCategories: [.article],
                aiDigestMarkdown: """
                ### 杭州 2 日精华行程（AI 汇总）
                - **Day 1 湖山经典线**：早起 7:30 逛断桥残雪与孤山（避开人潮）→ 中午知味观/新周记吃片儿川与东坡肉 → 下午苏堤漫步乘摇橹船至三潭印月 → 傍晚湖滨银泰看音乐喷泉。
                - **Day 2 禅意茶香线**：灵隐寺祈福 → 法喜寺拍红墙与素面 → 龙井村沿九溪十八涧徒步喝明前茶 → 傍晚河坊街周边买伴手礼。
                - **避坑提醒**：灵隐飞来峰需提前预约；西湖周末地铁 1 号线凤起路/龙翔桥站最便捷。
                """,
                digestUpdatedAt: .now.addingTimeInterval(-3600 * 6),
                isSystem: false
            ),
            MemoryCollection(
                id: billCollectionID,
                name: "专属账单合集",
                icon: "chart.bar.doc.horizontal.fill",
                accentHex: "#10B981",
                description: "自动聚合奶茶外卖、网购订单与纸质小票，实时呈现月度支出统计与消费趋势。",
                autoMatchKeywords: ["实付", "合计", "账单", "消费", "小票", "付款", "订单"],
                linkedCategories: [.bill],
                isSystem: true
            ),
            MemoryCollection(
                id: pickupCollectionID,
                name: "取餐码 · 取件码",
                icon: "shippingbox.fill",
                accentHex: "#F59E0B",
                description: "一键闪记奶茶咖啡取餐码与快递驿站取件码，自动登上灵动岛（流体云）常驻提醒。",
                autoMatchKeywords: ["取餐码", "取件码", "菜鸟", "丰巢", "驿站", "制作中", "请凭"],
                linkedCategories: [.pickup],
                isSystem: true
            ),
            MemoryCollection(
                id: learningCollectionID,
                name: "AI 知识与视频笔记",
                icon: "brain.head.profile",
                accentHex: "#EF4444",
                description: "收藏长视频章节摘要、深度技术文章与错题复盘，打造个人第二大脑。",
                autoMatchKeywords: ["AI", "模型", "Agent", "记忆", "SwiftUI", "论文", "教程", "视频"],
                linkedCategories: [.video],
                isSystem: false
            ),
            MemoryCollection(
                id: voiceCollectionID,
                name: "随口记 · 灵感待办",
                icon: "waveform",
                accentHex: "#06B6D4",
                description: "长按快捷入口随口录下的灵感碎碎念、会议纪要与临时待办清单。",
                autoMatchKeywords: ["灵感", "提醒", "待办", "想法", "记得"],
                linkedCategories: [.voice, .schedule],
                isSystem: true
            )
        ]
    }

    public static func defaultMemories(collections: [MemoryCollection]) -> [MemoryItem] {
        let now = Date()
        let cal = Calendar.current
        let tomorrow10 = cal.date(bySettingHour: 10, minute: 0, second: 0, of: now.addingTimeInterval(86400)) ?? now.addingTimeInterval(86400)

        return [
            MemoryItem(
                title: "霸王茶姬 · 取餐码 A-108",
                summary: "伯牙绝弦（大杯/微糖/去冰）制作中，预计 5 分钟后出杯，可点击上岛在灵动岛常驻。",
                rawContent: "霸王茶姬（科技园旗舰店）\n制作中 预计等待 5 分钟\n取餐码：A-108\n伯牙绝弦 x1 大杯 微糖 去冰\n实付：¥20.00",
                markdownPoints: [
                    "门店：科技园旗舰店",
                    "饮品：伯牙绝弦（大杯 / 微糖 / 去冰）",
                    "状态：制作中 · 预计 5 分钟"
                ],
                category: .pickup,
                tags: ["取餐码", "奶茶", "霸王茶姬"],
                collectionID: pickupCollectionID,
                sourceApp: "微信小程序",
                createdAt: now.addingTimeInterval(-60 * 12),
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: false,
                processingPipelineNote: "纯端侧 Vision OCR 秒级识别取餐号牌（0 网络请求）",
                pickup: PickupCodePayload(
                    code: "A-108",
                    kind: .meal,
                    merchantOrStation: "霸王茶姬 · 科技园店",
                    addressOrLocker: "制作中 · 预计5分钟出杯",
                    isCompleted: false
                )
            ),
            MemoryItem(
                title: "菜鸟驿站 · 取件码 3-2-5018",
                summary: "顺丰包裹已投递至星海花园 3 栋菜鸟驿站，请凭取件码 3-2-5018 于 22:00 前领取。",
                rawContent: "【菜鸟驿站】您的包裹已到达星海花园3栋店，请凭取件码 3-2-5018 在22:00前取件，如有疑问联系138****6214。",
                markdownPoints: [
                    "驿站：星海花园 3 栋菜鸟驿站",
                    "取件码：3-2-5018（3号货架2层）",
                    "营业时间：08:30 - 22:00"
                ],
                category: .pickup,
                tags: ["取件码", "快递", "菜鸟驿站"],
                collectionID: pickupCollectionID,
                sourceApp: "短信截图",
                createdAt: now.addingTimeInterval(-60 * 55),
                engineUsed: .hybrid,
                wasPrivacyRedacted: true,
                processingPipelineNote: "端侧 Vision 提取 → 手机号脱敏 → 智能归入「取餐码 · 取件码」",
                pickup: PickupCodePayload(
                    code: "3-2-5018",
                    kind: .parcel,
                    merchantOrStation: "菜鸟驿站 · 星海花园3栋",
                    addressOrLocker: "3号货架 2层 · 22:00前取件",
                    isCompleted: false
                )
            ),
            MemoryItem(
                title: "产品周会 & 设计评审日程",
                summary: "明天上午 10:00 与林晨在 3 号会议室评审 iOS 版小布记忆交互稿，需提前同步灵动岛视觉方案。",
                rawContent: "林晨：明天（周二）上午 10:00 在 3 号会议室过一下 iOS 版小布记忆交互稿，你记得把灵动岛流体云和三引擎切换的原型带上。",
                markdownPoints: [
                    "时间：明天 10:00 - 11:00",
                    "地点：3 号会议室",
                    "准备材料：灵动岛视觉方案、AI 三引擎切换交互稿"
                ],
                category: .schedule,
                tags: ["会议", "日程", "产品评审"],
                collectionID: voiceCollectionID,
                sourceApp: "微信聊天",
                createdAt: now.addingTimeInterval(-3600 * 3),
                engineUsed: .hybrid,
                wasPrivacyRedacted: false,
                processingPipelineNote: "端侧 NSDataDetector 日期提取 + 云端结构化摘要",
                schedule: SchedulePayload(
                    eventTitle: "iOS 版小布记忆交互评审",
                    startDate: tomorrow10,
                    endDate: tomorrow10.addingTimeInterval(3600),
                    location: "3 号会议室",
                    notes: "带上灵动岛流体云与三引擎切换原型",
                    syncedToCalendar: false,
                    syncedToReminders: false
                ),
                todos: [
                    TodoCheckItem(text: "导出灵动岛展开态/紧凑态设计图", isDone: true),
                    TodoCheckItem(text: "准备端侧与端云协同对比 Demo", isDone: false)
                ]
            ),
            MemoryItem(
                title: "杭州西湖 & 灵隐寺 2 日不踩雷攻略",
                summary: "小红书高赞避坑贴：已抓取完整图文笔记与全部路线要点。建议早 7:30 从断桥入园，法喜寺素面和九溪十八涧徒步体验最佳。",
                rawContent: "小红书笔记全文（作者：@江南漫步日记）：\n\n杭州 2 天 1 夜懒人完全攻略！收藏这一篇就够了。\n\n【Day 1 西湖经典环线】\n07:30 断桥残雪入园（避开周末下午人流，早晨湖面雾气超美）→ 孤山公园看西泠印社 → 步行苏堤，花港观鱼乘手摇船（约 150 元/船）→ 三潭印月打卡 1 元纸币取景位 → 傍晚湖滨银泰 in77 看 19:30 音乐喷泉。\n\n【Day 2 禅意茶山线】\n08:00 灵隐飞来峰（务必提前在公众号预约门票，香火含三支清香）→ 法喜寺拍网红黄色红墙机位，中午吃 5 元素面 → 打车至龙井村，沿九溪十八涧徒步下山喝明前龙井。\n\n【住宿与交通贴士】\n首选地铁 1 号线龙翔桥 / 凤起路站沿线；西湖景区周末实行单双号限行，地铁 + 共享单车最省心。\n\n#杭州旅行 #西湖攻略 #灵隐寺 #小红书",
                markdownPoints: [
                    "Day 1：断桥残雪 → 孤山 → 苏堤摇橹船 → 湖滨喷泉",
                    "Day 2：灵隐寺预约 → 法喜寺素面 → 九溪十八涧徒步",
                    "住宿推荐：地铁 1 号线龙翔桥/凤起路站沿线"
                ],
                category: .article,
                tags: ["杭州", "西湖", "旅行攻略", "小红书"],
                collectionID: travelCollectionID,
                sourceApp: "小红书",
                sourceURL: "https://www.xiaohongshu.com/explore/sample-hangzhou",
                createdAt: now.addingTimeInterval(-3600 * 10),
                engineUsed: .cloudMultimodal,
                wasPrivacyRedacted: false,
                processingPipelineNote: "分享链接回源抓取全文 + 多图原图元数据 · 自动归入旅行合集",
                sourceMeta: SourceFetchMetadata(
                    platformRaw: SupportedAppPlatform.xiaohongshu.rawValue,
                    authorName: "@江南漫步日记",
                    isFullContentFetched: true,
                    fetchedImageCount: 9,
                    fetchMethodDescription: "小红书原帖 OpenGraph 全文解析（模拟演示：含9张高清配图信息）",
                    deepLinkURL: "https://www.xiaohongshu.com"
                )
            ),
            MemoryItem(
                title: "新周记 · 杭帮菜探店团购（大众点评）",
                summary: "4.7 分杭州本地高口碑餐厅，人均 ¥78。推荐东坡肉、豉油鸡与桂花糯米藕，工作日 17:00 前取号免排队。",
                rawContent: "【大众点评/美团探店】新周记（湖滨银泰店）\n评分：4.7/5.0  人均：¥78\n地址：杭州市上城区延安路258号湖滨银泰in77 C区3楼\n营业时间：10:30 - 21:00\n团购套餐：双人招牌杭帮菜套餐 ¥138（原价 ¥196）\n推荐菜：东坡肉、鼓油鸡、桂花糯米藕、西湖醋鱼（建议选宋嫂鱼羹更稳）\n避坑提示：周末晚高峰排队 60 分钟以上，可提前在线上取号。",
                markdownPoints: [
                    "评分 4.7 · 人均 ¥78 · 双人团购套餐 ¥138",
                    "推荐菜：东坡肉、豉油鸡、桂花糯米藕",
                    "地址：湖滨银泰 in77 C区 3 楼"
                ],
                category: .place,
                tags: ["杭州", "美食", "探店", "团购"],
                collectionID: travelCollectionID,
                sourceApp: "大众点评",
                sourceURL: "https://www.dianping.com",
                createdAt: now.addingTimeInterval(-3600 * 28),
                engineUsed: .hybrid,
                wasPrivacyRedacted: false,
                processingPipelineNote: "端云协同提取店铺评分、人均、团购与地址 · 已关联旅行合集",
                place: PlaceOrDealPayload(
                    shopName: "新周记（湖滨银泰店）",
                    platformName: "大众点评 · 美团",
                    rating: 4.7,
                    priceText: "人均 ¥78 / 双人团购 ¥138",
                    address: "杭州市上城区延安路258号湖滨银泰in77 C区3楼",
                    businessHours: "10:30 - 21:00",
                    highlights: ["东坡肉", "豉油鸡", "桂花糯米藕", "宋嫂鱼羹"]
                ),
                sourceMeta: SourceFetchMetadata(
                    platformRaw: SupportedAppPlatform.dianping.rawValue,
                    authorName: "大众点评商户详情",
                    isFullContentFetched: true,
                    fetchedImageCount: 3,
                    fetchMethodDescription: "本地生活结构化探店卡片提取（支持一键唤起 Apple 地图）",
                    deepLinkURL: "https://www.dianping.com"
                )
            ),
            MemoryItem(
                title: "【深度解析】为什么端侧 Memory 是 AIOS 的灵魂",
                summary: "拆解个人记忆系统的三层架构：感知抓屏、长期记忆索引与 Persona X 用户画像，结合端云协同平衡隐私与算力。",
                rawContent: "B站长视频：AI 手机进入记忆时代（24:18）\nUP主：极客观察站\n00:00 为什么大模型会有顺行性失忆\n06:15 端侧记忆与云端 RAG 的成本对比\n14:40 Persona X 如何从碎片收藏提炼画像\n20:10 iOS 生态下 AppIntents 与灵动岛的替代路径",
                markdownPoints: [
                    "核心痛点：无长期记忆的对话无法成为真正个人助理",
                    "架构共识：敏感数据端侧脱敏 + 复杂推理交由云端",
                    "落地关键：用极低摩擦的快捷键/手势打破应用信息孤岛"
                ],
                category: .video,
                tags: ["AI", "Memory", "视频摘要", "B站"],
                collectionID: learningCollectionID,
                sourceApp: "哔哩哔哩",
                sourceURL: "https://www.bilibili.com/video/BV1demoMemory",
                createdAt: now.addingTimeInterval(-3600 * 36),
                engineUsed: .cloudMultimodal,
                wasPrivacyRedacted: false,
                processingPipelineNote: "B站公开 API 提取视频简介 + CC 字幕逐字稿 + 章节时间轴",
                video: VideoSummaryPayload(
                    platform: "哔哩哔哩",
                    durationText: "24:18",
                    author: "极客观察站",
                    fullTranscript: "[00:00] 大家好，今天我们来聊聊为什么端侧 Memory 会成为下一代手机 AIOS 的核心灵魂。传统对话模型最大的问题是顺行性失忆，每次打开新窗口都要重新解释你的偏好和上下文。\n[06:15] 如果所有记忆都只放在本地端侧，算力功耗受限；如果全传云端，隐私与成本又很难平衡。所以最佳工程实践一定是端侧脱敏加云端推理的协同架构。\n[14:40] 真正好用的记忆系统不是简单的收藏夹，而是像 Persona X 一样从你的碎片攻略、取餐码、账单和视频笔记里持续提炼画像，在恰当的时机给出主动卡片建议。\n[20:10] 那 iPhone 用户怎么复刻？我们可以通过动作按钮绑定 AppIntents、System Share Extension 分享扩展，再结合 ActivityKit 灵动岛实现近乎同等流畅的跨应用闪记体验。",
                    bvid: "BV1demoMemory",
                    chapters: [
                        VideoChapter(timestamp: "00:00", seconds: 0, heading: "AI 的顺行性失忆症", summary: "解释为何传统对话模型缺少跨会话长期记忆与个人语境。"),
                        VideoChapter(timestamp: "06:15", seconds: 375, heading: "端侧 vs 云端记忆架构", summary: "对比算力、功耗与隐私保护的三角形权衡，推荐端云协同。"),
                        VideoChapter(timestamp: "14:40", seconds: 880, heading: "Persona X 画像演进", summary: "从零散收藏与账单数据提炼动态偏好，驱动主动卡片建议。"),
                        VideoChapter(timestamp: "20:10", seconds: 1210, heading: "iOS 原生复刻路径", summary: "通过动作按钮、AppIntents、分享扩展和灵动岛实现近乎同等体验。")
                    ]
                ),
                sourceMeta: SourceFetchMetadata(
                    platformRaw: SupportedAppPlatform.bilibili.rawValue,
                    authorName: "极客观察站",
                    isFullContentFetched: true,
                    fetchedImageCount: 1,
                    fetchMethodDescription: "B站公开视图接口 + CC 字幕逐字稿 + 官方章节时间轴",
                    deepLinkURL: "https://www.bilibili.com/video/BV1demoMemory"
                )
            ),
            MemoryItem(
                title: "盒马鲜生 · 周末生鲜采买",
                summary: "合计实付 ¥128.60，含三文鱼刺身、车厘子、鲜牛奶与蔬菜，已计入本月「餐饮食材」支出。",
                rawContent: "盒马鲜生电子小票\n挪威三文鱼切片 ¥49.90\n智利车厘子 500g ¥39.80\n有机鲜牛奶 950ml ¥19.90\n有机菠菜+生菜 ¥19.00\n实付合计：¥128.60",
                markdownPoints: [
                    "商户：盒马鲜生",
                    "类目：餐饮食材",
                    "实付：¥128.60"
                ],
                category: .bill,
                tags: ["账单", "盒马", "食材"],
                collectionID: billCollectionID,
                sourceApp: "小票拍照",
                createdAt: now.addingTimeInterval(-3600 * 50),
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: false,
                processingPipelineNote: "端侧 Vision OCR 小票识别 · 已自动汇总至账单合集",
                bill: BillPayload(
                    amount: 128.60,
                    currency: "CNY",
                    merchant: "盒马鲜生",
                    expenseCategory: "餐饮食材",
                    transactionDate: now.addingTimeInterval(-3600 * 50)
                )
            ),
            MemoryItem(
                title: "星巴克 · 馥芮白双份",
                summary: "实付 ¥38.00，下午办公提神咖啡消费，已记入本月「饮品咖啡」。",
                rawContent: "星巴克咖啡\n大杯热馥芮白 x1\n实付金额：¥38.00\n支付方式：Apple Pay",
                markdownPoints: [
                    "商户：星巴克",
                    "类目：饮品咖啡",
                    "实付：¥38.00"
                ],
                category: .bill,
                tags: ["账单", "咖啡", "星巴克"],
                collectionID: billCollectionID,
                sourceApp: "支付截图",
                createdAt: now.addingTimeInterval(-3600 * 96),
                engineUsed: .hybrid,
                wasPrivacyRedacted: false,
                processingPipelineNote: "端云协同提取金额与类目 · 自动归类至账单合集",
                bill: BillPayload(
                    amount: 38.00,
                    currency: "CNY",
                    merchant: "星巴克",
                    expenseCategory: "饮品咖啡",
                    transactionDate: now.addingTimeInterval(-3600 * 96)
                )
            ),
            MemoryItem(
                title: "随口记：周末给爸妈寄茶叶 + 买滤网",
                summary: "语音灵感已整理为 3 项可执行待办，并关联至「随口记 · 灵感待办」合集。",
                rawContent: "周末别忘了买空气净化器滤网，还有把西湖龙井寄给爸妈，顺便把上个月差旅发票整理发给财务。",
                markdownPoints: [
                    "购物：下单空气净化器替换滤网",
                    "家人：邮寄西湖龙井茶叶礼盒",
                    "工作：整理上月差旅报销发票"
                ],
                category: .voice,
                tags: ["随口记", "待办", "生活"],
                collectionID: voiceCollectionID,
                sourceApp: "随口记语音",
                createdAt: now.addingTimeInterval(-3600 * 120),
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: false,
                processingPipelineNote: "纯端侧中文语音识别 · 自动拆分待办清单",
                todos: [
                    TodoCheckItem(text: "买空气净化器替换滤网", isDone: false),
                    TodoCheckItem(text: "把西湖龙井寄给爸妈", isDone: false),
                    TodoCheckItem(text: "整理上月差旅发票发财务", isDone: true)
                ]
            )
        ]
    }
}
