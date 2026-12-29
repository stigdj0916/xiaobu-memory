import Foundation

// MARK: - 6 大高频场景分组（对标 OPPO 小布记忆全生态支持矩阵）

public enum PlatformGroup: String, CaseIterable, Identifiable, Sendable {
    case socialAndArticles = "社媒种草与长图文"
    case videoAndCourses = "长短视频与网课"
    case localLifeAndTravel = "本地生活与出行"
    case ecommerceAndFinance = "电商比价与账单"
    case pickupAndDelivery = "茶饮取餐与快递"
    case imAndWork = "IM 聊天与办公"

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

// MARK: - 24+ 主流支持应用注册表

public enum SupportedAppPlatform: String, CaseIterable, Identifiable, Sendable {
    // 社媒种草与长图文
    case xiaohongshu
    case wechatOfficial
    case zhihu
    case weibo
    case genericWeb

    // 长短视频与网课
    case bilibili
    case douyin
    case kuaishou
    case wechatChannels
    case youtube

    // 本地生活、探店团购与出行
    case meituan
    case dianping
    case amap
    case ctrip
    case fliggy
    case railway12306

    // 电商比价与账单
    case taobao
    case jd
    case pinduoduo
    case xianyu
    case alipay
    case wechatPay

    // 茶饮快餐取餐码 & 快递驿站
    case beveragePickup
    case parcelLocker

