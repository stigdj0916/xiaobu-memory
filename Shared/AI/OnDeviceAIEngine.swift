import Foundation
import NaturalLanguage
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Vision)
import Vision
#endif

/// 方法一：纯端侧离线引擎（100% 本地运行，0 外部网络请求）
/// 依赖 Apple Vision OCR、NSDataDetector、NaturalLanguage 分词与向量相似度以及生活场景启发式规则。
public final class OnDeviceAIEngine: MemoryAIEngine, @unchecked Sendable {
    public let mode: AIEngineMode = .onDeviceOnly

    public init() {}

    // MARK: - 端侧 Vision OCR 提取

    public func extractText(from images: [Data]) async -> (fullText: String, prominentLine: String?) {
        #if canImport(Vision) && canImport(UIKit)
        var pageTexts: [String] = []
        var bestProminent: (text: String, height: CGFloat)? = nil

        for data in images {
            guard let uiImage = UIImage(data: data), let cgImage = uiImage.cgImage else {
                continue
            }
            let result = await recognizeText(in: cgImage)
            if !result.lines.isEmpty {
                pageTexts.append(result.lines.joined(separator: "\n"))
            }
            if let candidate = result.prominent {
                if bestProminent == nil || candidate.height > (bestProminent?.height ?? 0) {
                    bestProminent = candidate
                }
            }
        }
        // 多张连续滚动截图自动重叠去重拼接
        let stitched = VisionBarcodeAndStitchHelper.stitchOCRTexts(pageTexts)
        return (stitched, bestProminent?.text)
        #else
        return ("", nil)
        #endif
    }

