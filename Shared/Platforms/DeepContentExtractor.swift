import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Vision)
import Vision
#endif

// MARK: - 深度抓取聚合结果

public struct EnrichedCaptureBundle: Sendable {
    public var platform: SupportedAppPlatform?
    public var resolvedURL: String?
    public var titleHint: String?
    public var enrichedText: String
    public var downloadedImages: [Data]
    public var prebuiltVideo: VideoSummaryPayload?
    public var prebuiltPlace: PlaceOrDealPayload?
    public var prebuiltProduct: ProductPayload?
    public var sourceMeta: SourceFetchMetadata?
}

// MARK: - 分享口令解包器

public enum ShareTextUnwrapper {
    /// 从小红书、抖音、B站、美团、大众点评、淘宝、小宇宙等分享口令中提取第一条合法 HTTP(S) URL
    public static func extractURL(from text: String) -> String? {
        let pattern = "https?://[A-Za-z0-9\\-._~:/?#\\[\\]@!$&'()*+,;=%]+"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange),
              let range = Range(match.range, in: text) else { return nil }
        var url = String(text[range])
        while let last = url.last, ".,;:!?)]}，。；！？）】」".contains(last) {
            url.removeLast()
        }
        return url
    }

    public static func extractBVID(from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "BV[0-9A-Za-z]{10}", options: []) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange),
              let range = Range(match.range, in: text) else { return nil }
        return String(text[range])
    }

    public static func extractAVID(from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "(?:/video/av|(?<![A-Za-z0-9])av)(\\d{4,12})", options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    public static func extractBilibiliReadID(from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "bilibili\\.com/read/cv(\\d{4,12})", options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    public static func extractHashtags(from text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "#([^#\\s\\[,，。！？]{2,16})", options: []) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: nsRange).compactMap { m in
            guard let r = Range(m.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }

    /// 去除口令中的引导废话，保留真实文案主体
    public static func cleanShareCaption(from text: String) -> String {
        var result = text
        let junkPatterns = [
            "复制此链接，打开Douyin搜索，直接观看视频！",
            "复制本条信息，打开小红书App查看精彩内容！",
            "复制打开抖音，看看",
            "長按復制",
            "长按复制"
        ]
        for j in junkPatterns {
            result = result.replacingOccurrences(of: j, with: "")
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - 截屏二维码检测与多图滚动长截图去重拼接

public enum VisionBarcodeAndStitchHelper {
    /// 通道 3：从截屏内自动检测二维码 URL（海报 / 小程序分享码 / 视频码回源）
    public static func detectBarcodeURL(in images: [Data]) async -> String? {
        #if canImport(Vision) && canImport(UIKit)
        for data in images.prefix(3) {
            guard let uiImage = UIImage(data: data), let cgImage = uiImage.cgImage else { continue }
            if let found = await scanQRCode(in: cgImage) {
                return found
            }
        }
        return nil
        #else
        return nil
        #endif
    }

    #if canImport(Vision)
    private static func scanQRCode(in cgImage: CGImage) async -> String? {
        await withCheckedContinuation { continuation in
            let request = VNDetectBarcodesRequest { req, _ in
                let results = (req.results as? [VNBarcodeObservation]) ?? []
                let urlPayload = results
                    .compactMap(\.payloadStringValue)
                    .first { $0.hasPrefix("http://") || $0.hasPrefix("https://") }
                continuation.resume(returning: urlPayload)
            }
            request.symbologies = [.qr]
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }
    #endif

    /// 通道 4：多张连续滚动截图 OCR 文本智能重叠去重拼接
    public static func stitchOCRTexts(_ pages: [String]) -> String {
        let cleanedPages = pages
            .map { page in
                page.components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            }
            .filter { !$0.isEmpty }

        guard var merged = cleanedPages.first else { return "" }
        guard cleanedPages.count > 1 else { return merged.joined(separator: "\n") }

        for nextPage in cleanedPages.dropFirst() {
            var bestOverlap = 0
            let maxCheck = min(merged.count, nextPage.count, 12)
            if maxCheck > 0 {
                for overlapLen in stride(from: maxCheck, through: 1, by: -1) {
                    let tailSlice = Array(merged.suffix(overlapLen))
                    let headSlice = Array(nextPage.prefix(overlapLen))
                    if tailSlice == headSlice {
                        bestOverlap = overlapLen
                        break
                    }
                }
            }
            if bestOverlap > 0 {
                merged.append(contentsOf: nextPage.dropFirst(bestOverlap))
            } else {
                let tailSet = Set(merged.suffix(6))
                let filtered = nextPage.enumerated().compactMap { idx, line -> String? in
                    if idx < 3 && tailSet.contains(line) && line.count >= 4 {
                        return nil
                    }
                    return line
                }
                merged.append(contentsOf: filtered)
            }
        }
        return merged.joined(separator: "\n")
    }
}

// MARK: - JSON-LD 结构化数据解析结果

private struct StructuredLDResult {
    var title: String?
    var body: String?
    var author: String?
    var images: [String] = []
    var mediaStreamURL: String?
    var telephone: String?
    var cuisine: String?
    var rating: Double?
    var priceRange: String?
    var offerPrice: String?
    var address: String?
}

private enum StructuredWebPageParser {
    static func parseJSONLD(in html: String) -> StructuredLDResult {
        var out = StructuredLDResult()
        let pattern = "<script[^>]+type=[\"']application/ld\\+json[\"'][^>]*>([\\s\\S]*?)</script>"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return out }
        let nsRange = NSRange(html.startIndex..<html.endIndex, in: html)

        for match in regex.matches(in: html, options: [], range: nsRange) {
            guard match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: html) else { continue }
            let raw = String(html[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = raw.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) else { continue }
            consumeLDObject(obj, into: &out)
        }
        return out
    }

    private static func consumeLDObject(_ obj: Any, into out: inout StructuredLDResult) {
        if let list = obj as? [Any] {
            for item in list { consumeLDObject(item, into: &out) }
            return
        }
        guard let dict = obj as? [String: Any] else { return }

        if let graph = dict["@graph"] as? [Any] {
            for node in graph { consumeLDObject(node, into: &out) }
        }

        if out.title == nil {
            out.title = (dict["headline"] as? String) ?? (dict["name"] as? String)
        }
        let bodyCandidate = (dict["articleBody"] as? String)
            ?? (dict["text"] as? String)
            ?? (dict["description"] as? String)
        if let bc = bodyCandidate, bc.count > (out.body?.count ?? 0) {
            out.body = bc
        }

        if out.author == nil {
            if let authorDict = dict["author"] as? [String: Any] {
                out.author = authorDict["name"] as? String
            } else if let authorStr = dict["author"] as? String {
                out.author = authorStr
            } else if let authorArr = dict["author"] as? [[String: Any]], let first = authorArr.first {
                out.author = first["name"] as? String
            }
        }

        if let img = dict["image"] as? String {
            out.images.append(img)
        } else if let imgArr = dict["image"] as? [String] {
            out.images.append(contentsOf: imgArr)
        } else if let imgDict = dict["image"] as? [String: Any], let u = imgDict["url"] as? String {
            out.images.append(u)
        }

        if out.mediaStreamURL == nil {
            if let contentUrl = dict["contentUrl"] as? String, contentUrl.hasPrefix("http") {
                out.mediaStreamURL = contentUrl
            } else if let assoc = dict["associatedMedia"] as? [String: Any], let u = assoc["contentUrl"] as? String {
                out.mediaStreamURL = u
            }
        }

        if out.telephone == nil, let tel = dict["telephone"] as? String, !tel.isEmpty {
            out.telephone = tel
        }
        if out.cuisine == nil {
            if let c = dict["servesCuisine"] as? String { out.cuisine = c }
            else if let cArr = dict["servesCuisine"] as? [String], let first = cArr.first { out.cuisine = first }
        }
        if out.rating == nil, let agg = dict["aggregateRating"] as? [String: Any] {
            if let rv = agg["ratingValue"] as? Double { out.rating = rv }
            else if let rs = agg["ratingValue"] as? String, let rv = Double(rs) { out.rating = rv }
        }
        if out.priceRange == nil, let pr = dict["priceRange"] as? String, !pr.isEmpty {
            out.priceRange = pr
        }
        if out.offerPrice == nil, let offers = dict["offers"] as? [String: Any] {
            if let p = offers["price"] as? String, !p.isEmpty { out.offerPrice = "¥\(p)" }
            else if let p = offers["price"] as? Double { out.offerPrice = String(format: "¥%.2f", p) }
            else if let p = offers["price"] as? Int { out.offerPrice = "¥\(p)" }
        }
        if out.address == nil {
            if let addrStr = dict["address"] as? String, !addrStr.isEmpty {
                out.address = addrStr
            } else if let addrDict = dict["address"] as? [String: Any] {
                let parts = [
                    addrDict["addressRegion"] as? String,
                    addrDict["addressLocality"] as? String,
                    addrDict["streetAddress"] as? String
                ].compactMap { $0 }.filter { !$0.isEmpty }
                if !parts.isEmpty { out.address = parts.joined() }
            }
        }
    }

    /// 安全解码 JSON 字符串值里的 Unicode 与换行转义
    static func decodeJSONEscapedString(_ raw: String) -> String {
        let wrapped = "\"\(raw)\""
        if let data = wrapped.data(using: .utf8),
           let decoded = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? String {
            return decoded
        }
        return raw
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\/", with: "/")
    }

    static func firstMatch(pattern: String, in text: String, group: Int = 1) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = regex.firstMatch(in: text, options: [], range: nsRange),
              m.numberOfRanges > group,
              let r = Range(m.range(at: group), in: text) else { return nil }
        return String(text[r])
    }

    static func allMatches(pattern: String, in text: String, group: Int = 1) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: nsRange).compactMap { m in
            guard m.numberOfRanges > group, let r = Range(m.range(at: group), in: text) else { return nil }
            return String(text[r])
        }
    }
}

// MARK: - 五通道融合深度内容提取器（分享扩展 + GET短链解包 + SSR/JSON-LD + 二维码 + 视频音轨转写与关键帧OCR）

public actor DeepContentExtractor {
    public static let shared = DeepContentExtractor()

    private let session: URLSession
    private let browserUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    public init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 18
        cfg.httpAdditionalHeaders = ["Accept-Language": "zh-CN,zh;q=0.9,en;q=0.8"]
        self.session = URLSession(configuration: cfg)
    }

    public func enrichCaptureInput(
        _ input: MemoryCaptureInput,
        ocrText: String,
        settings: AIEngineSettings
    ) async -> EnrichedCaptureBundle {
        var combinedSeedText = [
            input.text.trimmingCharacters(in: .whitespacesAndNewlines),
            ocrText.trimmingCharacters(in: .whitespacesAndNewlines)
        ].filter { !$0.isEmpty }.joined(separator: "\n")

        let requireOnDevice = (settings.mode == .onDeviceOnly)

        // 0. 若直接传入了本地视频 / 录屏 / 音频文件（Share Extension 分享视频或相册选视频），优先抽取完整语音逐字稿与关键帧字幕 OCR
        if let localMedia = input.mediaFileURL,
           let mediaKnowledge = await VideoAudioTranscriber.shared.extractKnowledge(
               localFileURL: localMedia,
               remoteStreamURL: nil,
               requireOnDevice: requireOnDevice
           ) {
            let platform = PlatformDetector.detect(url: input.sourceURL, text: combinedSeedText) ?? .localVideoRecording
            let assembled = [
                combinedSeedText.isEmpty ? nil : combinedSeedText,
                mediaKnowledge.fullTranscript.map { "\n语音口播逐字稿：\n\($0)" },
                mediaKnowledge.keyframeOCRText.map { "\n画面关键帧字幕 OCR：\n\($0)" }
            ].compactMap { $0 }.joined(separator: "\n")

            let video = VideoSummaryPayload(
                platform: platform.displayName,
                durationText: mediaKnowledge.durationText,
                fullTranscript: mediaKnowledge.fullTranscript ?? mediaKnowledge.keyframeOCRText,
                chapters: mediaKnowledge.chapters.isEmpty
                    ? [VideoChapter(timestamp: "00:00", seconds: 0, heading: "视频核心", summary: String(assembled.prefix(80)))]
                    : mediaKnowledge.chapters
            )

            return EnrichedCaptureBundle(
                platform: platform,
                resolvedURL: input.sourceURL,
                titleHint: mediaKnowledge.chapters.first?.heading,
                enrichedText: assembled,
                downloadedImages: mediaKnowledge.keyframeImages,
                prebuiltVideo: video,
                prebuiltPlace: nil,
                prebuiltProduct: nil,
                sourceMeta: SourceFetchMetadata(
                    platformRaw: platform.rawValue,
                    isFullContentFetched: mediaKnowledge.fullTranscript != nil || mediaKnowledge.keyframeOCRText != nil,
                    fetchedImageCount: mediaKnowledge.keyframeImages.count,
                    fetchMethodDescription: "原生音视频解析：\(mediaKnowledge.methodNote)",
                    deepLinkURL: input.sourceURL
                )
            )
        }

        // 1. 提取 URL（来源 URL > 文本口令 URL > 截屏二维码 URL）
        var candidateURL = input.sourceURL
        if candidateURL?.isEmpty ?? true {
            candidateURL = ShareTextUnwrapper.extractURL(from: combinedSeedText)
        }
        if (candidateURL?.isEmpty ?? true), !input.allImages.isEmpty {
            candidateURL = await VisionBarcodeAndStitchHelper.detectBarcodeURL(in: input.allImages)
        }

        // 2. 自动识别来源应用平台
        let initialPlatform = PlatformDetector.detect(url: candidateURL, text: combinedSeedText)

        // 若用户关闭原帖深抓开关，则仅返回本地文本与二维码线索
        guard settings.allowSourceLinkDeepFetch else {
            return EnrichedCaptureBundle(
                platform: initialPlatform,
                resolvedURL: candidateURL,
                titleHint: nil,
                enrichedText: combinedSeedText,
                downloadedImages: [],
                prebuiltVideo: nil,
                prebuiltPlace: nil,
                prebuiltProduct: nil,
                sourceMeta: initialPlatform.map {
                    SourceFetchMetadata(
                        platformRaw: $0.rawValue,
                        isFullContentFetched: false,
                        fetchedImageCount: input.allImages.count,
                        fetchMethodDescription: "已关闭原帖深抓开关，仅使用本地 OCR 与口令文本"
                    )
                }
            )
        }

        // 3. 短链 GET 重定向 + canonical/JS/meta refresh 解包（修复 b23.tv / xhslink / v.douyin / dpurl / m.tb.cn 拒绝 HEAD 的问题）
        var finalURL = candidateURL
        if let raw = candidateURL, raw.hasPrefix("http") {
            finalURL = await resolveRedirectURL(raw) ?? raw
        }

        let platform = PlatformDetector.detect(url: finalURL, text: combinedSeedText) ?? initialPlatform

        // 4. 若用户在设置中填入了自建开源媒体解析网关，优先尝试调用
        if !settings.customMediaParserEndpoint.trimmingCharacters(in: .whitespaces).isEmpty,
           let target = finalURL,
           let parsed = await fetchViaCustomParser(
               endpoint: settings.customMediaParserEndpoint,
               targetURL: target,
               platform: platform,
               requireOnDevice: requireOnDevice
           ) {
            return parsed
        }

        // 5. 按平台执行官方公开 API / SSR Hydration JSON / JSON-LD / 原生音视频转写
        if let platform {
            switch platform {
            case .bilibili:
                let scanText = (finalURL ?? "") + "\n" + combinedSeedText
                if let cvid = ShareTextUnwrapper.extractBilibiliReadID(from: scanText),
                   let res = await fetchBilibiliArticle(cvid: cvid, sourceURL: finalURL ?? "https://www.bilibili.com/read/cv\(cvid)", fallbackText: combinedSeedText) {
                    return res
                }
                if let bvid = ShareTextUnwrapper.extractBVID(from: scanText),
                   let res = await fetchBilibili(bvid: bvid, aid: nil, fallbackText: combinedSeedText, sourceURL: finalURL) {
                    return res
                }
                if let aid = ShareTextUnwrapper.extractAVID(from: scanText),
                   let res = await fetchBilibili(bvid: nil, aid: aid, fallbackText: combinedSeedText, sourceURL: finalURL) {
                    return res
                }
            case .wechatOfficial:
                if let urlStr = finalURL, let res = await fetchWeChatArticle(urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .xiaohongshu:
                if let urlStr = finalURL, let res = await fetchXiaohongshu(urlString: urlStr, fallbackText: combinedSeedText, requireOnDevice: requireOnDevice) {
                    return res
                }
            case .douyin, .kuaishou, .wechatChannels:
                if let urlStr = finalURL, let res = await fetchShortVideo(platform: platform, urlString: urlStr, fallbackText: combinedSeedText, requireOnDevice: requireOnDevice) {
                    return res
                }
            case .xiaoyuzhouPodcast:
                if let urlStr = finalURL, let res = await fetchPodcastEpisode(urlString: urlStr, fallbackText: combinedSeedText, requireOnDevice: requireOnDevice) {
                    return res
                }
            case .youtube:
                if let urlStr = finalURL, let res = await fetchYouTube(urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .meituan, .eleme, .dianping, .amap, .baiduMap:
                if let res = await fetchLocalLife(platform: platform, urlString: finalURL, fallbackText: combinedSeedText) {
                    return res
                }
            case .taobao, .jd, .pinduoduo, .dewu, .vipshop, .xianyu:
                if let res = await fetchEcommerceProduct(platform: platform, urlString: finalURL, fallbackText: combinedSeedText) {
                    return res
                }
            case .zhihu, .weibo, .douban, .toutiao, .techMedia, .genericWeb:
                if let urlStr = finalURL, let res = await fetchGenericArticle(platform: platform, urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .studyQuiz:
                let cleaned = ShareTextUnwrapper.cleanShareCaption(from: combinedSeedText)
                return EnrichedCaptureBundle(
                    platform: .studyQuiz,
                    resolvedURL: finalURL,
                    titleHint: "错题笔记整理",
                    enrichedText: cleaned,
                    downloadedImages: [],
                    prebuiltVideo: nil,
                    prebuiltPlace: nil,
                    prebuiltProduct: nil,
                    sourceMeta: SourceFetchMetadata(
                        platformRaw: SupportedAppPlatform.studyQuiz.rawValue,
                        isFullContentFetched: true,
                        fetchedImageCount: input.allImages.count,
                        fetchMethodDescription: "题库错题结构化整理（保留题干/答案/解析）",
                        deepLinkURL: finalURL
                    )
                )
            default:
                break
            }
        }

        // 回退：保留口令文案与本地截图 OCR（即使目标页需登录或网络不可达也优雅入库）
        if combinedSeedText.isEmpty, let url = finalURL {
            combinedSeedText = url
        }
        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: finalURL,
            titleHint: nil,
            enrichedText: ShareTextUnwrapper.cleanShareCaption(from: combinedSeedText),
            downloadedImages: [],
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: platform.map {
                SourceFetchMetadata(
                    platformRaw: $0.rawValue,
                    isFullContentFetched: false,
                    fetchedImageCount: input.allImages.count,
                    fetchMethodDescription: "已保留分享口令与截屏 OCR（若原帖需登录态，可传多张连续截图或分享录屏转写）",
                    deepLinkURL: finalURL
                )
            }
        )
    }

    // MARK: - B站公开 API（BV / AV 号完整简介 + 分 P 章节 + 官方章节 + 公开 CC/AI 字幕稿）

    private func fetchBilibili(bvid: String?, aid: String?, fallbackText: String, sourceURL: String?) async -> EnrichedCaptureBundle? {
        let query: String
        if let bvid { query = "bvid=\(bvid)" }
        else if let aid { query = "aid=\(aid)" }
        else { return nil }

        guard let viewURL = URL(string: "https://api.bilibili.com/x/web-interface/view?\(query)") else { return nil }
        guard let data = await httpGet(viewURL, referer: "https://www.bilibili.com/"),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["code"] as? Int) == 0,
              let info = root["data"] as? [String: Any] else {
            return nil
        }

        let resolvedBVID = (info["bvid"] as? String) ?? bvid ?? ""
        let title = (info["title"] as? String) ?? "B站视频"
        let desc = (info["desc"] as? String) ?? ""
        let owner = (info["owner"] as? [String: Any])?["name"] as? String
        let durationSec = info["duration"] as? Int ?? 0
        let cid = info["cid"] as? Int ?? 0
        let picURL = info["pic"] as? String

        var chapters: [VideoChapter] = []
        var transcriptLines: [String] = []

        if cid > 0, !resolvedBVID.isEmpty,
           let playerURL = URL(string: "https://api.bilibili.com/x/player/v2?bvid=\(resolvedBVID)&cid=\(cid)") {
            if let pData = await httpGet(playerURL, referer: "https://www.bilibili.com/video/\(resolvedBVID)"),
               let pRoot = try? JSONSerialization.jsonObject(with: pData) as? [String: Any],
               let pDataObj = pRoot["data"] as? [String: Any] {
                if let viewPoints = pDataObj["view_points"] as? [[String: Any]] {
                    for vp in viewPoints.prefix(12) {
                        let from = vp["from"] as? Int ?? 0
                        let content = (vp["content"] as? String) ?? "章节要点"
                        chapters.append(
                            VideoChapter(timestamp: formatSeconds(from), seconds: from, heading: content, summary: content)
                        )
                    }
                }
                if let subObj = pDataObj["subtitle"] as? [String: Any] {
                    let subList = (subObj["subtitles"] as? [[String: Any]]) ?? []
                    let aiSubList = (subObj["ai_subtitle"] as? [[String: Any]]) ?? []
                    let allSubs = subList + aiSubList
                    if let firstSub = allSubs.first, var subURLStr = firstSub["subtitle_url"] as? String {
                        if subURLStr.hasPrefix("//") { subURLStr = "https:" + subURLStr }
                        if let subURL = URL(string: subURLStr),
                           let sData = await httpGet(subURL, referer: "https://www.bilibili.com/"),
                           let sRoot = try? JSONSerialization.jsonObject(with: sData) as? [String: Any],
                           let body = sRoot["body"] as? [[String: Any]] {
                            for line in body.prefix(180) {
                                let fromSec = Int(line["from"] as? Double ?? 0)
                                let text = (line["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                                if !text.isEmpty {
                                    transcriptLines.append("[\(formatSeconds(fromSec))] \(text)")
                                }
                            }
                        }
                    }
                }
            }
        }

        // 若无官方章节，依次尝试简介时间戳与多 P 分集列表
        if chapters.isEmpty {
            chapters = extractTimestampChapters(from: desc + "\n" + fallbackText)
        }
        if chapters.isEmpty, let pages = info["pages"] as? [[String: Any]], pages.count > 1 {
            var acc = 0
            for p in pages.prefix(10) {
                let partTitle = (p["part"] as? String) ?? "分集"
                let dur = p["duration"] as? Int ?? 0
                chapters.append(VideoChapter(timestamp: formatSeconds(acc), seconds: acc, heading: String(partTitle.prefix(18)), summary: partTitle))
                acc += dur
            }
        }
        if chapters.isEmpty {
            chapters = [VideoChapter(timestamp: "00:00", seconds: 0, heading: "视频核心", summary: desc.isEmpty ? title : String(desc.prefix(80)))]
        }

        var downloaded: [Data] = []
        if let picURL, let imgData = await downloadImage(urlString: picURL, referer: "https://www.bilibili.com/") {
            downloaded.append(imgData)
        }

        let fullTranscript = transcriptLines.isEmpty ? nil : transcriptLines.joined(separator: "\n")
        let assembled = [
            "【B站视频】\(title)",
            owner.map { "UP主：\($0)" },
            "时长：\(formatSeconds(durationSec))",
            desc.isEmpty ? nil : "\n完整简介：\n\(desc)",
            fullTranscript.map { "\nCC/AI 字幕逐字稿：\n\($0)" }
        ].compactMap { $0 }.joined(separator: "\n")

        let canonical = resolvedBVID.isEmpty ? sourceURL : "https://www.bilibili.com/video/\(resolvedBVID)"
        let video = VideoSummaryPayload(
            platform: "哔哩哔哩",
            durationText: durationSec > 0 ? formatSeconds(durationSec) : nil,
            author: owner,
            fullTranscript: fullTranscript,
            bvid: resolvedBVID.isEmpty ? nil : resolvedBVID,
            chapters: chapters
        )

        return EnrichedCaptureBundle(
            platform: .bilibili,
            resolvedURL: canonical ?? sourceURL,
            titleHint: title,
            enrichedText: assembled,
            downloadedImages: downloaded,
            prebuiltVideo: video,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.bilibili.rawValue,
                authorName: owner,
                isFullContentFetched: fullTranscript != nil || !desc.isEmpty,
                fetchedImageCount: downloaded.count,
                fetchMethodDescription: fullTranscript != nil ? "B站公开接口：已抓取简介 + 完整 CC/AI 字幕 + 章节" : "B站公开接口：已抓取完整简介、章节与封面",
                deepLinkURL: resolvedBVID.isEmpty ? canonical : "bilibili://video/\(resolvedBVID)"
            )
        )
    }

    // MARK: - B站专栏文章（cv 号全文 + 配图）

    private func fetchBilibiliArticle(cvid: String, sourceURL: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: "https://www.bilibili.com/read/cv\(cvid)"),
              let data = await httpGet(url, referer: "https://www.bilibili.com/"),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let ld = StructuredWebPageParser.parseJSONLD(in: html)
        let title = ld.title ?? extractMetaContent(html: html, names: ["og:title", "title"])
        let author = ld.author ?? extractMetaContent(html: html, names: ["author"])
        let bodyRaw = extractRegex(pattern: "class=\"[^\"]*article-holder[^\"]*\"[^>]*>([\\s\\S]*?)</div", in: html)
            ?? ld.body
            ?? extractMetaContent(html: html, names: ["og:description", "description"])
            ?? fallbackText
        let bodyText = cleanHTML(bodyRaw)
        let imgURLs = ld.images + extractAllMetaContents(html: html, name: "og:image")
        let images = await downloadImages(Array(Set(imgURLs)).prefix(6).map { $0 }, referer: "https://www.bilibili.com/")

        let finalText = [title, author.map { "UP主：\($0)" }, bodyText].compactMap { $0 }.joined(separator: "\n\n")
        return EnrichedCaptureBundle(
            platform: .bilibili,
            resolvedURL: sourceURL,
            titleHint: title,
            enrichedText: finalText,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.bilibili.rawValue,
                authorName: author,
                isFullContentFetched: bodyText.count > 80,
                fetchedImageCount: images.count,
                fetchMethodDescription: "B站专栏全文与配图提取",
                deepLinkURL: sourceURL
            )
        )
    }

    // MARK: - 微信公众号文章（#js_content 全文 + 多图）

    private func fetchWeChatArticle(urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let title = extractMetaContent(html: html, names: ["og:title", "twitter:title"])
        let author = extractMetaContent(html: html, names: ["author", "og:article:author"])
            ?? extractRegex(pattern: "id=\"js_name\"[^>]*>\\s*([^<]+)", in: html)
        let bodyRaw = extractWeChatJSContent(in: html) ?? extractMetaContent(html: html, names: ["og:description", "description"]) ?? fallbackText
        let bodyText = cleanHTML(bodyRaw)

        let imgURLs = extractAllMatches(pattern: "data-src=\"(https://mmbiz\\.qpic\\.cn[^\"]+)\"", in: html)
        let images = await downloadImages(Array(imgURLs.prefix(6)), referer: "https://mp.weixin.qq.com/")

        let finalText = [title, author.map { "公众号：\($0)" }, bodyText].compactMap { $0 }.joined(separator: "\n\n")
        return EnrichedCaptureBundle(
            platform: .wechatOfficial,
            resolvedURL: urlString,
            titleHint: title,
            enrichedText: finalText,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.wechatOfficial.rawValue,
                authorName: author,
                isFullContentFetched: bodyText.count > 80,
                fetchedImageCount: images.count,
                fetchMethodDescription: "微信公众号公开页面全文与正文配图提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 小红书笔记（SSR window.__INITIAL_STATE__ 完整正文 + 9张原图 + 视频笔记口播转写）

    private func fetchXiaohongshu(
        urlString: String,
        fallbackText: String,
        requireOnDevice: Bool
    ) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let ld = StructuredWebPageParser.parseJSONLD(in: html)
        let ogTitle = ld.title ?? extractMetaContent(html: html, names: ["og:title", "title"])
        let ogDesc = extractMetaContent(html: html, names: ["og:description", "description"])

        // 解析公开 SSR window.__INITIAL_STATE__（仅读取公开页内嵌数据，不绕过登录）
        var ssrDesc: String? = nil
        var ssrAuthor: String? = nil
        var ssrImages: [String] = []
        var videoStreamURL: String? = ld.mediaStreamURL ?? extractMetaContent(html: html, names: ["og:video", "og:video:url"])

        if let stateRange = html.range(of: "window.__INITIAL_STATE__") {
            let tail = String(html[stateRange.upperBound...].prefix(120_000))
            if let descRaw = StructuredWebPageParser.firstMatch(pattern: "\"desc\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)\"", in: tail) {
                let decoded = StructuredWebPageParser.decodeJSONEscapedString(descRaw)
                if decoded.count > (ogDesc?.count ?? 0) { ssrDesc = decoded }
            }
            if let nickRaw = StructuredWebPageParser.firstMatch(pattern: "\"nickname\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)\"", in: tail) {
                ssrAuthor = StructuredWebPageParser.decodeJSONEscapedString(nickRaw)
            }
            let xhsImgs = StructuredWebPageParser.allMatches(pattern: "\"urlDefault\"\\s*:\\s*\"(https?:\\\\?/\\\\?/[^\"\\\\]+xhscdn\\.com[^\"\\\\]+)\"", in: tail)
                .map { StructuredWebPageParser.decodeJSONEscapedString($0) }
            ssrImages.append(contentsOf: xhsImgs)

            if videoStreamURL == nil,
               let masterRaw = StructuredWebPageParser.firstMatch(pattern: "\"masterUrl\"\\s*:\\s*\"(https?:\\\\?/\\\\?/[^\"\\\\]+\\.mp4[^\"\\\\]*)\"", in: tail) {
                videoStreamURL = StructuredWebPageParser.decodeJSONEscapedString(masterRaw)
            }
        }

        let ogImages = extractAllMetaContents(html: html, name: "og:image")
        let allImageURLs = Array(NSOrderedSet(array: ssrImages + ld.images + ogImages)).compactMap { $0 as? String }
        var images = await downloadImages(Array(allImageURLs.prefix(9)), referer: "https://www.xiaohongshu.com/")

        var videoPayload: VideoSummaryPayload? = nil
        var transcriptSection: String? = nil
        var methodDetail = "小红书公开页面 SSR/OpenGraph 全文与 \(images.count) 张原图提取"

        if let vURL = videoStreamURL,
           let media = await VideoAudioTranscriber.shared.extractKnowledge(
               localFileURL: nil,
               remoteStreamURL: vURL,
               referer: "https://www.xiaohongshu.com/",
               requireOnDevice: requireOnDevice
           ) {
            images.append(contentsOf: media.keyframeImages)
            transcriptSection = [
                media.fullTranscript.map { "视频口播逐字稿：\n\($0)" },
                media.keyframeOCRText.map { "关键帧字幕 OCR：\n\($0)" }
            ].compactMap { $0 }.joined(separator: "\n\n")
            videoPayload = VideoSummaryPayload(
                platform: "小红书视频",
                durationText: media.durationText,
                author: ssrAuthor ?? ld.author,
                fullTranscript: media.fullTranscript ?? media.keyframeOCRText,
                chapters: media.chapters
            )
            methodDetail = "小红书视频笔记：已提取完整正文 + \(media.methodNote)"
        }

        let fullBody = ssrDesc ?? ld.body ?? ogDesc
        let bodyParts = [
            ogTitle,
            (ssrAuthor ?? ld.author).map { "作者：\($0)" },
            fullBody,
            transcriptSection,
            ShareTextUnwrapper.cleanShareCaption(from: fallbackText)
        ].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }

        let merged = Array(NSOrderedSet(array: bodyParts)).compactMap { $0 as? String }.joined(separator: "\n\n")
        let fetchedFull = (fullBody?.count ?? 0) > 20 || !images.isEmpty || videoPayload != nil

        return EnrichedCaptureBundle(
            platform: .xiaohongshu,
            resolvedURL: urlString,
            titleHint: ogTitle,
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: Array(images.prefix(9)),
            prebuiltVideo: videoPayload,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.xiaohongshu.rawValue,
                authorName: ssrAuthor ?? ld.author,
                isFullContentFetched: fetchedFull,
                fetchedImageCount: min(images.count, 9),
                fetchMethodDescription: fetchedFull ? methodDetail : "受登录态限制，已保留分享口令与截屏 OCR（也可分享录屏转写）",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 抖音 / 快手 / 微信视频号短视频（公开元数据 + 直链口播转写/关键帧 OCR）

    private func fetchShortVideo(
        platform: SupportedAppPlatform,
        urlString: String,
        fallbackText: String,
        requireOnDevice: Bool
    ) async -> EnrichedCaptureBundle? {
        var ogTitle: String? = nil
        var ogDesc: String? = nil
        var author: String? = nil
        var images: [Data] = []
        var videoStreamURL: String? = nil

        if let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            let ld = StructuredWebPageParser.parseJSONLD(in: html)
            ogTitle = ld.title ?? extractMetaContent(html: html, names: ["og:title"])
            ogDesc = ld.body ?? extractMetaContent(html: html, names: ["og:description", "description"])
            author = ld.author
            videoStreamURL = ld.mediaStreamURL ?? extractMetaContent(html: html, names: ["og:video", "og:video:url"])
            let imgURLs = ld.images + extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(imgURLs.prefix(3)), referer: urlString)
        }

        let caption = ShareTextUnwrapper.cleanShareCaption(from: fallbackText)
        var mediaKnowledge: VideoMediaKnowledge? = nil
        if let stream = videoStreamURL {
            mediaKnowledge = await VideoAudioTranscriber.shared.extractKnowledge(
                localFileURL: nil,
                remoteStreamURL: stream,
                referer: urlString,
                requireOnDevice: requireOnDevice
            )
            if let mk = mediaKnowledge {
                images.append(contentsOf: mk.keyframeImages)
            }
        }

        let merged = [
            ogTitle,
            ogDesc,
            caption.isEmpty ? nil : caption,
            mediaKnowledge?.fullTranscript.map { "\n语音口播逐字稿：\n\($0)" },
            mediaKnowledge?.keyframeOCRText.map { "\n画面字幕 OCR：\n\($0)" }
        ]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        var chapters = mediaKnowledge?.chapters ?? []
        if chapters.isEmpty { chapters = extractTimestampChapters(from: merged) }
        if chapters.isEmpty {
            chapters = [VideoChapter(timestamp: "00:00", seconds: 0, heading: "视频文案", summary: String(merged.prefix(80)))]
        }

        let video = VideoSummaryPayload(
            platform: platform.displayName,
            durationText: mediaKnowledge?.durationText,
            author: author,
            fullTranscript: mediaKnowledge?.fullTranscript ?? mediaKnowledge?.keyframeOCRText,
            chapters: chapters
        )

        let methodNote = mediaKnowledge != nil
            ? "\(platform.displayName)已提取文案 + \(mediaKnowledge!.methodNote)"
            : "\(platform.displayName)口令文案与公开元数据提取（可分享录屏或配置解析网关获完整逐字稿）"

        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: urlString,
            titleHint: ogTitle,
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: Array(images.prefix(6)),
            prebuiltVideo: video,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform.rawValue,
                authorName: author,
                isFullContentFetched: mediaKnowledge != nil || (ogDesc?.count ?? 0) > 15,
                fetchedImageCount: min(images.count, 6),
                fetchMethodDescription: methodNote,
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 小宇宙 / 播客（__NEXT_DATA__ Shownotes 全文 + 音频直链转写）

    private func fetchPodcastEpisode(
        urlString: String,
        fallbackText: String,
        requireOnDevice: Bool
    ) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let ld = StructuredWebPageParser.parseJSONLD(in: html)
        var title = ld.title ?? extractMetaContent(html: html, names: ["og:title", "title"])
        var author = ld.author
        var shownotes: String? = ld.body ?? extractMetaContent(html: html, names: ["og:description", "description"])
        var audioURL: String? = ld.mediaStreamURL ?? extractMetaContent(html: html, names: ["og:audio", "og:audio:url"])
        var durationSec: Int? = nil

        if let nextRaw = extractRegex(pattern: "<script[^>]+id=\"__NEXT_DATA__\"[^>]*>([\\s\\S]*?)</script>", in: html),
           let nextData = nextRaw.data(using: .utf8),
           let nextJSON = try? JSONSerialization.jsonObject(with: nextData) as? [String: Any],
           let props = nextJSON["props"] as? [String: Any],
           let pageProps = props["pageProps"] as? [String: Any],
           let ep = pageProps["episode"] as? [String: Any] {
            if let t = ep["title"] as? String { title = t }
            if let sn = ep["shownotes"] as? String { shownotes = cleanHTML(sn) }
            if let dur = ep["duration"] as? Int { durationSec = dur }
            if let pod = ep["podcast"] as? [String: Any], let pn = pod["title"] as? String { author = pn }
            if audioURL == nil, let enc = ep["enclosure"] as? [String: Any], let eu = enc["url"] as? String { audioURL = eu }
        }

        let ogImgs = ld.images + extractAllMetaContents(html: html, name: "og:image")
        let images = await downloadImages(Array(ogImgs.prefix(2)), referer: urlString)

        var mediaKnowledge: VideoMediaKnowledge? = nil
        if let aURL = audioURL {
            mediaKnowledge = await VideoAudioTranscriber.shared.extractKnowledge(
                localFileURL: nil,
                remoteStreamURL: aURL,
                referer: urlString,
                requireOnDevice: requireOnDevice
            )
        }

        let merged = [
            title,
            author.map { "播客：\($0)" },
            shownotes.map { "\nShownotes 全文：\n\($0)" },
            mediaKnowledge?.fullTranscript.map { "\n音频口播逐字稿：\n\($0)" },
            fallbackText.isEmpty ? nil : fallbackText
        ].compactMap { $0 }.joined(separator: "\n")

        var chapters = mediaKnowledge?.chapters ?? []
        if chapters.isEmpty { chapters = extractTimestampChapters(from: shownotes ?? fallbackText) }
        if chapters.isEmpty {
            chapters = [VideoChapter(timestamp: "00:00", seconds: 0, heading: "单集要点", summary: title ?? "播客节目")]
        }

        let finalDur = durationSec ?? mediaKnowledge?.durationSeconds
        let video = VideoSummaryPayload(
            platform: "小宇宙播客",
            durationText: finalDur.map { formatSeconds($0) },
            author: author,
            fullTranscript: mediaKnowledge?.fullTranscript ?? shownotes,
            chapters: chapters
        )

        return EnrichedCaptureBundle(
            platform: .xiaoyuzhouPodcast,
            resolvedURL: urlString,
            titleHint: title,
            enrichedText: merged,
            downloadedImages: images,
            prebuiltVideo: video,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.xiaoyuzhouPodcast.rawValue,
                authorName: author,
                isFullContentFetched: (shownotes?.count ?? 0) > 60 || mediaKnowledge?.fullTranscript != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: mediaKnowledge?.fullTranscript != nil ? "小宇宙 Shownotes 全文 + 音频口播逐字稿" : "小宇宙 Shownotes 全文与章节提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - YouTube

    private func fetchYouTube(urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        var title: String? = nil
        var author: String? = nil
        var images: [Data] = []

        if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let oembedURL = URL(string: "https://www.youtube.com/oembed?url=\(encoded)&format=json"),
           let data = await httpGet(oembedURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            title = json["title"] as? String
            author = json["author_name"] as? String
            if let thumb = json["thumbnail_url"] as? String, let imgData = await downloadImage(urlString: thumb) {
                images.append(imgData)
            }
        }

        let merged = [title, author.map { "频道：\($0)" }, fallbackText].compactMap { $0 }.joined(separator: "\n")
        let chapters = extractTimestampChapters(from: fallbackText)
        let video = VideoSummaryPayload(
            platform: "YouTube",
            author: author,
            chapters: chapters.isEmpty ? [VideoChapter(timestamp: "00:00", seconds: 0, heading: "核心内容", summary: title ?? "YouTube 视频")] : chapters
        )

        return EnrichedCaptureBundle(
            platform: .youtube,
            resolvedURL: urlString,
            titleHint: title,
            enrichedText: merged,
            downloadedImages: images,
            prebuiltVideo: video,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.youtube.rawValue,
                authorName: author,
                isFullContentFetched: title != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: "YouTube oEmbed 公开元数据与缩略图提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 美团 / 饿了么 / 大众点评 / 高德 / 百度地图（含商家电话与菜系精确提取）

    private func fetchLocalLife(platform: SupportedAppPlatform, urlString: String?, fallbackText: String) async -> EnrichedCaptureBundle? {
        var pageTitle: String? = nil
        var pageDesc: String? = nil
        var images: [Data] = []
        var ld = StructuredLDResult()

        if let urlString, let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            ld = StructuredWebPageParser.parseJSONLD(in: html)
            pageTitle = ld.title ?? extractMetaContent(html: html, names: ["og:title", "title"])
            pageDesc = ld.body ?? extractMetaContent(html: html, names: ["og:description", "description"])
            let ogImgs = ld.images + extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(ogImgs.prefix(3)), referer: urlString)
        }

        let merged = [pageTitle, pageDesc, ShareTextUnwrapper.cleanShareCaption(from: fallbackText)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        let shopName = pageTitle?.components(separatedBy: CharacterSet(charactersIn: "-_|")).first?.trimmingCharacters(in: .whitespaces)
            ?? extractRegex(pattern: "(?:店名|商户|餐厅|推荐)[：:\\s]*([^\\n，。]+)", in: merged)
            ?? (merged.components(separatedBy: .newlines).first.map { String($0.prefix(18)) } ?? platform.displayName)
        let rating = ld.rating ?? extractRegex(pattern: "([3-5]\\.[0-9])\\s*分", in: merged).flatMap(Double.init)
        let priceText = ld.priceRange
            ?? extractRegex(pattern: "((?:人均|团购|套餐)[^\\n，。]{1,18})", in: merged)
            ?? extractRegex(pattern: "([¥￥]\\s*\\d+(?:\\.\\d{1,2})?)", in: merged)
        let address = ld.address ?? extractRegex(pattern: "(?:地址|位于)[：:\\s]*([^\\n。]{4,40})", in: merged)
        let hours = extractRegex(pattern: "(?:营业时间)[：:\\s]*([0-9]{1,2}:[0-9]{2}\\s*[-~至]\\s*[0-9]{1,2}:[0-9]{2})", in: merged)
        let phone = ld.telephone
            ?? extractRegex(pattern: "(?:电话|致电|热线|联系方式)[：:\\s]*([0-9\\-]{7,15})", in: merged)
            ?? extractRegex(pattern: "((?:0\\d{2,3}-?\\d{7,8})|(?:400-?\\d{3}-?\\d{4})|(?:1[3-9]\\d{9}))", in: merged)
        let cuisineKeywords = ["杭帮菜", "火锅", "川菜", "日料", "粤菜", "烧烤", "西餐", "咖啡厅", "面包甜点", "江浙菜", "湘菜", "本帮菜", "奶茶饮品"]
        let cuisine = ld.cuisine ?? cuisineKeywords.first(where: { merged.contains($0) })
        let recLine = extractRegex(pattern: "(?:推荐菜|招牌|必点)[：:\\s]*([^\\n。]+)", in: merged)
        let highlights = recLine?.components(separatedBy: CharacterSet(charactersIn: "、,，/ "))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count >= 2 } ?? []

        let place = PlaceOrDealPayload(
            shopName: shopName,
            platformName: platform.displayName,
            rating: rating,
            priceText: priceText,
            address: address,
            businessHours: hours,
            phoneNumber: phone,
            categoryOrCuisine: cuisine,
            highlights: Array(highlights.prefix(6))
        )

        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: urlString,
            titleHint: "\(shopName)（\(platform.displayName)）",
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: place,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform.rawValue,
                isFullContentFetched: pageDesc != nil || rating != nil || address != nil || phone != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName)门店/团购/电话精确提取（支持一键拨打与地图导航）",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 淘宝 / 京东 / 拼多多 / 得物 / 唯品会 / 闲鱼 商品好物卡片

    private func fetchEcommerceProduct(platform: SupportedAppPlatform, urlString: String?, fallbackText: String) async -> EnrichedCaptureBundle? {
        var pageTitle: String? = nil
        var pageDesc: String? = nil
        var images: [Data] = []
        var ld = StructuredLDResult()

        if let urlString, let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            ld = StructuredWebPageParser.parseJSONLD(in: html)
            pageTitle = ld.title ?? extractMetaContent(html: html, names: ["og:title"])
            pageDesc = ld.body ?? extractMetaContent(html: html, names: ["og:description", "description"])
            let ogImgs = ld.images + extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(ogImgs.prefix(3)), referer: urlString)
        }

        let merged = [pageTitle, pageDesc, ShareTextUnwrapper.cleanShareCaption(from: fallbackText)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        let name = pageTitle ?? (merged.components(separatedBy: .newlines).first.map { String($0.prefix(28)) } ?? "好物商品")
        let price = ld.offerPrice ?? extractRegex(pattern: "([¥￥]\\s*\\d+(?:\\.\\d{1,2})?)", in: merged)
        let promo = extractRegex(pattern: "((?:立减|补贴|满减|券后|到手)[^\\n，。]{1,18})", in: merged)

        let product = ProductPayload(
            productName: name,
            priceText: price,
            shopName: platform.displayName,
            platformName: platform.displayName,
            specsOrPromo: promo
        )

        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: urlString,
            titleHint: name,
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: product,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform.rawValue,
                isFullContentFetched: pageTitle != nil || ld.offerPrice != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName)商品 JSON-LD / 口令与价格优惠提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 知乎 / 微博 / 豆瓣 / 今日头条 / 少数派 / 36氪 / 通用网页正文（SSR + JSON-LD + <article>）

    private func fetchGenericArticle(platform: SupportedAppPlatform, urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let ld = StructuredWebPageParser.parseJSONLD(in: html)
        let title = ld.title
            ?? extractMetaContent(html: html, names: ["og:title", "twitter:title"])
            ?? extractRegex(pattern: "<title[^>]*>([^<]+)</title>", in: html)
        let desc = extractMetaContent(html: html, names: ["og:description", "description"])
        let author = ld.author ?? extractMetaContent(html: html, names: ["author"])

        var ssrBody: String? = nil
        if platform == .zhihu,
           let raw = StructuredWebPageParser.firstMatch(pattern: "\"content\"\\s*:\\s*\"(<p>[\\s\\S]{40,20000}?)\"\\s*,", in: html) {
            ssrBody = cleanHTML(StructuredWebPageParser.decodeJSONEscapedString(raw))
        } else if platform == .weibo {
            if let longRaw = StructuredWebPageParser.firstMatch(pattern: "\"longTextContent\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\])*)\"", in: html) {
                ssrBody = cleanHTML(StructuredWebPageParser.decodeJSONEscapedString(longRaw))
            } else if let textRaw = StructuredWebPageParser.firstMatch(pattern: "\"text\"\\s*:\\s*\"((?:\\\\.|[^\"\\\\]){30,})\"", in: html) {
                ssrBody = cleanHTML(StructuredWebPageParser.decodeJSONEscapedString(textRaw))
            }
        }

        let articleBody = extractRegex(pattern: "<article[^>]*>([\\s\\S]*?)</article>", in: html).map(cleanHTML)
        let candidates = [ssrBody, ld.body, articleBody, desc, fallbackText].compactMap { $0 }.filter { !$0.isEmpty }
        let body = candidates.max(by: { $0.count < $1.count }) ?? fallbackText

        let ogImgs = ld.images + extractAllMetaContents(html: html, name: "og:image")
        let images = await downloadImages(Array(Set(ogImgs)).prefix(4).map { $0 }, referer: urlString)

        let finalText = [title, author.map { "作者：\($0)" }, body].compactMap { $0 }.joined(separator: "\n\n")
        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: urlString,
            titleHint: title,
            enrichedText: finalText,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform.rawValue,
                authorName: author,
                isFullContentFetched: body.count > 100,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName) SSR / JSON-LD / 正文全文提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 可选自定义开源媒体解析网关（进阶扩展）

    private func fetchViaCustomParser(
        endpoint: String,
        targetURL: String,
        platform: SupportedAppPlatform?,
        requireOnDevice: Bool
    ) async -> EnrichedCaptureBundle? {
        guard let encoded = targetURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines) + (endpoint.contains("?") ? "&" : "?") + "url=\(encoded)"),
              let data = await httpGet(url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let payload = (root["data"] as? [String: Any]) ?? root
        let title = (payload["title"] as? String) ?? ""
        let text = (payload["content"] as? String) ?? (payload["desc"] as? String) ?? (payload["text"] as? String) ?? ""
        let author = payload["author"] as? String
        var imgURLs: [String] = []
        if let pics = payload["pics"] as? [String] { imgURLs.append(contentsOf: pics) }
        if let cover = payload["cover_url"] as? String, !cover.isEmpty { imgURLs.insert(cover, at: 0) }
        var images = await downloadImages(Array(imgURLs.prefix(9)), referer: nil)

        var videoPayload: VideoSummaryPayload? = nil
        var transcriptPart: String? = nil
        let mediaURL = (payload["video_url"] as? String) ?? (payload["audio_url"] as? String)
        if let mediaURL,
           let mk = await VideoAudioTranscriber.shared.extractKnowledge(
               localFileURL: nil,
               remoteStreamURL: mediaURL,
               requireOnDevice: requireOnDevice
           ) {
            images.append(contentsOf: mk.keyframeImages)
            transcriptPart = mk.fullTranscript ?? mk.keyframeOCRText
            videoPayload = VideoSummaryPayload(
                platform: platform?.displayName ?? "视频",
                durationText: mk.durationText,
                author: author,
                fullTranscript: transcriptPart,
                chapters: mk.chapters
            )
        }

        guard !title.isEmpty || !text.isEmpty || !images.isEmpty || videoPayload != nil else { return nil }
        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: targetURL,
            titleHint: title.isEmpty ? nil : title,
            enrichedText: [title, author.map { "作者：\($0)" }, text, transcriptPart.map { "\n逐字稿/字幕：\n\($0)" }].compactMap { $0 }.joined(separator: "\n\n"),
            downloadedImages: Array(images.prefix(9)),
            prebuiltVideo: videoPayload,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform?.rawValue,
                authorName: author,
                isFullContentFetched: true,
                fetchedImageCount: min(images.count, 9),
                fetchMethodDescription: "已通过自定义媒体解析服务获取全文、\(min(images.count, 9)) 张原图\(videoPayload != nil ? "及音视频逐字稿" : "")",
                deepLinkURL: targetURL
            )
        )
    }

    // MARK: - 网络与 HTML 工具

    /// 使用 GET 解包短链重定向，并兜底解析 HTML canonical / meta refresh / JS location 跳转
    private func resolveRedirectURL(_ urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        if let (data, resp) = try? await session.data(for: req) {
            let finalHTTP = (resp as? HTTPURLResponse)?.url?.absoluteString
            if let html = String(data: Data(data.prefix(16384)), encoding: .utf8) {
                if let canonical = extractRegex(pattern: "<meta[^>]+http-equiv=[\"']refresh[\"'][^>]+url=([^\"'\\s>]+)", in: html),
                   canonical.hasPrefix("http") {
                    return canonical
                }
                if let jsURL = extractRegex(pattern: "window\\.location(?:\\.href|\\.replace)?\\s*=?\\s*\\(?[\"'](https?://[^\"']+)[\"']", in: html) {
                    return jsURL
                }
                if let canonical = extractRegex(pattern: "<link[^>]+rel=[\"']canonical[\"'][^>]+href=[\"'](https?://[^\"']+)[\"']", in: html) {
                    return canonical
                }
            }
            if let finalHTTP, !finalHTTP.isEmpty {
                return finalHTTP
            }
        }
        return nil
    }

    private func httpGet(_ url: URL, referer: String? = nil) async -> Data? {
        var req = URLRequest(url: url)
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        if let referer { req.setValue(referer, forHTTPHeaderField: "Referer") }
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else { return nil }
        return data
    }

    private func downloadImage(urlString: String, referer: String? = nil) async -> Data? {
        var normalized = urlString
        if normalized.hasPrefix("//") { normalized = "https:" + normalized }
        guard let url = URL(string: normalized), let data = await httpGet(url, referer: referer) else {
            return nil
        }
        #if canImport(UIKit)
        if let img = UIImage(data: data), let jpeg = img.jpegData(compressionQuality: 0.78) {
            return jpeg
        }
        #endif
        return data
    }

    private func downloadImages(_ urls: [String], referer: String?) async -> [Data] {
        await withTaskGroup(of: Data?.self) { group in
            for u in urls {
                group.addTask { await self.downloadImage(urlString: u, referer: referer) }
            }
            var out: [Data] = []
            for await item in group {
                if let d = item { out.append(d) }
            }
            return out
        }
    }

    private func extractMetaContent(html: String, names: [String]) -> String? {
        for name in names {
            let escaped = NSRegularExpression.escapedPattern(for: name)
            let p1 = "<meta[^>]+(?:property|name)=[\"']\(escaped)[\"'][^>]+content=[\"']([^\"']+)[\"']"
            let p2 = "<meta[^>]+content=[\"']([^\"']+)[\"'][^>]+(?:property|name)=[\"']\(escaped)[\"']"
            if let hit = extractRegex(pattern: p1, in: html) ?? extractRegex(pattern: p2, in: html) {
                return decodeHTMLEntities(hit)
            }
        }
        return nil
    }

    private func extractAllMetaContents(html: String, name: String) -> [String] {
        let escaped = NSRegularExpression.escapedPattern(for: name)
        let p = "<meta[^>]+(?:property|name)=[\"']\(escaped)[\"'][^>]+content=[\"']([^\"']+)[\"']"
        return extractAllMatches(pattern: p, in: html).map(decodeHTMLEntities)
    }

    private func extractWeChatJSContent(in html: String) -> String? {
        guard let start = html.range(of: "id=\"js_content\"") else { return nil }
        let after = html[start.upperBound...]
        guard let tagClose = after.firstIndex(of: ">") else { return nil }
        let bodyStart = after.index(after: tagClose)
        if let end = after.range(of: "</div>", range: bodyStart..<after.endIndex) {
            return String(after[bodyStart..<end.lowerBound])
        }
        return String(after[bodyStart...].prefix(12000))
    }

    private func cleanHTML(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "</p>", with: "\n\n", options: .caseInsensitive)
        s = s.replacingOccurrences(of: "<script[\\s\\S]*?</script>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = decodeHTMLEntities(s)
        s = s.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func decodeHTMLEntities(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }

    private func extractRegex(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = regex.firstMatch(in: text, options: [], range: nsRange),
              m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func extractAllMatches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: nsRange).compactMap { m in
            guard m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) else { return nil }
            return String(text[r])
        }
    }

    private func extractTimestampChapters(from text: String) -> [VideoChapter] {
        guard let regex = try? NSRegularExpression(pattern: "(\\d{1,2}:\\d{2})\\s*([^\\n]+)", options: []) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: nsRange).compactMap { m in
            guard let tR = Range(m.range(at: 1), in: text),
                  let bR = Range(m.range(at: 2), in: text) else { return nil }
            let ts = String(text[tR])
            let body = String(text[bR]).trimmingCharacters(in: .whitespaces)
            return VideoChapter(
                timestamp: ts,
                seconds: parseTimestampSeconds(ts),
                heading: String(body.prefix(18)),
                summary: body
            )
        }
    }

    private func parseTimestampSeconds(_ ts: String) -> Int {
        let parts = ts.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 { return parts[0] * 60 + parts[1] }
        if parts.count == 3 { return parts[0] * 3600 + parts[1] * 60 + parts[2] }
        return 0
    }

    private func formatSeconds(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
