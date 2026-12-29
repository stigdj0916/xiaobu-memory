import Foundation

// MARK: - 6 大高频场景分组（对标 OPPO ColorOS 15/16 小布记忆全生态支持矩阵 · 36 款应用/场景）

public enum PlatformGroup: String, CaseIterable, Identifiable, Sendable {
    case socialAndArticles = "社媒种草与长图文"
    case videoAndCourses = "长短视频、播客与录屏"
    case localLifeAndTravel = "本地生活与出行"
    case ecommerceAndFinance = "电商比价与账单"
    case pickupAndDelivery = "茶饮取餐与快递"
    case imAndWork = "IM 聊天、办公与学习"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .socialAndArticles: return "doc.richtext.fill"
        case .videoAndCourses: return "play.rectangle.on.rectangle.fill"
        case .localLifeAndTravel: return "map.fill"
        case .ecommerceAndFinance: return "cart.fill"
        case .pickupAndDelivery: return "cup.and.saucer.fill"
        case .imAndWork: return "bubble.left.and.bubble.right.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .socialAndArticles: return "#3B82F6"
        case .videoAndCourses: return "#EF4444"
        case .localLifeAndTravel: return "#F97316"
        case .ecommerceAndFinance: return "#10B981"
        case .pickupAndDelivery: return "#F59E0B"
        case .imAndWork: return "#8B5CF6"
        }
    }
}

// MARK: - 36 款主流支持应用与场景注册表

public enum SupportedAppPlatform: String, CaseIterable, Identifiable, Sendable {
    // 1. 社媒种草与长图文（8）
    case xiaohongshu
    case wechatOfficial
    case zhihu
    case weibo
    case douban
    case toutiao
    case techMedia
    case genericWeb

    // 2. 长短视频、播客与录屏（7）
    case bilibili
    case douyin
    case kuaishou
    case wechatChannels
    case xiaoyuzhouPodcast
    case youtube
    case localVideoRecording

    // 3. 本地生活、探店团购与出行（9）
    case meituan
    case eleme
    case dianping
    case amap
    case baiduMap
    case ctrip
    case qunar
    case fliggy
    case railway12306

    // 4. 电商比价与账单（8）
    case taobao
    case jd
    case pinduoduo
    case dewu
    case vipshop
    case xianyu
    case alipay
    case wechatPay

    // 5. 茶饮快餐取餐码 & 快递驿站（2）
    case beveragePickup
    case parcelLocker

