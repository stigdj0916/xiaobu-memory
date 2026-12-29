import Foundation

/// 方法二：纯云端多模态引擎
/// 直接调用 OpenAI Chat Completions 兼容接口（DeepSeek / OpenAI GPT-4o / Gemini / 通义千问 Qwen-VL / 自定义网关）。
public final class CloudMultimodalAIEngine: MemoryAIEngine, @unchecked Sendable {
    public let mode: AIEngineMode = .cloudMultimodal

    private let settingsProvider: () -> AIEngineSettings
    private let session: URLSession

    public init(
        settingsProvider: @escaping () -> AIEngineSettings = { AppGroupStore.shared.loadSettings() },
        session: URLSession = .shared
    ) {
        self.settingsProvider = settingsProvider
        self.session = session
    }

    // MARK: - 端到端云端闪记分析

    public func analyzeCapture(
        _ input: MemoryCaptureInput,
        collections: [MemoryCollection]
    ) async throws -> MemoryAnalysisOutput {
        let settings = settingsProvider()
        let apiKey = try requireAPIKey(for: settings.cloudPreset)

        // 先通过四通道提取原帖全文、原图与结构化平台元数据（如 B站字幕、公众号全文）
        let enriched = await DeepContentExtractor.shared.enrichCaptureInput(
            input,
            ocrText: "",
            settings: settings
        )
        let mergedText = enriched.enrichedText.isEmpty ? input.text : enriched.enrichedText
        let mergedImages = input.allImages + enriched.downloadedImages

        let collectionListText = collections.map { "- \($0.name) (\($0.description))" }.joined(separator: "\n")
        let systemPrompt = """
        你是 iOS 版「小布记忆」AI 解析助手。请分析用户传入的屏幕截图、原帖全文或链接，提取结构化 JSON。
        仅返回合法 JSON 对象，不要包含额外解释文字。字段如下：
        {
          "title": "不超过22字的精炼标题",
          "summary": "40-100字中文摘要",
          "markdownPoints": ["要点1", "要点2", "要点3"],
          "category": "article | pickup | bill | schedule | video | voice | contact | place | product",
          "tags": ["标签1", "标签2", "标签3"],
          "suggestedCollectionName": "最匹配的合集名称或null",
          "pickup": { "code": "取餐/取件码", "kind": "meal | parcel", "merchantOrStation": "门店或驿站", "addressOrLocker": "货架或预计时间" } | null,
          "bill": { "amount": 28.5, "currency": "CNY", "merchant": "商户名", "expenseCategory": "饮品咖啡|餐饮食材|餐饮美食|数码电器|美妆护肤|美容护理|二手交易|红包转账|交通出行|日常购物|其他支出" } | null,
          "schedule": { "eventTitle": "日程标题", "isoStartDate": "ISO8601时间字符串", "location": "地点或null", "notes": "备注或null" } | null,
          "video": { "platform": "平台", "durationText": "时长", "chapters": [{ "timestamp": "00:00", "heading": "章节标题", "summary": "概要" }] } | null,
          "contact": { "name": "姓名", "phone": "电话", "email": "邮箱", "organization": "单位" } | null,
          "place": { "shopName": "店名", "platformName": "美团/大众点评", "rating": 4.7, "priceText": "人均或团购价", "address": "地址", "businessHours": "营业时间", "phoneNumber": "联系电话或null", "categoryOrCuisine": "菜系或品类或null", "highlights": ["推荐菜1"] } | null,
          "product": { "productName": "商品名", "priceText": "价格", "shopName": "店铺", "platformName": "淘宝/京东", "specsOrPromo": "规格或优惠" } | null,
          "todos": ["可执行待办1", "可执行待办2"]
        }
        可用合集列表：
        \(collectionListText)
        当前时间（ISO8601）：\(ISO8601DateFormatter().string(from: .now))
        """

        var userContent: [[String: Any]] = []
        let textDesc = """
        来源应用：\(enriched.platform?.displayName ?? input.sourceApp)
        来源链接：\(enriched.resolvedURL ?? input.sourceURL ?? "无")
        文本内容：
        \(mergedText.isEmpty ? "（无额外文本，请直接识别附件图片）" : String(mergedText.prefix(10000)))
        """
        userContent.append(["type": "text", "text": textDesc])

        if settings.cloudPreset.supportsVisionImages {
            for data in mergedImages.prefix(4) {
                let b64 = data.base64EncodedString()
                userContent.append([
                    "type": "image_url",
                    "image_url": ["url": "data:image/jpeg;base64,\(b64)"]
                ])
            }
        }

        let messages: [[String: Any]] = [
            ["role": "system", "content": systemPrompt],
            ["role": "user", "content": userContent]
        ]

        let rawReply = try await sendChatCompletion(
            messages: messages,
            settings: settings,
            apiKey: apiKey,
            temperature: 0.2
        )

        let parsed = try decodeStructuredJSON(from: rawReply)
        let matchedCol = collections.first {
            guard let target = parsed.suggestedCollectionName else { return false }
            return $0.name == target || $0.name.contains(target) || target.contains($0.name)
        }

        let category = MemoryCategory(rawValue: parsed.category ?? "article") ?? input.hintCategory ?? .article
        let iso = ISO8601DateFormatter()

        let pickupPayload = parsed.pickup.map {
            PickupCodePayload(
                code: $0.code,
                kind: $0.kind == "parcel" ? .parcel : .meal,
                merchantOrStation: $0.merchantOrStation,
                addressOrLocker: $0.addressOrLocker,
                isCompleted: false
            )
        }

        let billPayload = parsed.bill.map {
            BillPayload(
                amount: $0.amount,
                currency: $0.currency ?? "CNY",
                merchant: $0.merchant,
                expenseCategory: $0.expenseCategory ?? "其他支出",
                transactionDate: .now
            )
        }

        let schedulePayload = parsed.schedule.map {
            SchedulePayload(
                eventTitle: $0.eventTitle,
                startDate: $0.isoStartDate.flatMap { iso.date(from: $0) } ?? .now.addingTimeInterval(3600 * 24),
                endDate: ($0.isoStartDate.flatMap { iso.date(from: $0) } ?? .now.addingTimeInterval(3600 * 24)).addingTimeInterval(3600),
                location: $0.location,
                notes: $0.notes
            )
        }

        var videoPayload = parsed.video.map { v in
            VideoSummaryPayload(
                platform: v.platform ?? "视频",
                durationText: v.durationText,
                author: enriched.prebuiltVideo?.author,
                fullTranscript: enriched.prebuiltVideo?.fullTranscript,
                bvid: enriched.prebuiltVideo?.bvid,
                chapters: (v.chapters ?? []).map {
                    VideoChapter(timestamp: $0.timestamp, heading: $0.heading, summary: $0.summary)
                }
            )
        }
        if videoPayload == nil { videoPayload = enriched.prebuiltVideo }

        let contactPayload = parsed.contact.map {
            ContactPayload(name: $0.name, phone: $0.phone, email: $0.email, organization: $0.organization)
        }

        let placePayload = parsed.place.map {
            PlaceOrDealPayload(
                shopName: $0.shopName,
                platformName: $0.platformName ?? (enriched.platform?.displayName ?? "大众点评"),
                rating: $0.rating,
                priceText: $0.priceText,
                address: $0.address,
                businessHours: $0.businessHours,
                phoneNumber: $0.phoneNumber ?? enriched.prebuiltPlace?.phoneNumber,
                categoryOrCuisine: $0.categoryOrCuisine ?? enriched.prebuiltPlace?.categoryOrCuisine,
                highlights: $0.highlights ?? []
            )
        } ?? enriched.prebuiltPlace

        let productPayload = parsed.product.map {
            ProductPayload(
                productName: $0.productName,
                priceText: $0.priceText,
                shopName: $0.shopName,
                platformName: $0.platformName ?? (enriched.platform?.displayName ?? "商城"),
                specsOrPromo: $0.specsOrPromo
            )
        } ?? enriched.prebuiltProduct

        let todoItems = (parsed.todos ?? []).map { TodoCheckItem(text: $0, isDone: false) }
        let fetchNote = enriched.sourceMeta?.isFullContentFetched == true ? " + \(enriched.sourceMeta!.fetchMethodDescription)" : ""

        return MemoryAnalysisOutput(
            title: parsed.title,
            summary: parsed.summary,
            rawContent: mergedText.isEmpty ? parsed.summary : mergedText,
            markdownPoints: parsed.markdownPoints ?? [],
            category: category,
            tags: parsed.tags ?? [],
            suggestedCollectionID: matchedCol?.id,
            suggestedCollectionName: matchedCol?.name ?? parsed.suggestedCollectionName,
            engineUsed: .cloudMultimodal,
            wasPrivacyRedacted: false,
            pipelineNote: "纯云端多模态直析（\(settings.cloudPreset.displayName) · \(settings.modelName)）\(fetchNote)",
            resolvedSourceURL: enriched.resolvedURL ?? input.sourceURL,
            pickup: pickupPayload,
            bill: billPayload,
            schedule: schedulePayload,
            video: videoPayload,
            contact: contactPayload,
            place: placePayload,
            product: productPayload,
            sourceMeta: enriched.sourceMeta,
            downloadedImages: enriched.downloadedImages,
            todos: todoItems
        )
    }