    // IM 聊天日程与名片
    case imChat

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .xiaohongshu: return "小红书"
        case .wechatOfficial: return "微信公众号"
        case .zhihu: return "知乎"
        case .weibo: return "微博"
        case .genericWeb: return "Safari / 网页文章"
        case .bilibili: return "哔哩哔哩 (B站)"
        case .douyin: return "抖音"
        case .kuaishou: return "快手"
        case .wechatChannels: return "微信视频号"
        case .youtube: return "YouTube"
        case .meituan: return "美团"
        case .dianping: return "大众点评"
        case .amap: return "高德地图"
        case .ctrip: return "携程旅行"
        case .fliggy: return "飞猪"
        case .railway12306: return "铁路 12306"
        case .taobao: return "淘宝 / 天猫"
        case .jd: return "京东"
        case .pinduoduo: return "拼多多"
        case .xianyu: return "闲鱼"
        case .alipay: return "支付宝"
        case .wechatPay: return "微信支付"
        case .beveragePickup: return "茶饮快餐取餐码"
        case .parcelLocker: return "菜鸟 / 丰巢 / 顺丰"
        case .imChat: return "微信 / 飞书 / 钉钉 / 短信"
        }
    }

    public var group: PlatformGroup {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .genericWeb:
            return .socialAndArticles
        case .bilibili, .douyin, .kuaishou, .wechatChannels, .youtube:
            return .videoAndCourses
        case .meituan, .dianping, .amap, .ctrip, .fliggy, .railway12306:
            return .localLifeAndTravel
        case .taobao, .jd, .pinduoduo, .xianyu, .alipay, .wechatPay:
            return .ecommerceAndFinance
        case .beveragePickup, .parcelLocker:
            return .pickupAndDelivery
        case .imChat:
            return .imAndWork
        }
    }

    public var systemImage: String {
        switch self {
        case .xiaohongshu: return "book.pages.fill"
        case .wechatOfficial: return "doc.text.fill"
        case .zhihu: return "lightbulb.fill"
        case .weibo: return "flame.fill"
        case .genericWeb: return "safari.fill"
        case .bilibili: return "play.tv.fill"
        case .douyin: return "music.note.tv.fill"
        case .kuaishou: return "video.fill"
        case .wechatChannels: return "play.circle.fill"
        case .youtube: return "play.rectangle.fill"
        case .meituan: return "takeoutbag.and.cup.and.straw.fill"
        case .dianping: return "star.bubble.fill"
        case .amap: return "map.fill"
        case .ctrip: return "airplane"
        case .fliggy: return "paperplane.fill"
        case .railway12306: return "tram.fill"
        case .taobao: return "bag.fill"
        case .jd: return "cube.box.fill"
        case .pinduoduo: return "tag.fill"
        case .xianyu: return "arrow.triangle.2.circlepath.circle.fill"
        case .alipay: return "creditcard.fill"
        case .wechatPay: return "yensign.square.fill"
        case .beveragePickup: return "cup.and.saucer.fill"
        case .parcelLocker: return "shippingbox.fill"
        case .imChat: return "bubble.left.and.text.bubble.right.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .xiaohongshu: return "#FF2442"
        case .wechatOfficial: return "#07C160"
        case .zhihu: return "#0066FF"
        case .weibo: return "#E6162D"
        case .genericWeb: return "#3B82F6"
        case .bilibili: return "#FB7299"
        case .douyin: return "#111827"
        case .kuaishou: return "#FF4906"
        case .wechatChannels: return "#FA9D3B"
        case .youtube: return "#FF0000"
        case .meituan: return "#FFC300"
        case .dianping: return "#FF6633"
        case .amap: return "#0091FF"
        case .ctrip: return "#2577E3"
        case .fliggy: return "#FFCC00"
        case .railway12306: return "#1D4ED8"
        case .taobao: return "#FF5000"
        case .jd: return "#E1251B"
        case .pinduoduo: return "#E02E24"
        case .xianyu: return "#FFDA44"
        case .alipay: return "#1677FF"
        case .wechatPay: return "#07C160"
        case .beveragePickup: return "#F59E0B"
        case .parcelLocker: return "#D97706"
        case .imChat: return "#8B5CF6"
        }
    }

    /// 该平台支持的深度抓取字段说明
    public var capabilities: [String] {
        switch self {
        case .xiaohongshu: return ["完整笔记正文", "最多9张原图", "话题标签", "作者与回跳"]
        case .wechatOfficial: return ["文章全文", "公众号名", "多张配图", "原始链接"]
        case .zhihu: return ["回答/专栏全文", "作者信息", "要点提炼"]
        case .weibo: return ["完整博文", "话题标签", "配图提取"]
        case .genericWeb: return ["JSON-LD/正文", "OpenGraph封面", "标题摘要"]
        case .bilibili: return ["官方完整简介", "公开CC字幕稿", "官方章节时间轴", "点按秒数续播"]
        case .douyin: return ["口令完整文案", "话题与封面", "可选外部解析器"]
        case .kuaishou: return ["口令文案", "封面与元数据", "可选外部解析器"]
        case .wechatChannels: return ["分享标题描述", "多图长截图拼接", "AI要点摘要"]
        case .youtube: return ["oEmbed元数据", "简介章节时间轴", "缩略图与续播"]
        case .meituan: return ["门店与团购价", "评分与地址", "Apple地图导航"]
        case .dianping: return ["评分/人均/地址", "推荐菜亮点", "Apple地图导航"]
        case .amap: return ["地点坐标名称", "一键导航回跳", "关联旅行合集"]
        case .ctrip, .fliggy, .railway12306: return ["航班/车次/酒店", "时间地点入日历", "行前待办提醒"]
        case .taobao, .jd, .pinduoduo, .xianyu: return ["商品标题价格", "规格优惠标签", "比价归类好物"]
        case .alipay, .wechatPay: return ["11类精细账单", "红包转账识别", "CSV账单批量导入"]
        case .beveragePickup: return ["取餐号牌识别", "品牌与制作状态", "一键登灵动岛"]
        case .parcelLocker: return ["驿站/柜机码", "手机号端侧脱敏", "一键登灵动岛"]
        case .imChat: return ["多张长截图去重拼接", "会议日程入日历", "名片存通讯录"]
        }
    }

    /// iOS 环境下推荐触发方式
    public var recommendedTrigger: String {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .genericWeb, .bilibili, .youtube, .amap:
            return "推荐「分享 → 小布记忆闪记」或「复制链接 + 动作按钮」直抓全文"
        case .douyin, .kuaishou, .meituan, .dianping, .taobao, .jd, .pinduoduo, .xianyu:
            return "推荐「复制口令 + 动作按钮」或「分享」，自动解包短链与口令文案"
        case .wechatChannels, .ctrip, .fliggy, .railway12306, .imChat:
            return "推荐「动作按钮截屏」；长内容可传多张连续截图自动去重拼接"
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
        case .bilibili: return ["bilibili.com", "b23.tv", "bili2233.cn"]
        case .douyin: return ["douyin.com", "iesdouyin.com", "v.douyin.com"]
        case .kuaishou: return ["kuaishou.com", "v.kuaishou.com"]
        case .wechatChannels: return ["channels.weixin.qq.com", "finder.video.qq.com", "weixin.qq.com/sph"]
        case .youtube: return ["youtube.com", "youtu.be"]
        case .meituan: return ["meituan.com", "i.meituan.com", "dpurl.cn"]
        case .dianping: return ["dianping.com", "m.dianping.com"]
        case .amap: return ["amap.com", "surl.amap.com", "uri.amap.com"]
        case .ctrip: return ["ctrip.com", "t.ctrip.cn"]
        case .fliggy: return ["fliggy.com", "feizhu"]
        case .railway12306: return ["12306.cn"]
        case .taobao: return ["taobao.com", "tmall.com", "m.tb.cn", "e.tb.cn"]
        case .jd: return ["jd.com", "3.cn", "item.m.jd.com"]
        case .pinduoduo: return ["yangkeduo.com", "pinduoduo.com"]
        case .xianyu: return ["goofish.com", "xy.tb.cn"]
        case .alipay: return ["alipay.com"]
        case .wechatPay: return []
        case .beveragePickup, .parcelLocker, .imChat, .genericWeb: return []
        }
    }

    public var isFullLinkFetchSupported: Bool {
        switch self {
        case .xiaohongshu, .wechatOfficial, .zhihu, .weibo, .genericWeb,
             .bilibili, .douyin, .kuaishou, .youtube,
             .meituan, .dianping, .taobao, .jd, .pinduoduo, .xianyu:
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
        if text.contains("小红书") || text.contains("复制本条信息") && text.contains("xhs") { return .xiaohongshu }
        if text.contains("微信公众号") || text.contains("公众号文章") { return .wechatOfficial }
        if text.contains("知乎") { return .zhihu }
        if text.contains("微博") { return .weibo }
        if text.contains("哔哩哔哩") || text.contains("B站") || lowerText.contains("bilibili") { return .bilibili }
        if text.contains("抖音") || text.contains("复制此链接，打开Douyin") { return .douyin }
        if text.contains("快手") { return .kuaishou }
        if text.contains("视频号") { return .wechatChannels }
        if lowerText.contains("youtube") { return .youtube }
        if text.contains("大众点评") { return .dianping }
        if text.contains("美团") || text.contains("团购") { return .meituan }
        if text.contains("高德地图") { return .amap }
        if text.contains("携程") { return .ctrip }
        if text.contains("飞猪") { return .fliggy }
        if text.contains("12306") || text.contains("G次") || text.contains("高铁") && text.contains("检票口") { return .railway12306 }
        if text.contains("淘宝") || text.contains("天猫") || text.contains("淘口令") || text.range(of: "￥[0-9A-Za-z]{8,12}￥", options: .regularExpression) != nil { return .taobao }
        if text.contains("京东") { return .jd }
        if text.contains("拼多多") { return .pinduoduo }
        if text.contains("闲鱼") { return .xianyu }
        if text.contains("支付宝") { return .alipay }
        if text.contains("微信支付") || text.contains("微信红包") || text.contains("转账") && text.contains("¥") { return .wechatPay }
        if ["喜茶", "霸王茶姬", "瑞幸", "星巴克", "奈雪", "库迪", "蜜雪", "古茗", "茶百道", "麦当劳", "肯德基"].contains(where: { text.contains($0) }) && text.contains("取餐") {
            return .beveragePickup
        }
        if ["菜鸟驿站", "丰巢", "顺丰速运", "兔喜", "妈妈驿站", "近邻宝", "取件码"].contains(where: { text.contains($0) }) {
            return .parcelLocker
        }
        if let u = url, u.hasPrefix("http") {
            return .genericWeb
        }
        return nil
    }
}