    // 6. IM 聊天日程、名片与错题学习（2）
    case imChat
    case studyQuiz

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .xiaohongshu: return "小红书"
        case .wechatOfficial: return "微信公众号"
        case .zhihu: return "知乎"
        case .weibo: return "微博"
        case .douban: return "豆瓣"
        case .toutiao: return "今日头条"
        case .techMedia: return "少数派 / 36氪 / 酷安"
        case .genericWeb: return "Safari / 网页长文"
        case .bilibili: return "哔哩哔哩 (B站)"
        case .douyin: return "抖音 / 极速版"
        case .kuaishou: return "快手"
        case .wechatChannels: return "微信视频号"
        case .xiaoyuzhouPodcast: return "小宇宙 / 播客"
        case .youtube: return "YouTube"
        case .localVideoRecording: return "相册视频 / 屏幕录制"
        case .meituan: return "美团"
        case .eleme: return "饿了么"
        case .dianping: return "大众点评"
        case .amap: return "高德地图"
        case .baiduMap: return "百度地图"
        case .ctrip: return "携程旅行"
        case .qunar: return "去哪儿旅行"
        case .fliggy: return "飞猪"
        case .railway12306: return "铁路 12306"
        case .taobao: return "淘宝 / 天猫"
        case .jd: return "京东"
        case .pinduoduo: return "拼多多"
        case .dewu: return "得物"
        case .vipshop: return "唯品会"
        case .xianyu: return "闲鱼"
        case .alipay: return "支付宝"
        case .wechatPay: return "微信支付"
        case .beveragePickup: return "茶饮快餐取餐码"
        case .parcelLocker: return "菜鸟 / 丰巢 / 顺丰"
        case .imChat: return "微信 / 飞书 / 钉钉 / 短信"
        case .studyQuiz: return "驾校 / 考研 / 医学错题本"
        }
    }

    public var group: PlatformGroup {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .douban, .toutiao, .techMedia, .genericWeb:
            return .socialAndArticles
        case .bilibili, .douyin, .kuaishou, .wechatChannels, .xiaoyuzhouPodcast, .youtube, .localVideoRecording:
            return .videoAndCourses
        case .meituan, .eleme, .dianping, .amap, .baiduMap, .ctrip, .qunar, .fliggy, .railway12306:
            return .localLifeAndTravel
        case .taobao, .jd, .pinduoduo, .dewu, .vipshop, .xianyu, .alipay, .wechatPay:
            return .ecommerceAndFinance
        case .beveragePickup, .parcelLocker:
            return .pickupAndDelivery
        case .imChat, .studyQuiz:
            return .imAndWork
        }
    }

    public var systemImage: String {
        switch self {
        case .xiaohongshu: return "book.pages.fill"
        case .wechatOfficial: return "doc.text.fill"
        case .zhihu: return "lightbulb.fill"
        case .weibo: return "flame.fill"
        case .douban: return "books.vertical.fill"
        case .toutiao: return "newspaper.fill"
        case .techMedia: return "sparkles.rectangle.stack.fill"
        case .genericWeb: return "safari.fill"
        case .bilibili: return "play.tv.fill"
        case .douyin: return "music.note.tv.fill"
        case .kuaishou: return "video.fill"
        case .wechatChannels: return "play.circle.fill"
        case .xiaoyuzhouPodcast: return "waveform.circle.fill"
        case .youtube: return "play.rectangle.fill"
        case .localVideoRecording: return "film.stack.fill"
        case .meituan: return "takeoutbag.and.cup.and.straw.fill"
        case .eleme: return "bicycle"
        case .dianping: return "star.bubble.fill"
        case .amap: return "map.fill"
        case .baiduMap: return "location.north.circle.fill"
        case .ctrip: return "airplane"
        case .qunar: return "globe.asia.australia.fill"
        case .fliggy: return "paperplane.fill"
        case .railway12306: return "tram.fill"
        case .taobao: return "bag.fill"
        case .jd: return "cube.box.fill"
        case .pinduoduo: return "tag.fill"
        case .dewu: return "shoeprints.fill"
        case .vipshop: return "gift.fill"
        case .xianyu: return "arrow.triangle.2.circlepath.circle.fill"
        case .alipay: return "creditcard.fill"
        case .wechatPay: return "yensign.square.fill"
        case .beveragePickup: return "cup.and.saucer.fill"
        case .parcelLocker: return "shippingbox.fill"
        case .imChat: return "bubble.left.and.text.bubble.right.fill"
        case .studyQuiz: return "graduationcap.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .xiaohongshu: return "#FF2442"
        case .wechatOfficial: return "#07C160"
        case .zhihu: return "#0066FF"
        case .weibo: return "#E6162D"
        case .douban: return "#00B51D"
        case .toutiao: return "#F85959"
        case .techMedia: return "#D71A1B"
        case .genericWeb: return "#3B82F6"
        case .bilibili: return "#FB7299"
        case .douyin: return "#111827"
        case .kuaishou: return "#FF4906"
        case .wechatChannels: return "#FA9D3B"
        case .xiaoyuzhouPodcast: return "#00B4D8"
        case .youtube: return "#FF0000"
        case .localVideoRecording: return "#6366F1"
        case .meituan: return "#FFC300"
        case .eleme: return "#0097FF"
        case .dianping: return "#FF6633"
        case .amap: return "#0091FF"
        case .baiduMap: return "#3385FF"
        case .ctrip: return "#2577E3"
        case .qunar: return "#00BCD4"
        case .fliggy: return "#FFCC00"
        case .railway12306: return "#1D4ED8"
        case .taobao: return "#FF5000"
        case .jd: return "#E1251B"
        case .pinduoduo: return "#E02E24"
        case .dewu: return "#14B8A6"
        case .vipshop: return "#E4007F"
        case .xianyu: return "#FFDA44"
        case .alipay: return "#1677FF"
        case .wechatPay: return "#07C160"
        case .beveragePickup: return "#F59E0B"
        case .parcelLocker: return "#D97706"
        case .imChat: return "#8B5CF6"
        case .studyQuiz: return "#4F46E5"
        }
    }

    /// 该平台支持的深度抓取字段说明
    public var capabilities: [String] {
        switch self {
        case .xiaohongshu: return ["SSR完整正文", "最多9张原图", "视频口播转写", "话题与回跳"]
        case .wechatOfficial: return ["文章全文", "公众号名", "多张配图", "原始链接"]
        case .zhihu: return ["SSR回答/专栏全文", "作者信息", "JSON-LD正文", "要点提炼"]
        case .weibo: return ["完整长博文", "话题标签", "多图提取"]
        case .douban: return ["书影音详情", "长评正文", "评分与标签"]
        case .toutiao: return ["资讯正文", "JSON-LD结构化", "要点提炼"]
        case .techMedia: return ["专栏全文", "配图提取", "技术摘要"]
        case .genericWeb: return ["JSON-LD/articleBody", "OpenGraph封面", "标题摘要"]
        case .bilibili: return ["BV/AV公开接口", "CC/AI字幕稿", "专栏全文", "章节时间轴续播"]
        case .douyin: return ["GET解包短链", "口令完整文案", "音轨转写/关键帧OCR"]
        case .kuaishou: return ["GET解包短链", "口令文案", "可选解析网关"]
        case .wechatChannels: return ["分享标题描述", "多图长截图拼接", "录屏转写与OCR"]
        case .xiaoyuzhouPodcast: return ["Shownotes全文", "音频直链转写", "章节要点时间轴"]
        case .youtube: return ["oEmbed元数据", "简介章节时间轴", "缩略图与续播"]
        case .localVideoRecording: return ["原声语音逐字稿", "关键帧烧录字幕OCR", "4张代表帧"]
        case .meituan: return ["门店电话/一键拨打", "评分/团购价/地址", "菜系标签", "Apple地图导航"]
        case .eleme: return ["门店/套餐价", "电话与地址", "Apple地图导航"]
        case .dianping: return ["电话号码精确提取", "评分/人均/菜系", "推荐菜亮点", "Apple地图导航"]
        case .amap: return ["地点坐标名称", "一键导航回跳", "关联旅行合集"]
        case .baiduMap: return ["地点/地址提取", "Apple地图导航", "关联旅行合集"]
        case .ctrip, .qunar, .fliggy, .railway12306: return ["航班/车次/酒店", "时间地点入日历", "行前待办提醒"]
        case .taobao, .jd, .pinduoduo, .dewu, .vipshop, .xianyu: return ["商品标题价格", "JSON-LD规格优惠", "比价归类好物"]
        case .alipay, .wechatPay: return ["11类精细账单", "红包转账识别", "CSV账单批量导入"]
        case .beveragePickup: return ["取餐号牌识别", "品牌与制作状态", "一键登灵动岛"]
        case .parcelLocker: return ["驿站/柜机码", "手机号端侧脱敏", "一键登灵动岛"]
        case .imChat: return ["多张长截图去重拼接", "会议日程入日历", "名片存通讯录"]
        case .studyQuiz: return ["题干与选项提取", "答案解析归纳", "复习待办清单"]
        }
    }

    /// iOS 环境下推荐触发方式
    public var recommendedTrigger: String {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .douban, .toutiao, .techMedia, .genericWeb, .bilibili, .xiaoyuzhouPodcast, .youtube, .amap, .baiduMap:
            return "推荐「分享 → 小布记忆闪记」或「复制链接 + 动作按钮」直抓全文与字幕"
        case .douyin, .kuaishou, .meituan, .eleme, .dianping, .taobao, .jd, .pinduoduo, .dewu, .vipshop, .xianyu:
            return "推荐「复制口令 + 动作按钮」或「分享」，自动 GET 解包短链与口令文案"
        case .localVideoRecording:
            return "在「视频总结」页选择相册视频/屏幕录制，自动抽取语音逐字稿与画面字幕"
        case .wechatChannels, .ctrip, .qunar, .fliggy, .railway12306, .imChat, .studyQuiz:
            return "推荐「动作按钮截屏」；长内容可传多张连续截图自动去重拼接，视频可分享录屏"
        case .alipay, .wechatPay:
            return "支持截屏即时记账，也可在账单合集直接导入导出的 CSV 账单表格"
        case .beveragePickup, .parcelLocker:
            return "覆盖喜茶/霸王茶姬/瑞幸/星巴克/奈雪/库迪/蜜雪/古茗/茶百道/麦当劳/肯德基及菜鸟/丰巢/顺丰/兔喜"
        }
    }

    /// 公开域名关键词
    public var domainPatterns: [String] {
        switch self {
        case .xiaohongshu: return ["xhslink.com", "xiaohongshu.com"]
        case .wechatOfficial: return ["mp.weixin.qq.com"]
        case .zhihu: return ["zhihu.com", "zhuanlan.zhihu.com"]
        case .weibo: return ["weibo.com", "weibo.cn", "m.weibo.cn"]
        case .douban: return ["douban.com"]
        case .toutiao: return ["toutiao.com", "toutiaocdn.com"]
        case .techMedia: return ["sspai.com", "36kr.com", "coolapk.com"]
        case .bilibili: return ["bilibili.com", "b23.tv", "bili2233.cn"]
        case .douyin: return ["douyin.com", "iesdouyin.com", "v.douyin.com"]
        case .kuaishou: return ["kuaishou.com", "v.kuaishou.com"]
        case .wechatChannels: return ["channels.weixin.qq.com", "finder.video.qq.com", "weixin.qq.com/sph"]
        case .xiaoyuzhouPodcast: return ["xiaoyuzhoufm.com", "podcasts.apple.com"]
        case .youtube: return ["youtube.com", "youtu.be"]
        case .meituan: return ["meituan.com", "i.meituan.com", "dpurl.cn"]
        case .eleme: return ["ele.me", "tb.ele.me"]
        case .dianping: return ["dianping.com", "m.dianping.com"]
        case .amap: return ["amap.com", "surl.amap.com", "uri.amap.com"]
        case .baiduMap: return ["map.baidu.com", "j.map.baidu.com"]
        case .ctrip: return ["ctrip.com", "t.ctrip.cn"]
        case .qunar: return ["qunar.com"]
        case .fliggy: return ["fliggy.com", "feizhu"]
        case .railway12306: return ["12306.cn"]
        case .taobao: return ["taobao.com", "tmall.com", "m.tb.cn", "e.tb.cn"]
        case .jd: return ["jd.com", "3.cn", "item.m.jd.com"]
        case .pinduoduo: return ["yangkeduo.com", "pinduoduo.com"]
        case .dewu: return ["dewu.com", "poizon.com"]
        case .vipshop: return ["vip.com"]
        case .xianyu: return ["goofish.com", "xy.tb.cn"]
        case .alipay: return ["alipay.com"]
        case .wechatPay, .beveragePickup, .parcelLocker, .imChat, .genericWeb, .localVideoRecording, .studyQuiz:
            return []
        }
    }

    public var isFullLinkFetchSupported: Bool {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .douban, .toutiao, .techMedia, .genericWeb,
             .bilibili, .douyin, .kuaishou, .xiaoyuzhouPodcast, .youtube,
             .meituan, .eleme, .dianping, .amap, .baiduMap,
             .taobao, .jd, .pinduoduo, .dewu, .vipshop, .xianyu:
            return true
        default:
            return false
        }
    }

    /// 构造跳回原 App 或精准时间点的深链 URL
    public func buildDeepLinkURL(sourceURL: String?, bvid: String? = nil, videoSeconds: Int? = nil) -> URL? {
        if self == .bilibili, let bvid, !bvid.isEmpty {
            let t = videoSeconds ?? 0
            return URL(string: t > 0 ? "bilibili://video/\(bvid)?t=\(t)" : "https://www.bilibili.com/video/\(bvid)")
        }
        if let raw = sourceURL, !raw.isEmpty, var comps = URLComponents(string: raw) {
            if self == .youtube, let sec = videoSeconds, sec > 0 {
                var items = comps.queryItems ?? []
                items.removeAll { $0.name == "t" }
                items.append(URLQueryItem(name: "t", value: "\(sec)"))
                comps.queryItems = items
                return comps.url
            }
            return comps.url
        }
        return nil
    }
}