    // MARK: - 云端深度记忆问答

    public func answerQuestion(
        _ question: String,
        scopeMemories: [MemoryItem],
        persona: PersonaProfile,
        history: [ChatMessage]
    ) async throws -> (answer: String, citations: [MemoryCitation], engineUsed: AIEngineMode) {
        let settings = settingsProvider()
        let apiKey = try requireAPIKey(for: settings.cloudPreset)

        let contextText = scopeMemories.prefix(25).map { item in
            let extra: String
            if let p = item.pickup {
                extra = " | \(p.kind.title):\(p.code) 门店:\(p.merchantOrStation) 已领取:\(p.isCompleted)"
            } else if let b = item.bill {
                extra = " | 账单:\(b.formattedAmount) 商户:\(b.merchant) 类目:\(b.expenseCategory)"
            } else if let s = item.schedule {
                extra = " | 日程:\(s.eventTitle) 时间:\(ISO8601DateFormatter().string(from: s.startDate)) 地点:\(s.location ?? "无")"
            } else {
                extra = ""
            }
            return "[ID:\(item.id.uuidString)] 标题:\(item.title) | 分类:\(item.category.title) | 摘要:\(item.summary)\(extra)"
        }.joined(separator: "\n")

        let systemPrompt = """
        你是「小布记忆」个人记忆助理。请严格结合用户的记忆库内容与画像偏好回答问题，使用清晰简洁的中文 Markdown。
        如果引用了某条记忆，请在回答末尾另起一行输出 `CITATIONS: [id1,id2]`（使用方括号中的记忆 UUID）。
        用户画像特征：\(persona.traits.joined(separator: "、"))
        用户关注主题：\(persona.favoriteTopics.joined(separator: "、"))
        记忆库（共 \(scopeMemories.count) 条）：
        \(contextText)
        """

        var messages: [[String: Any]] = [["role": "system", "content": systemPrompt]]
        for msg in history.suffix(6) {
            messages.append(["role": msg.role.rawValue, "content": msg.content])
        }
        messages.append(["role": "user", "content": question])

        let reply = try await sendChatCompletion(
            messages: messages,
            settings: settings,
            apiKey: apiKey,
            temperature: 0.4
        )

        let (cleanAnswer, citedIDs) = parseCitations(from: reply)
        let citations = citedIDs.compactMap { uuid -> MemoryCitation? in
            guard let item = scopeMemories.first(where: { $0.id == uuid }) else { return nil }
            return MemoryCitation(memoryID: item.id, title: item.title, category: item.category, snippet: item.summary)
        }
        return (cleanAnswer, citations, .cloudMultimodal)
    }

