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
    /// 从小红书、抖音、B站、美团、大众点评、淘宝等分享口令中提取第一条合法 HTTP(S) URL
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
            // 若未严格匹配前缀，则剔除连续末尾重复行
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

// MARK: - 四通道融合深度内容提取器

public actor DeepContentExtractor {
    public static let shared = DeepContentExtractor()

    private let session: URLSession
    private let browserUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    public init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 16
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

        // 1. 提取 URL（来源 URL > 文本口令 URL > 截屏二维码 URL）
        var candidateURL = input.sourceURL
        if (candidateURL?.isEmpty ?? true) {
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

        // 3. 短链 302 重定向解包
        var finalURL = candidateURL
        if let raw = candidateURL, raw.hasPrefix("http") {
            finalURL = await resolveRedirectURL(raw) ?? raw
        }

        let platform = PlatformDetector.detect(url: finalURL, text: combinedSeedText) ?? initialPlatform

        // 4. 若用户在设置中填入了自建开源媒体解析网关，优先尝试调用
        if !settings.customMediaParserEndpoint.trimmingCharacters(in: .whitespaces).isEmpty,
           let target = finalURL,
           let parsed = await fetchViaCustomParser(endpoint: settings.customMediaParserEndpoint, targetURL: target, platform: platform) {
            return parsed
        }

        // 5. 按平台执行官方公开 API / OpenGraph / JSON-LD 合规读取
        if let platform {
            switch platform {
            case .bilibili:
                if let bvid = ShareTextUnwrapper.extractBVID(from: (finalURL ?? "") + "\n" + combinedSeedText) {
                    if let res = await fetchBilibili(bvid: bvid, fallbackText: combinedSeedText, sourceURL: finalURL) {
                        return res
                    }
                }
            case .wechatOfficial:
                if let urlStr = finalURL, let res = await fetchWeChatArticle(urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .xiaohongshu:
                if let urlStr = finalURL, let res = await fetchXiaohongshu(urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .douyin, .kuaishou:
                if let urlStr = finalURL, let res = await fetchShortVideo(platform: platform, urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .youtube:
                if let urlStr = finalURL, let res = await fetchYouTube(urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
            case .meituan, .dianping, .amap:
                if let res = await fetchLocalLife(platform: platform, urlString: finalURL, fallbackText: combinedSeedText) {
                    return res
                }
            case .taobao, .jd, .pinduoduo, .xianyu:
                if let res = await fetchEcommerceProduct(platform: platform, urlString: finalURL, fallbackText: combinedSeedText) {
                    return res
                }
            case .zhihu, .weibo, .genericWeb:
                if let urlStr = finalURL, let res = await fetchGenericArticle(platform: platform, urlString: urlStr, fallbackText: combinedSeedText) {
                    return res
                }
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
                    fetchMethodDescription: "已保留分享口令与截屏 OCR（若原帖需登录态，可传多张连续截图拼接）",
                    deepLinkURL: finalURL
                )
            }
        )
    }

    // MARK: - B站公开 API（完整简介 + 官方章节 view_points + 公开 CC 字幕稿）

    private func fetchBilibili(bvid: String, fallbackText: String, sourceURL: String?) async -> EnrichedCaptureBundle? {
        guard let viewURL = URL(string: "https://api.bilibili.com/x/web-interface/view?bvid=\(bvid)") else {
            return nil
        }
        guard let data = await httpGet(viewURL, referer: "https://www.bilibili.com/"),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["code"] as? Int) == 0,
              let info = root["data"] as? [String: Any] else {
            return nil
        }

        let title = (info["title"] as? String) ?? "B站视频"
        let desc = (info["desc"] as? String) ?? ""
        let owner = (info["owner"] as? [String: Any])?["name"] as? String
        let durationSec = info["duration"] as? Int ?? 0
        let cid = info["cid"] as? Int ?? 0
        let picURL = info["pic"] as? String

        var chapters: [VideoChapter] = []
        var transcriptLines: [String] = []

        if cid > 0, let playerURL = URL(string: "https://api.bilibili.com/x/player/v2?bvid=\(bvid)&cid=\(cid)") {
            if let pData = await httpGet(playerURL, referer: "https://www.bilibili.com/video/\(bvid)"),
               let pRoot = try? JSONSerialization.jsonObject(with: pData) as? [String: Any],
               let pDataObj = pRoot["data"] as? [String: Any] {
                if let viewPoints = pDataObj["view_points"] as? [[String: Any]] {
                    for vp in viewPoints.prefix(12) {
                        let from = vp["from"] as? Int ?? 0
                        let content = (vp["content"] as? String) ?? "章节要点"
                        chapters.append(
                            VideoChapter(
                                timestamp: formatSeconds(from),
                                seconds: from,
                                heading: content,
                                summary: content
                            )
                        )
                    }
                }
                if let subObj = pDataObj["subtitle"] as? [String: Any],
                   let subList = subObj["subtitles"] as? [[String: Any]],
                   let firstSub = subList.first,
                   var subURLStr = firstSub["subtitle_url"] as? String {
                    if subURLStr.hasPrefix("//") { subURLStr = "https:" + subURLStr }
                    if let subURL = URL(string: subURLStr),
                       let sData = await httpGet(subURL, referer: "https://www.bilibili.com/"),
                       let sRoot = try? JSONSerialization.jsonObject(with: sData) as? [String: Any],
                       let body = sRoot["body"] as? [[String: Any]] {
                        for line in body.prefix(120) {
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

        // 若无官方章节，尝试从视频简介解析时间戳章节
        if chapters.isEmpty {
            chapters = extractTimestampChapters(from: desc + "\n" + fallbackText)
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
            fullTranscript.map { "\nCC 字幕逐字稿：\n\($0)" }
        ].compactMap { $0 }.joined(separator: "\n")

        let canonical = "https://www.bilibili.com/video/\(bvid)"
        let video = VideoSummaryPayload(
            platform: "哔哩哔哩",
            durationText: durationSec > 0 ? formatSeconds(durationSec) : nil,
            author: owner,
            fullTranscript: fullTranscript,
            bvid: bvid,
            chapters: chapters
        )

        return EnrichedCaptureBundle(
            platform: .bilibili,
            resolvedURL: sourceURL ?? canonical,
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
                fetchMethodDescription: fullTranscript != nil ? "B站公开接口：已抓取简介 + 完整 CC 字幕 + 章节" : "B站公开接口：已抓取完整简介与封面",
                deepLinkURL: "bilibili://video/\(bvid)"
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

    // MARK: - 小红书笔记（OpenGraph 全文描述 + 全部配图下载）

    private func fetchXiaohongshu(urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let ogTitle = extractMetaContent(html: html, names: ["og:title", "title"])
        let ogDesc = extractMetaContent(html: html, names: ["og:description", "description"])
        let ogImages = extractAllMetaContents(html: html, name: "og:image")
        let images = await downloadImages(Array(ogImages.prefix(9)), referer: "https://www.xiaohongshu.com/")

        let body = [
            ogTitle,
            ogDesc,
            ShareTextUnwrapper.cleanShareCaption(from: fallbackText)
        ].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }

        let merged = Array(NSOrderedSet(array: body)).compactMap { $0 as? String }.joined(separator: "\n\n")
        let fetchedFull = (ogDesc?.count ?? 0) > 20 || !images.isEmpty

        return EnrichedCaptureBundle(
            platform: .xiaohongshu,
            resolvedURL: urlString,
            titleHint: ogTitle,
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: SupportedAppPlatform.xiaohongshu.rawValue,
                authorName: nil,
                isFullContentFetched: fetchedFull,
                fetchedImageCount: images.count,
                fetchMethodDescription: fetchedFull ? "小红书公开页面元数据与 \(images.count) 张原图提取" : "受登录态限制，已保留分享口令与截屏 OCR",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 抖音 / 快手短视频

    private func fetchShortVideo(platform: SupportedAppPlatform, urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        var ogTitle: String? = nil
        var ogDesc: String? = nil
        var images: [Data] = []

        if let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            ogTitle = extractMetaContent(html: html, names: ["og:title"])
            ogDesc = extractMetaContent(html: html, names: ["og:description", "description"])
            let imgURLs = extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(imgURLs.prefix(3)), referer: urlString)
        }

        let caption = ShareTextUnwrapper.cleanShareCaption(from: fallbackText)
        let merged = [ogTitle, ogDesc, caption.isEmpty ? nil : caption]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        let chapters = extractTimestampChapters(from: merged)
        let video = VideoSummaryPayload(
            platform: platform.displayName,
            durationText: nil,
            chapters: chapters.isEmpty ? [VideoChapter(timestamp: "00:00", seconds: 0, heading: "视频文案", summary: String(merged.prefix(80)))] : chapters
        )

        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: urlString,
            titleHint: ogTitle,
            enrichedText: merged.isEmpty ? fallbackText : merged,
            downloadedImages: images,
            prebuiltVideo: video,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform.rawValue,
                isFullContentFetched: (ogDesc?.count ?? 0) > 15,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName)口令文案与公开元数据提取（可配置自建解析接口增强）",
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

    // MARK: - 美团 / 大众点评 / 高德地图 探店团购卡片

    private func fetchLocalLife(platform: SupportedAppPlatform, urlString: String?, fallbackText: String) async -> EnrichedCaptureBundle? {
        var pageTitle: String? = nil
        var pageDesc: String? = nil
        var images: [Data] = []

        if let urlString, let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            pageTitle = extractMetaContent(html: html, names: ["og:title", "title"])
            pageDesc = extractMetaContent(html: html, names: ["og:description", "description"])
            let ogImgs = extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(ogImgs.prefix(3)), referer: urlString)
        }

        let merged = [pageTitle, pageDesc, ShareTextUnwrapper.cleanShareCaption(from: fallbackText)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        let shopName = pageTitle?.components(separatedBy: CharacterSet(charactersIn: "-_|")).first?.trimmingCharacters(in: .whitespaces)
            ?? extractRegex(pattern: "(?:店名|商户|餐厅|推荐)[：:\\s]*([^\\n，。]+)", in: merged)
            ?? (merged.components(separatedBy: .newlines).first.map { String($0.prefix(18)) } ?? platform.displayName)
        let rating = extractRegex(pattern: "([3-5]\\.[0-9])\\s*分", in: merged).flatMap(Double.init)
        let priceText = extractRegex(pattern: "((?:人均|团购|套餐)[^\\n，。]{1,18})", in: merged)
            ?? extractRegex(pattern: "([¥￥]\\s*\\d+(?:\\.\\d{1,2})?)", in: merged)
        let address = extractRegex(pattern: "(?:地址|位于)[：:\\s]*([^\\n。]{4,36})", in: merged)
        let hours = extractRegex(pattern: "(?:营业时间)[：:\\s]*([0-9]{1,2}:[0-9]{2}\\s*[-~至]\\s*[0-9]{1,2}:[0-9]{2})", in: merged)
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
                isFullContentFetched: pageDesc != nil || rating != nil || address != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName)门店/团购信息提取（支持 Apple 地图导航）",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 淘宝 / 京东 / 拼多多 / 闲鱼 商品好物卡片

    private func fetchEcommerceProduct(platform: SupportedAppPlatform, urlString: String?, fallbackText: String) async -> EnrichedCaptureBundle? {
        var pageTitle: String? = nil
        var pageDesc: String? = nil
        var images: [Data] = []

        if let urlString, let url = URL(string: urlString), let data = await httpGet(url),
           let html = String(data: data, encoding: .utf8) {
            pageTitle = extractMetaContent(html: html, names: ["og:title"])
            pageDesc = extractMetaContent(html: html, names: ["og:description", "description"])
            let ogImgs = extractAllMetaContents(html: html, name: "og:image")
            images = await downloadImages(Array(ogImgs.prefix(3)), referer: urlString)
        }

        let merged = [pageTitle, pageDesc, ShareTextUnwrapper.cleanShareCaption(from: fallbackText)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        let name = pageTitle ?? (merged.components(separatedBy: .newlines).first.map { String($0.prefix(28)) } ?? "好物商品")
        let price = extractRegex(pattern: "([¥￥]\\s*\\d+(?:\\.\\d{1,2})?)", in: merged)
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
                isFullContentFetched: pageTitle != nil,
                fetchedImageCount: images.count,
                fetchMethodDescription: "\(platform.displayName)商品口令与价格提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 知乎 / 微博 / 通用网页正文

    private func fetchGenericArticle(platform: SupportedAppPlatform, urlString: String, fallbackText: String) async -> EnrichedCaptureBundle? {
        guard let url = URL(string: urlString), let data = await httpGet(url),
              let html = String(data: data, encoding: .utf8) else { return nil }

        let title = extractMetaContent(html: html, names: ["og:title", "twitter:title"])
            ?? extractRegex(pattern: "<title[^>]*>([^<]+)</title>", in: html)
        let desc = extractMetaContent(html: html, names: ["og:description", "description"])
        let author = extractMetaContent(html: html, names: ["author"])
        let articleBody = extractRegex(pattern: "<article[^>]*>([\\s\\S]*?)</article>", in: html).map(cleanHTML)
        let body = (articleBody?.count ?? 0) > 120 ? articleBody! : (desc ?? fallbackText)
        let ogImgs = extractAllMetaContents(html: html, name: "og:image")
        let images = await downloadImages(Array(ogImgs.prefix(4)), referer: urlString)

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
                fetchMethodDescription: "\(platform.displayName)公开网页正文与 OpenGraph 元数据提取",
                deepLinkURL: urlString
            )
        )
    }

    // MARK: - 可选自定义开源媒体解析网关（进阶扩展）

    private func fetchViaCustomParser(
        endpoint: String,
        targetURL: String,
        platform: SupportedAppPlatform?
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
        let images = await downloadImages(Array(imgURLs.prefix(9)), referer: nil)

        guard !title.isEmpty || !text.isEmpty || !images.isEmpty else { return nil }
        return EnrichedCaptureBundle(
            platform: platform,
            resolvedURL: targetURL,
            titleHint: title.isEmpty ? nil : title,
            enrichedText: [title, author.map { "作者：\($0)" }, text].compactMap { $0 }.joined(separator: "\n\n"),
            downloadedImages: images,
            prebuiltVideo: nil,
            prebuiltPlace: nil,
            prebuiltProduct: nil,
            sourceMeta: SourceFetchMetadata(
                platformRaw: platform?.rawValue,
                authorName: author,
                isFullContentFetched: true,
                fetchedImageCount: images.count,
                fetchMethodDescription: "已通过自定义媒体解析服务获取全文与 \(images.count) 张原图",
                deepLinkURL: targetURL
            )
        )
    }

    // MARK: - 网络与 HTML 工具

    private func resolveRedirectURL(_ urlString: String) async -> String? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        if let (_, resp) = try? await session.data(for: req),
           let final = (resp as? HTTPURLResponse)?.url?.absoluteString {
            return final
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
        guard let url = URL(string: urlString), let data = await httpGet(url, referer: referer) else {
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