// MARK: - 平台自动识别器

public enum PlatformDetector {
    public static func detect(url: String?, text: String) -> SupportedAppPlatform? {
        let lowerURL = (url ?? "").lowercased()
        let lowerText = text.lowercased()
        let combined = lowerURL + "\n" + lowerText

        // 1. 优先精准匹配 URL 域名
        for platform in SupportedAppPlatform.allCases {
            if platform.domainPatterns.contains(where: { !lowerURL.isEmpty && lowerURL.contains($0) }) {
                return platform
            }
        }
        // 2. 文本内含短链域名或 BV 号
        if combined.range(of: "BV[0-9A-Za-z]{10}", options: .regularExpression) != nil {
            return .bilibili
        }
        for platform in SupportedAppPlatform.allCases {
            if platform.domainPatterns.contains(where: { lowerText.contains($0) }) {
                return platform
            }
        }
        // 3. 口令与中文品牌特征识别
        if text.contains("小红书") || (text.contains("复制本条信息") && text.contains("xhs")) { return .xiaohongshu }
        if text.contains("微信公众号") || text.contains("公众号文章") { return .wechatOfficial }
        if text.contains("知乎") { return .zhihu }
        if text.contains("微博") { return .weibo }
        if text.contains("豆瓣") { return .douban }
        if text.contains("今日头条") { return .toutiao }
        if text.contains("少数派") || text.contains("36氪") || text.contains("酷安") { return .techMedia }
        if text.contains("哔哩哔哩") || text.contains("B站") || lowerText.contains("bilibili") { return .bilibili }
        if text.contains("抖音") || text.contains("复制此链接，打开Douyin") { return .douyin }
        if text.contains("快手") { return .kuaishou }
        if text.contains("视频号") { return .wechatChannels }
        if text.contains("小宇宙") || text.contains("播客") || text.contains("Shownotes") { return .xiaoyuzhouPodcast }
        if lowerText.contains("youtube") { return .youtube }
        if text.contains("大众点评") { return .dianping }
        if text.contains("饿了么") { return .eleme }
        if text.contains("美团") || text.contains("团购") { return .meituan }
        if text.contains("高德地图") { return .amap }
        if text.contains("百度地图") { return .baiduMap }
        if text.contains("携程") { return .ctrip }
        if text.contains("去哪儿") { return .qunar }
        if text.contains("飞猪") { return .fliggy }
        if text.contains("12306") || text.contains("G次") || (text.contains("高铁") && text.contains("检票口")) { return .railway12306 }
        if text.contains("得物") || lowerText.contains("poizon") { return .dewu }
        if text.contains("唯品会") { return .vipshop }
        if text.contains("淘宝") || text.contains("天猫") || text.contains("淘口令") || text.range(of: "￥[0-9A-Za-z]{8,12}￥", options: .regularExpression) != nil { return .taobao }
        if text.contains("京东") { return .jd }
        if text.contains("拼多多") { return .pinduoduo }
        if text.contains("闲鱼") { return .xianyu }
        if text.contains("支付宝") { return .alipay }
        if text.contains("微信支付") || text.contains("微信红包") || (text.contains("转账") && text.contains("¥")) { return .wechatPay }
        if ["喜茶", "霸王茶姬", "瑞幸", "星巴克", "奈雪", "库迪", "蜜雪", "古茗", "茶百道", "麦当劳", "肯德基"].contains(where: { text.contains($0) }) && text.contains("取餐") {
            return .beveragePickup
        }
        if ["菜鸟驿站", "丰巢", "顺丰速运", "兔喜", "妈妈驿站", "近邻宝", "取件码"].contains(where: { text.contains($0) }) {
            return .parcelLocker
        }
        if ["驾校宝典", "错题", "正确答案", "试题解析", "考研", "执业医师"].contains(where: { text.contains($0) }) {
            return .studyQuiz
        }
        if let u = url, u.hasPrefix("http") {
            return .genericWeb
        }
        return nil
    }
}