    // MARK: - 云端合集精华攻略生成

    public func generateCollectionDigest(
        for collection: MemoryCollection,
        memories: [MemoryItem]
    ) async throws -> String {
        let settings = settingsProvider()
        let apiKey = try requireAPIKey(for: settings.cloudPreset)

        let itemsText = memories.prefix(20).map {
            "- 《\($0.title)》：\($0.summary) 要点：\($0.markdownPoints.joined(separator: "；"))"
        }.joined(separator: "\n")

        let prompt = """
        请为记忆合集「\(collection.name)」（\(collection.description)）生成一份结构化的中文精华总结或专属行动攻略（Markdown 格式，含小标题与要点列表，200-450字）。
        如果是旅行合集，请输出按天规划的路线与避坑提醒；如果是账单合集，请分析消费结构与节流建议；如果是知识合集，请提炼核心框架。
        素材记忆：
        \(itemsText)
        """

        return try await sendChatCompletion(
            messages: [
                ["role": "system", "content": "你是擅长信息整合的个人知识管家「小布记忆」。"],
                ["role": "user", "content": prompt]
            ],
            settings: settings,
            apiKey: apiKey,
            temperature: 0.4
        )
    }

    // MARK: - 连通性测试（设置页使用）

    public func testConnection(settings: AIEngineSettings, apiKey: String) async throws -> String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AIEngineError.missingAPIKey(settings.cloudPreset)
        }
        return try await sendChatCompletion(
            messages: [["role": "user", "content": "请回复：小布记忆云端连接正常"]],
            settings: settings,
            apiKey: trimmed,
            temperature: 0.0
        )
    }

    // MARK: - 网络与 JSON 解析辅助

    private func requireAPIKey(for preset: CloudProviderPreset) throws -> String {
        guard let key = KeychainService.shared.readAPIKey(for: preset), !key.isEmpty else {
            throw AIEngineError.missingAPIKey(preset)
        }
        return key
    }

    func sendChatCompletion(
        messages: [[String: Any]],
        settings: AIEngineSettings,
        apiKey: String,
        temperature: Double
    ) async throws -> String {
        let base = settings.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        guard let url = URL(string: "\(base)/chat/completions") else {
            throw AIEngineError.invalidEndpoint(settings.baseURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 35
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let payload: [String: Any] = [
            "model": settings.modelName,
            "messages": messages,
            "temperature": temperature
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AIEngineError.networkFailure(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIEngineError.invalidResponse("非 HTTP 响应")
        }

        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AIEngineError.apiError(http.statusCode, body)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIEngineError.invalidResponse("缺少 choices[0].message.content")
        }
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func decodeStructuredJSON(from raw: String) throws -> CloudAnalysisJSON {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = cleaned.firstIndex(of: "{"), let end = cleaned.lastIndex(of: "}") {
            cleaned = String(cleaned[start...end])
        }
        guard let data = cleaned.data(using: .utf8) else {
            throw AIEngineError.invalidResponse("UTF-8 解码失败")
        }
        do {
            return try JSONDecoder().decode(CloudAnalysisJSON.self, from: data)
        } catch {
            throw AIEngineError.invalidResponse("JSON 解析失败：\(error.localizedDescription)")
        }
    }

    private func parseCitations(from reply: String) -> (String, [UUID]) {
        guard let range = reply.range(of: "CITATIONS:") else {
            return (reply, [])
        }
        let body = String(reply[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        let tail = String(reply[range.upperBound...])
        let uuidPattern = "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}"
        guard let regex = try? NSRegularExpression(pattern: uuidPattern) else {
            return (body, [])
        }
        let matches = regex.matches(in: tail, range: NSRange(tail.startIndex..<tail.endIndex, in: tail))
        let ids = matches.compactMap { m -> UUID? in
            guard let r = Range(m.range, in: tail) else { return nil }
            return UUID(uuidString: String(tail[r]))
        }
        return (body, ids)
    }
}

private struct CloudAnalysisJSON: Decodable {
    struct PickupDTO: Decodable {
        let code: String
        let kind: String?
        let merchantOrStation: String
        let addressOrLocker: String?
    }
    struct BillDTO: Decodable {
        let amount: Double
        let currency: String?
        let merchant: String
        let expenseCategory: String?
    }
    struct ScheduleDTO: Decodable {
        let eventTitle: String
        let isoStartDate: String?
        let location: String?
        let notes: String?
    }
    struct ChapterDTO: Decodable {
        let timestamp: String
        let heading: String
        let summary: String
    }
    struct VideoDTO: Decodable {
        let platform: String?
        let durationText: String?
        let chapters: [ChapterDTO]?
    }
    struct ContactDTO: Decodable {
        let name: String
        let phone: String?
        let email: String?
        let organization: String?
    }
    struct PlaceDTO: Decodable {
        let shopName: String
        let platformName: String?
        let rating: Double?
        let priceText: String?
        let address: String?
        let businessHours: String?
        let phoneNumber: String?
        let categoryOrCuisine: String?
        let highlights: [String]?
    }
    struct ProductDTO: Decodable {
        let productName: String
        let priceText: String?
        let shopName: String?
        let platformName: String?
        let specsOrPromo: String?
    }

    let title: String
    let summary: String
    let markdownPoints: [String]?
    let category: String?
    let tags: [String]?
    let suggestedCollectionName: String?
    let pickup: PickupDTO?
    let bill: BillDTO?
    let schedule: ScheduleDTO?
    let video: VideoDTO?
    let contact: ContactDTO?
    let place: PlaceDTO?
    let product: ProductDTO?
    let todos: [String]?
}