    #if canImport(Vision)
    private func recognizeText(in cgImage: CGImage) async -> (lines: [String], prominent: (text: String, height: CGFloat)?) {
        await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { req, _ in
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                var lines: [String] = []
                var prominent: (text: String, height: CGFloat)? = nil

                for obs in observations {
                    guard let candidate = obs.topCandidates(1).first else { continue }
                    let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { continue }
                    lines.append(text)

                    let h = obs.boundingBox.height
                    if text.count <= 14 && (prominent == nil || h > (prominent?.height ?? 0)) {
                        prominent = (text, h)
                    }
                }
                continuation.resume(returning: (lines, prominent))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: ([], nil))
            }
        }
    }
    #endif

    // MARK: - 分析闪记输入

    public func analyzeCapture(
        _ input: MemoryCaptureInput,
        collections: [MemoryCollection]
    ) async throws -> MemoryAnalysisOutput {
        let ocrResult = await extractText(from: input.allImages)
        let settings = AppGroupStore.shared.loadSettings()

        // 四通道深度提取：口令短链解包 / 截屏二维码 URL / B站字幕章节 / 公众号小红书全文原图 / 探店与商品卡
        let enriched = await DeepContentExtractor.shared.enrichCaptureInput(
            input,
            ocrText: ocrResult.fullText,
            settings: settings
        )

        var combinedText = enriched.enrichedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if combinedText.isEmpty, let url = enriched.resolvedURL ?? input.sourceURL, !url.isEmpty {
            combinedText = url
        }

        guard !combinedText.isEmpty else {
            throw AIEngineError.emptyInput
        }

        let lower = combinedText.lowercased()
        let redaction = PrivacyRedactor.redact(combinedText)
        let effectiveURL = enriched.resolvedURL ?? input.sourceURL
        let downloadedImages = enriched.downloadedImages
        let sourceMeta = enriched.sourceMeta
        let stitchSuffix = input.allImages.count >= 2 ? "（已自动拼接 \(input.allImages.count) 张截图）" : ""
        let deepNote = sourceMeta?.isFullContentFetched == true ? " · \(sourceMeta!.fetchMethodDescription)" : ""

        // 1. 取餐码 / 取件码检测
        if let pickup = detectPickupCode(in: combinedText, hint: input.hintCategory) {
            let title = "\(pickup.merchantOrStation) · \(pickup.kind.title) \(pickup.code)"
            let summary = pickup.addressOrLocker.map { "\(pickup.merchantOrStation)已识别\(pickup.kind.title) \(pickup.code)，\($0)。" }
                ?? "已从\(input.sourceApp)秒级提取\(pickup.kind.title) \(pickup.code)，可一键登上灵动岛提醒。"
            let points = [
                "\(pickup.kind.title)：\(pickup.code)",
                "门店/驿站：\(pickup.merchantOrStation)",
                pickup.addressOrLocker.map { "详情：\($0)" } ?? "来源：\(input.sourceApp)"
            ]
            let tags = uniqueTags([pickup.kind.title, pickup.kind == .meal ? "饮品餐饮" : "快递", extractMerchantTag(pickup.merchantOrStation)])
            let matched = matchCollection(for: .pickup, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .pickup,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧 Vision OCR + 取码规则秒级解析（0 AI 云端调用）\(stitchSuffix)",
                resolvedSourceURL: effectiveURL,
                pickup: pickup,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 2. 长短视频与网课（优先使用 DeepContentExtractor 拉取的 B站/YouTube 官方章节与字幕）
        if let preVideo = enriched.prebuiltVideo {
            let title = enriched.titleHint ?? generateTitle(from: combinedText, prominent: ocrResult.prominentLine, fallback: "视频要点摘要")
            let hasSub = preVideo.fullTranscript != nil
            let summary = hasSub
                ? "已通过「\(preVideo.platform)」公开接口抓取完整简介与 CC 字幕稿，生成 \(preVideo.chapters.count) 个章节时间轴。"
                : "已提取「\(preVideo.platform)」视频的 \(preVideo.chapters.count) 个核心章节要点，点击时间轴可回跳续播。"
            let points = preVideo.chapters.prefix(5).map { "[\($0.timestamp)] \($0.heading)" }
            let tags = uniqueTags(["视频摘要", preVideo.platform] + ShareTextUnwrapper.extractHashtags(from: combinedText).prefix(2) + extractKeywords(from: combinedText, limit: 2))
            let matched = matchCollection(for: .video, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .video,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "端侧结构化解析\(deepNote)",
                resolvedSourceURL: effectiveURL,
                video: preVideo,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        if input.hintCategory == .video || isVideoContent(text: lower, url: effectiveURL) {
            let video = detectVideoSummary(in: combinedText, url: effectiveURL)
            let title = enriched.titleHint ?? generateTitle(from: combinedText, prominent: ocrResult.prominentLine, fallback: "视频要点摘要")
            let summary = "已提取「\(video.platform)」视频的 \(video.chapters.count) 个核心章节要点，无需拖动进度条即可速览重点。"
            let points = video.chapters.prefix(4).map { "[\($0.timestamp)] \($0.heading)：\($0.summary)" }
            let tags = uniqueTags(["视频摘要", video.platform] + extractKeywords(from: combinedText, limit: 2))
            let matched = matchCollection(for: .video, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .video,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧时间戳解析与关键句提炼\(stitchSuffix)",
                resolvedSourceURL: effectiveURL,
                video: video,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 3. 本地生活：美团 / 大众点评 / 高德地图探店团购
        if let place = enriched.prebuiltPlace {
            let title = enriched.titleHint ?? "\(place.shopName)（\(place.platformName)）"
            let ratingPart = place.rating.map { String(format: "评分 %.1f，", $0) } ?? ""
            let cuisinePart = place.categoryOrCuisine.map { "\($0) · " } ?? ""
            let pricePart = place.priceText.map { "\($0)。" } ?? ""
            let addrPart = place.address.map { "地址：\($0)。" } ?? ""
            let phonePart = place.phoneNumber.map { "电话：\($0)。" } ?? ""
            let summary = "\(cuisinePart)\(ratingPart)\(pricePart)\(addrPart)\(phonePart)支持一键拨打与 Apple 地图导航。"
            var points: [String] = []
            if let c = place.categoryOrCuisine { points.append("菜系/品类：\(c)") }
            if let r = place.rating { points.append(String(format: "评分：%.1f / 5.0", r)) }
            if let p = place.priceText { points.append("价格：\(p)") }
            if let a = place.address { points.append("地址：\(a)") }
            if let tel = place.phoneNumber { points.append("电话：\(tel)") }
            if !place.highlights.isEmpty { points.append("推荐菜：\(place.highlights.joined(separator: "、"))") }
            let tags = uniqueTags(["探店", place.platformName] + place.highlights.prefix(2))
            let matched = matchCollection(for: .place, text: combinedText, collections: collections)
                ?? matchCollection(for: .article, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary.trimmingCharacters(in: .whitespaces),
                rawContent: combinedText,
                markdownPoints: points,
                category: .place,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "端侧结构化解析\(deepNote)",
                resolvedSourceURL: effectiveURL,
                place: place,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 4. 电商好物：淘宝 / 京东 / 拼多多 / 闲鱼
        if let product = enriched.prebuiltProduct {
            let title = enriched.titleHint ?? product.productName
            let pricePart = product.priceText.map { "参考价 \($0)" } ?? "已收藏商品信息"
            let promoPart = product.specsOrPromo.map { " · \($0)" } ?? ""
            let summary = "来自「\(product.platformName)」：\(pricePart)\(promoPart)，可随时回跳原 App 比价查看。"
            var points: [String] = ["平台：\(product.platformName)"]
            if let p = product.priceText { points.append("价格：\(p)") }
            if let sp = product.specsOrPromo { points.append("优惠/规格：\(sp)") }
            let tags = uniqueTags(["好物", product.platformName] + extractKeywords(from: combinedText, limit: 2))
            let matched = matchCollection(for: .product, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .product,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "端侧商品口令解析\(deepNote)",
                resolvedSourceURL: effectiveURL,
                product: product,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 5. 账单消费 / 小票 / 聊天转账红包检测（11 类精细分类）
        if let bill = detectBill(in: combinedText, hint: input.hintCategory) {
            let title = "\(bill.merchant) · \(bill.formattedAmount)"
            let summary = "已记录一笔「\(bill.expenseCategory)」支出 \(bill.formattedAmount)，已自动汇总至专属账单合集。"
            let points = [
                "商户：\(bill.merchant)",
                "金额：\(bill.formattedAmount)",
                "类目：\(bill.expenseCategory)"
            ]
            let tags = uniqueTags(["账单", bill.expenseCategory, bill.merchant])
            let matched = matchCollection(for: .bill, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .bill,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧金额正则 + 11 类精细分类\(stitchSuffix)",
                resolvedSourceURL: effectiveURL,
                bill: bill,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 6. 日程待办检测
        if let schedule = detectSchedule(in: combinedText, hint: input.hintCategory) {
            let df = DateFormatter()
            df.locale = Locale(identifier: "zh_CN")
            df.dateFormat = "MM月dd日 HH:mm"
            let timeStr = df.string(from: schedule.startDate)
            let locationPart = schedule.location.map { "，地点：\($0)" } ?? ""
            let summary = "识别到日程「\(schedule.eventTitle)」，时间 \(timeStr)\(locationPart)，可一键写入系统日历或提醒事项。"
            let points = [
                "时间：\(timeStr)",
                "地点：\(schedule.location ?? "待确认")",
                "来源：\(input.sourceApp)"
            ]
            let todos = extractTodos(from: combinedText)
            let tags = uniqueTags(["日程", "提醒"] + extractKeywords(from: combinedText, limit: 2))
            let matched = matchCollection(for: .schedule, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: schedule.eventTitle,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .schedule,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧 NSDataDetector 日期提取\(stitchSuffix)",
                resolvedSourceURL: effectiveURL,
                schedule: schedule,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages,
                todos: todos
            )
        }

        // 7. 联系人名片检测
        if let contact = detectContact(in: combinedText, hint: input.hintCategory) {
            let title = "联系人 · \(contact.name)"
            let summary = "识别到名片联系信息\([contact.organization, contact.phone, contact.email].compactMap { $0 }.joined(separator: " / "))，可一键存入通讯录。"
            var points: [String] = ["姓名：\(contact.name)"]
            if let phone = contact.phone { points.append("电话：\(phone)") }
            if let email = contact.email { points.append("邮箱：\(email)") }
            if let org = contact.organization { points.append("单位：\(org)") }
            let tags = uniqueTags(["联系人", "名片"])

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .contact,
                tags: tags,
                suggestedCollectionID: nil,
                suggestedCollectionName: nil,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧 NSDataDetector 联系信息识别\(stitchSuffix)",
                resolvedSourceURL: effectiveURL,
                contact: contact,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages
            )
        }

        // 8. 随口记语音灵感
        if input.hintCategory == .voice || input.sourceApp.contains("语音") || input.sourceApp.contains("随口") {
            let todos = extractTodos(from: combinedText)
            let title = "随口记：" + generateTitle(from: combinedText, prominent: nil, fallback: "灵感记录")
            let summary = generateSummary(from: combinedText)
            let points = todos.isEmpty
                ? splitKeyPoints(from: combinedText)
                : todos.map { "待办：\($0.text)" }
            let tags = uniqueTags(["随口记", todos.isEmpty ? "灵感" : "待办"] + extractKeywords(from: combinedText, limit: 2))
            let matched = matchCollection(for: .voice, text: combinedText, collections: collections)

            return MemoryAnalysisOutput(
                title: title,
                summary: summary,
                rawContent: combinedText,
                markdownPoints: points,
                category: .voice,
                tags: tags,
                suggestedCollectionID: matched?.id,
                suggestedCollectionName: matched?.name,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: redaction.wasRedacted,
                pipelineNote: "纯端侧离线语音转结构化笔记（0 AI 云端调用）",
                resolvedSourceURL: effectiveURL,
                sourceMeta: sourceMeta,
                downloadedImages: downloadedImages,
                todos: todos
            )
        }

        // 9. 默认：图文攻略与长文章（含小红书多图、公众号、知乎、微博等全文）
        let title = enriched.titleHint ?? generateTitle(from: combinedText, prominent: ocrResult.prominentLine, fallback: "屏幕闪记")
        let summary = generateSummary(from: combinedText)
        let points = splitKeyPoints(from: combinedText)
        let hashtags = ShareTextUnwrapper.extractHashtags(from: combinedText)
        let keywords = extractKeywords(from: combinedText, limit: 4)
        let tags = uniqueTags(hashtags + (keywords.isEmpty ? ["闪记", "笔记"] : keywords))
        let matched = matchCollection(for: .article, text: combinedText, collections: collections)

        return MemoryAnalysisOutput(
            title: title,
            summary: summary,
            rawContent: combinedText,
            markdownPoints: points,
            category: .article,
            tags: tags,
            suggestedCollectionID: matched?.id,
            suggestedCollectionName: matched?.name,
            engineUsed: .onDeviceOnly,
            wasPrivacyRedacted: redaction.wasRedacted,
            pipelineNote: "端侧 Vision + NaturalLanguage\(stitchSuffix)\(deepNote)",
            resolvedSourceURL: effectiveURL,
            sourceMeta: sourceMeta,
            downloadedImages: downloadedImages
        )
    }

    // MARK: - 离线记忆问答（关键词 + NLEmbedding 语义匹配）

    public func answerQuestion(
        _ question: String,
        scopeMemories: [MemoryItem],
        persona: PersonaProfile,
        history: [ChatMessage]
    ) async throws -> (answer: String, citations: [MemoryCitation], engineUsed: AIEngineMode) {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            return ("请告诉我你想查询哪条记忆，比如「我今天有什么取餐码或取件码？」「这个月花了多少钱？」「杭州旅行攻略汇总」。", [], .onDeviceOnly)
        }

        // 专项意图 1：取餐码 / 取件码查询
        if q.contains("取件") || q.contains("取餐") || q.contains("快递") || q.contains("奶茶") || q.contains("包裹") || q.contains("码") {
            let activeCodes = scopeMemories.filter { $0.pickup != nil }
            if !activeCodes.isEmpty {
                let pending = activeCodes.filter { $0.pickup?.isCompleted == false }
                let list = pending.isEmpty ? activeCodes : pending
                let lines = list.compactMap { item -> String? in
                    guard let p = item.pickup else { return nil }
                    let state = p.isCompleted ? "（已领取）" : "（待领取）"
                    let loc = p.addressOrLocker.map { " · \($0)" } ?? ""
                    return "• **\(p.merchantOrStation)**：\(p.kind.title) **`\(p.code)`**\(state)\(loc)"
                }
                let citations = list.prefix(4).map {
                    MemoryCitation(memoryID: $0.id, title: $0.title, category: $0.category, snippet: $0.summary)
                }
                let header = pending.isEmpty ? "当前没有待领取码号，以下是最近记录的取餐/取件码：" : "为你找到 **\(pending.count)** 个待领取的码号："
                return ("\(header)\n\n\(lines.joined(separator: "\n"))\n\n*(纯端侧离线检索生成)*", Array(citations), .onDeviceOnly)
            }
        }

        // 专项意图 2：账单与花费统计
        if q.contains("花") || q.contains("钱") || q.contains("账单") || q.contains("消费") || q.contains("支出") || q.contains("预算") {
            let bills = scopeMemories.compactMap { item -> (MemoryItem, BillPayload)? in
                guard let b = item.bill else { return nil }
                return (item, b)
            }
            if !bills.isEmpty {
                let total = bills.reduce(0.0) { $0 + $1.1.amount }
                var byCat: [String: Double] = [:]
                for (_, bill) in bills {
                    byCat[bill.expenseCategory, default: 0] += bill.amount
                }
                let catLines = byCat.sorted { $0.value > $1.value }.map {
                    "• \($0.key)：¥\(String(format: "%.2f", $0.value))"
                }
                let budgetNote = persona.spendingMonthlyBudget > 0
                    ? String(format: "\n当前月度预算 ¥%.0f，剩余额度 ¥%.2f。", persona.spendingMonthlyBudget, max(0, persona.spendingMonthlyBudget - total))
                    : ""
                let citations = bills.prefix(4).map {
                    MemoryCitation(memoryID: $0.0.id, title: $0.0.title, category: $0.0.category, snippet: $0.1.formattedAmount)
                }
                let text = "根据你当前的 **\(bills.count)** 笔账单记忆，累计支出 **¥\(String(format: "%.2f", total))**：\n\n\(catLines.joined(separator: "\n"))\(budgetNote)\n\n*(纯端侧离线统计生成)*"
                return (text, Array(citations), .onDeviceOnly)
            }
        }

        // 专项意图 3：日程 / 会议 / 待办
        if q.contains("日程") || q.contains("会议") || q.contains("安排") || q.contains("待办") || q.contains("明天") || q.contains("今天") {
            let relevant = scopeMemories.filter { $0.schedule != nil || !$0.todos.isEmpty }
            if !relevant.isEmpty {
                let df = DateFormatter()
                df.locale = Locale(identifier: "zh_CN")
                df.dateFormat = "MM月dd日 HH:mm"
                var lines: [String] = []
                for item in relevant.prefix(5) {
                    if let s = item.schedule {
                        lines.append("• **\(s.eventTitle)**：\(df.string(from: s.startDate))（\(s.location ?? "地点待定")）")
                    } else {
                        let open = item.todos.filter { !$0.isDone }.map(\.text)
                        if !open.isEmpty {
                            lines.append("• **\(item.title)** 待办：\(open.joined(separator: "、"))")
                        }
                    }
                }
                let citations = relevant.prefix(4).map {
                    MemoryCitation(memoryID: $0.id, title: $0.title, category: $0.category, snippet: $0.summary)
                }
                return ("为你整理出以下日程与待办：\n\n\(lines.joined(separator: "\n"))\n\n*(纯端侧离线检索生成)*", Array(citations), .onDeviceOnly)
            }
        }

        // 通用关键词 + 语义向量排序
        let scored = rankMemories(query: q, in: scopeMemories)
        guard !scored.isEmpty else {
            return ("在当前记忆范围中没有找到与「\(q)」直接相关的记录。你可以先用右上角「+ 闪记」录入相关内容，或切换至「端云协同 / 纯云端多模态」获得更强语义推理。", [], .onDeviceOnly)
        }

        let top = scored.prefix(4)
        let lines = top.map { item -> String in
            "• **\(item.title)**：\(item.summary)"
        }
        let citations = top.map {
            MemoryCitation(memoryID: $0.id, title: $0.title, category: $0.category, snippet: $0.summary)
        }
        let answer = "我在你的本地记忆中检索到 **\(top.count)** 条最相关内容：\n\n\(lines.joined(separator: "\n"))\n\n*(纯端侧离线检索合成 · 如需更长跨文档深度分析，可在顶部切换至「端云协同」或「纯云端多模态」)*"
        return (answer, citations, .onDeviceOnly)
    }

    // MARK: - 离线合集精华汇总

    public func generateCollectionDigest(
        for collection: MemoryCollection,
        memories: [MemoryItem]
    ) async throws -> String {
        guard !memories.isEmpty else {
            return "「\(collection.name)」暂时还没有记忆条目，闪记相关内容后即可一键生成精华总结。"
        }

        var sections: [String] = ["### \(collection.name) · 精华总结（端侧生成）"]
        sections.append("共收录 **\(memories.count)** 条记忆，核心要点汇总如下：")

        let bills = memories.compactMap(\.bill)
        if !bills.isEmpty {
            let total = bills.reduce(0.0) { $0 + $1.amount }
            sections.append("- **消费总计**：¥\(String(format: "%.2f", total))（共 \(bills.count) 笔）")
        }

        let pendingPickups = memories.compactMap(\.pickup).filter { !$0.isCompleted }
        if !pendingPickups.isEmpty {
            let codes = pendingPickups.map { "\($0.merchantOrStation) `\($0.code)`" }.joined(separator: "、")
            sections.append("- **待领取码号**：\(codes)")
        }

        for item in memories.prefix(6) {
            let keyPoint = item.markdownPoints.first ?? item.summary
            sections.append("- **\(item.title)**：\(keyPoint)")
        }

        let allTags = Array(Set(memories.flatMap(\.tags))).prefix(8)
        if !allTags.isEmpty {
            sections.append("\n关联关键词：\((allTags.map { "#\($0)" }).joined(separator: " "))")
        }
        return sections.joined(separator: "\n")
    }

    // MARK: - 正则与启发式提取工具

    private func detectPickupCode(in text: String, hint: MemoryCategory?) -> PickupCodePayload? {
        let lower = text.lowercased()
        let isMealHint = text.contains("取餐码") || text.contains("制作中") || text.contains("出杯") ||
            text.contains("茶姬") || text.contains("喜茶") || text.contains("瑞幸") || text.contains("星巴克") ||
            text.contains("麦当劳") || text.contains("肯德基") || text.contains("奈雪") || text.contains("蜜雪")
        let isParcelHint = text.contains("取件码") || text.contains("菜鸟") || text.contains("丰巢") ||
            text.contains("驿站") || text.contains("快递") || text.contains("包裹") || text.contains("兔喜") ||
            text.contains("妈妈驿站") || text.contains("近邻宝")

        guard hint == .pickup || isMealHint || isParcelHint || lower.contains("pickup") else {
            return nil
        }

        if isParcelHint {
            let patterns = [
                "(?:取件码|提取码|凭)[：:\\s]*([0-9A-Za-z]+-[0-9A-Za-z]+-[0-9A-Za-z]+|[0-9]{6,8})",
                "([0-9]{1,2}-[0-9]{1,2}-[0-9]{3,5})"
            ]
            if let code = firstMatch(patterns: patterns, in: text, group: 1) {
                let station = detectStationName(in: text)
                let locker = extractLineContaining(["货架", "层", "前取件", "丰巢", "营业", "地址"], in: text)
                return PickupCodePayload(
                    code: code,
                    kind: .parcel,
                    merchantOrStation: station,
                    addressOrLocker: locker,
                    isCompleted: false
                )
            }
        }

        if isMealHint || hint == .pickup {
            let patterns = [
                "(?:取餐码|取餐号|叫号|排号|号码)[：:\\s#]*([A-Za-z]?[- ]?[0-9]{2,5})",
                "\\b([A-D]-?[0-9]{2,4})\\b"
            ]
            if let rawCode = firstMatch(patterns: patterns, in: text, group: 1) {
                let normalized = rawCode.replacingOccurrences(of: " ", with: "")
                let merchant = detectMerchantName(in: text)
                let status = extractLineContaining(["预计", "制作中", "排队", "出杯", "待取餐"], in: text)
                return PickupCodePayload(
                    code: normalized,
                    kind: .meal,
                    merchantOrStation: merchant,
                    addressOrLocker: status,
                    isCompleted: false
                )
            }
        }
        return nil
    }

    private func detectBill(in text: String, hint: MemoryCategory?) -> BillPayload? {
        let hasBillKeyword = text.contains("实付") || text.contains("合计") || text.contains("小票") ||
            text.contains("总计") || text.contains("付款") || text.contains("支付") ||
            text.contains("订单金额") || text.contains("消费") || text.contains("¥") || text.contains("￥")

        guard hint == .bill || hasBillKeyword else { return nil }

        let amountPatterns = [
            "(?:实付金额|实付合计|实付|合计|总计|应付|支付金额|付款)[：:\\s]*[¥￥]?\\s*([0-9]+(?:\\.[0-9]{1,2})?)",
            "[¥￥]\\s*([0-9]+(?:\\.[0-9]{1,2})?)"
        ]
        guard let amountStr = firstMatch(patterns: amountPatterns, in: text, group: 1),
              let amount = Double(amountStr), amount > 0 else {
            return nil
        }

        let merchant = detectMerchantName(in: text, fallback: "日常消费")
        let category = classifyExpenseCategory(in: text)
        return BillPayload(
            amount: amount,
            currency: text.contains("$") && !text.contains("¥") ? "USD" : "CNY",
            merchant: merchant,
            expenseCategory: category,
            transactionDate: extractFirstDate(in: text) ?? .now
        )
    }

    private func detectSchedule(in text: String, hint: MemoryCategory?) -> SchedulePayload? {
        let hasScheduleSignal = text.contains("明天") || text.contains("后天") || text.contains("会议") ||
            text.contains("评审") || text.contains("预约") || text.contains("航班") || text.contains("高铁") ||
            text.contains("开抢") || text.contains("提醒我") || text.contains("见面") || text.contains("周")

        let detectedDate = extractFirstDate(in: text) ?? parseChineseRelativeDate(in: text)
        guard let startDate = detectedDate, (hint == .schedule || hasScheduleSignal) else {
            return nil
        }

        let location = firstMatch(
            patterns: ["(?:在|地点[：:\\s]*)([^，。；\\n]{2,18}(?:会议室|大厦|广场|餐厅|酒店|机场|站|楼|室|园|店))"],
            in: text,
            group: 1
        )
        let title = cleanScheduleTitle(from: text)
        return SchedulePayload(
            eventTitle: title,
            startDate: startDate,
            endDate: startDate.addingTimeInterval(3600),
            location: location,
            notes: text.count > 120 ? String(text.prefix(120)) + "..." : text,
            syncedToCalendar: false,
            syncedToReminders: false
        )
    }

    private func detectContact(in text: String, hint: MemoryCategory?) -> ContactPayload? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.phoneNumber.rawValue)
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let phone = detector?.firstMatch(in: text, options: [], range: range)?.phoneNumber

        let email = firstMatch(patterns: ["([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,})"], in: text, group: 1)
        let hasCardKeyword = text.contains("名片") || text.contains("联系人") || text.contains("电话") || text.contains("邮箱")

        guard hint == .contact || ((phone != nil || email != nil) && hasCardKeyword) else {
            return nil
        }

        let name = firstMatch(patterns: ["(?:姓名|联系人|我是)[：:\\s]*([\\u4e00-\\u9fa5]{2,4}|[A-Za-z ]{2,20})"], in: text, group: 1)
            ?? "新联系人"
        let org = firstMatch(patterns: ["(?:公司|单位|机构)[：:\\s]*([^\\n，。；]{2,24})"], in: text, group: 1)
        return ContactPayload(name: name, phone: phone, email: email, organization: org)
    }

    private func isVideoContent(text: String, url: String?) -> Bool {
        let u = (url ?? "").lowercased()
        if u.contains("bilibili") || u.contains("b23.tv") || u.contains("youtube") || u.contains("youtu.be") || u.contains("douyin") {
            return true
        }
        return text.contains("00:00") || text.contains("章节") || text.contains("b站") || text.contains("哔哩哔哩") || text.contains("youtube") || text.contains("视频时长")
    }

    private func detectVideoSummary(in text: String, url: String?) -> VideoSummaryPayload {
        let lower = (text + " " + (url ?? "")).lowercased()
        let platform: String
        if lower.contains("bilibili") || lower.contains("b站") || lower.contains("哔哩") {
            platform = "哔哩哔哩"
        } else if lower.contains("youtube") || lower.contains("youtu.be") {
            platform = "YouTube"
        } else if lower.contains("抖音") || lower.contains("douyin") {
            platform = "抖音"
        } else if lower.contains("小红书") {
            platform = "小红书视频"
        } else {
            platform = "视频"
        }

        let regex = try? NSRegularExpression(pattern: "(\\d{1,2}:\\d{2})\\s*([^\\n]+)", options: [])
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        var chapters: [VideoChapter] = []

        if let matches = regex?.matches(in: text, options: [], range: nsRange) {
            for m in matches {
                guard let tRange = Range(m.range(at: 1), in: text),
                      let cRange = Range(m.range(at: 2), in: text) else { continue }
                let ts = String(text[tRange])
                let body = String(text[cRange]).trimmingCharacters(in: .whitespaces)
                chapters.append(VideoChapter(timestamp: ts, heading: String(body.prefix(18)), summary: body))
            }
        }

        if chapters.isEmpty {
            let lines = splitKeyPoints(from: text)
            chapters = lines.enumerated().map { idx, line in
                VideoChapter(
                    timestamp: String(format: "%02d:00", idx * 3),
                    heading: "要点 \(idx + 1)",
                    summary: line
                )
            }
        }

        let duration = firstMatch(patterns: ["(\\d{1,2}:\\d{2}(?::\\d{2})?)"], in: text, group: 1)
        return VideoSummaryPayload(platform: platform, durationText: duration, chapters: chapters)
    }

    private func detectStationName(in text: String) -> String {
        let candidates = ["菜鸟驿站", "丰巢快递柜", "丰巢", "兔喜生活", "兔喜", "妈妈驿站", "近邻宝", "顺丰速运"]
        for c in candidates where text.contains(c) {
            return c
        }
        return "快递驿站"
    }

    private func detectMerchantName(in text: String, fallback: String = "商户") -> String {
        let known = [
            "霸王茶姬", "喜茶", "瑞幸咖啡", "瑞幸", "星巴克", "奈雪的茶", "蜜雪冰城",
            "麦当劳", "肯德基", "盒马鲜生", "盒马", "美团", "饿了么", "山姆",
            "滴滴出行", "淘宝", "京东", "拼多多", "Apple", "高铁"
        ]
        for k in known where text.contains(k) {
            return k
        }
        if let first = text.split(separator: "\n").first {
            let cleaned = first.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned.count >= 2 && cleaned.count <= 14 {
                return cleaned
            }
        }
        return fallback
    }

    private func extractMerchantTag(_ name: String) -> String {
        name.components(separatedBy: CharacterSet(charactersIn: " ·-（(")).first ?? name
    }

    private func classifyExpenseCategory(in text: String) -> String {
        BillStatementImporter.classifyFineCategory(in: text)
    }

    private func extractTodos(from text: String) -> [TodoCheckItem] {
        let separators = CharacterSet(charactersIn: "\n。；;，,")
        let pieces = text.components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 3 && $0.count <= 40 }

        var todos: [TodoCheckItem] = []
        let actionHints = ["买", "寄", "发", "整理", "准备", "预约", "提交", "打卡", "记得", "别忘", "带", "交"]
        for p in pieces {
            if actionHints.contains(where: { p.contains($0) }) {
                let cleaned = p
                    .replacingOccurrences(of: "别忘了", with: "")
                    .replacingOccurrences(of: "顺便把", with: "整理")
                    .replacingOccurrences(of: "还有把", with: "")
                    .replacingOccurrences(of: "记得", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if cleaned.count >= 3 {
                    todos.append(TodoCheckItem(text: cleaned, isDone: false))
                }
            }
        }
        return Array(todos.prefix(5))
    }

    private func extractFirstDate(in text: String) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.firstMatch(in: text, options: [], range: range)?.date
    }

    private func parseChineseRelativeDate(in text: String) -> Date? {
        let cal = Calendar.current
        let now = Date()
        var target = now
        if text.contains("明天") {
            target = cal.date(byAdding: .day, value: 1, to: now) ?? now
        } else if text.contains("后天") {
            target = cal.date(byAdding: .day, value: 2, to: now) ?? now
        } else if !text.contains("今天") && !text.contains("今晚") {
            return nil
        }

        if let timeMatch = firstMatch(patterns: ["(\\d{1,2})[:点时](\\d{2})?"], in: text, group: 0) {
            let nums = timeMatch.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
            if var hour = nums.first {
                let minute = nums.count > 1 ? nums[1] : 0
                if (text.contains("下午") || text.contains("晚上") || text.contains("今晚")) && hour < 12 {
                    hour += 12
                }
                return cal.date(bySettingHour: min(23, hour), minute: min(59, minute), second: 0, of: target)
            }
        }
        return cal.date(bySettingHour: 10, minute: 0, second: 0, of: target)
    }

    private func cleanScheduleTitle(from text: String) -> String {
        let firstLine = text.components(separatedBy: CharacterSet(charactersIn: "\n。！")).first ?? text
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 22 ? String(trimmed.prefix(22)) + "..." : trimmed
    }

    private func generateTitle(from text: String, prominent: String?, fallback: String) -> String {
        if let p = prominent?.trimmingCharacters(in: .whitespacesAndNewlines), p.count >= 4, p.count <= 24 {
            return p
        }
        let firstLine = text.components(separatedBy: CharacterSet(charactersIn: "\n。！？"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { $0.count >= 3 })
        if let line = firstLine {
            return line.count > 24 ? String(line.prefix(24)) + "..." : line
        }
        return fallback
    }

    private func generateSummary(from text: String) -> String {
        let compact = text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if compact.count <= 78 { return compact }
        return String(compact.prefix(76)) + "..."
    }

    private func splitKeyPoints(from text: String) -> [String] {
        let lines = text.components(separatedBy: CharacterSet(charactersIn: "\n。；"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 4 }
        return Array(lines.prefix(4).map { $0.count > 48 ? String($0.prefix(48)) + "..." : $0 })
    }

    private func extractKeywords(from text: String, limit: Int) -> [String] {
        let tagger = NLTagger(tagSchemes: [.nameTypeOrLexicalClass])
        tagger.string = text
        var counts: [String: Int] = [:]
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameTypeOrLexicalClass,
            options: [.omitPunctuation, .omitWhitespace]
        ) { tag, range in
            let token = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if token.count >= 2 && token.count <= 8 {
                if tag == .noun || tag == .personalName || tag == .placeName || tag == .organizationName {
                    counts[token, default: 0] += 1
                }
            }
            return true
        }
        return counts.sorted { $0.value > $1.value }.prefix(limit).map(\.key)
    }

    private func matchCollection(
        for category: MemoryCategory,
        text: String,
        collections: [MemoryCollection]
    ) -> MemoryCollection? {
        // 先匹配关键字得分最高
        var best: (MemoryCollection, Int)? = nil
        for col in collections {
            var score = 0
            if col.linkedCategories.contains(category) { score += 2 }
            for kw in col.autoMatchKeywords where text.localizedCaseInsensitiveContains(kw) {
                score += 3
            }
            if score > 0 && (best == nil || score > (best?.1 ?? 0)) {
                best = (col, score)
            }
        }
        return best?.0
    }

    private func rankMemories(query: String, in memories: [MemoryItem]) -> [MemoryItem] {
        let tokens = tokenize(query)
        let embedding = NLEmbedding.wordEmbedding(for: .simplifiedChinese)

        let scored: [(MemoryItem, Double)] = memories.compactMap { item in
            let haystack = "\(item.title) \(item.summary) \(item.rawContent) \(item.tags.joined(separator: " "))"
            var score = 0.0
            if haystack.localizedCaseInsensitiveContains(query) { score += 5.0 }
            for token in tokens {
                if item.title.localizedCaseInsensitiveContains(token) { score += 3.0 }
                if item.tags.contains(where: { $0.localizedCaseInsensitiveContains(token) }) { score += 2.5 }
                if haystack.localizedCaseInsensitiveContains(token) { score += 1.5 }
                if let emb = embedding {
                    for tag in item.tags {
                        let dist = emb.distance(between: token, and: tag)
                        if dist < 1.1 && dist >= 0 {
                            score += max(0, 1.2 - dist)
                        }
                    }
                }
            }
            return score > 0.5 ? (item, score) : nil
        }

        return scored.sorted { $0.1 > $1.1 }.map(\.0)
    }

    private func tokenize(_ text: String) -> [String] {
        let tagger = NLTagger(tagSchemes: [.tokenType])
        tagger.string = text
        var result: [String] = []
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .tokenType, options: [.omitPunctuation, .omitWhitespace]) { _, range in
            let w = String(text[range])
            if w.count >= 1 { result.append(w) }
            return true
        }
        return result.isEmpty ? [text] : result
    }

    private func extractLineContaining(_ keywords: [String], in text: String) -> String? {
        text.components(separatedBy: CharacterSet(charactersIn: "\n。"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { line in keywords.contains(where: { line.contains($0) }) })
    }

    private func firstMatch(patterns: [String], in text: String, group: Int) -> String? {
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: text, options: [], range: nsRange),
                  group < match.numberOfRanges,
                  let range = Range(match.range(at: group), in: text) else {
                continue
            }
            return String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    private func uniqueTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        var output: [String] = []
        for t in tags {
            let trimmed = t.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count >= 2 && !seen.contains(trimmed) {
                seen.insert(trimmed)
                output.append(trimmed)
            }
        }
        return Array(output.prefix(5))
    }
}
