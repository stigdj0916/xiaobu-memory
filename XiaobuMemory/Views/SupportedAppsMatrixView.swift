import SwiftUI

/// 全生态支持应用矩阵视图：对标 OPPO 小布记忆 6 大场景 · 24+ 应用，并提供 8 大深度抓取一键体验场景
struct SupportedAppsMatrixView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @Environment(\.dismiss) private var dismiss

    struct DeepDemoScenario: Identifiable {
        let id = UUID()
        let platform: SupportedAppPlatform
        let title: String
        let subtitle: String
        let sourceURL: String?
        let hintCategory: MemoryCategory?
        let sampleContent: String
    }

    private let deepDemos: [DeepDemoScenario] = [
        DeepDemoScenario(
            platform: .xiaohongshu,
            title: "小红书 9 图旅行全文",
            subtitle: "提取完整笔记正文 + 话题 + 原图",
            sourceURL: "https://www.xiaohongshu.com/explore/demo-kyoto",
            hintCategory: .article,
            sampleContent: "复制本条信息，打开小红书App查看精彩内容！\n京都秋日 3 日路线完全指南！\nDay 1：清水寺（06:30 早起避开人潮）→ 三年坂二年坂 → 八坂神社 → 祇园花见小路。\nDay 2：岚山小火车 → 竹林小径 → 天龙寺 → 渡月桥咖啡。\nDay 3：伏见稻荷大社千本鸟居 → 锦市场美食 → 鸭川散步。\n贴士：ICOCA 交通卡可直接加进 Apple 钱包。\n#京都旅行 #日本攻略 #小红书"
        ),
        DeepDemoScenario(
            platform: .bilibili,
            title: "B站长视频字幕+章节",
            subtitle: "BV号公开接口提取简介/章节/续播",
            sourceURL: "https://www.bilibili.com/video/BV1demoSwiftUI",
            hintCategory: .video,
            sampleContent: "【哔哩哔哩】SwiftUI + AppIntents 打造 AI 记忆应用（21:30）BV1demoSwiftUI\n00:00 为什么单纯截屏读不到长帖子全文\n04:10 四通道回源提取架构设计\n09:45 B站公开 view/player/v2 获取 CC 字幕\n16:20 Share Extension 与灵动岛实时活动联动"
        ),
        DeepDemoScenario(
            platform: .douyin,
            title: "抖音口令文案解析",
            subtitle: "解包短链口令并提取完整文案与话题",
            sourceURL: "https://v.douyin.com/demo123/",
            hintCategory: .video,
            sampleContent: "复制此链接，打开Douyin搜索，直接观看视频！ 3分钟学会用iPhone动作按钮替代侧边物理闪记键，打通小红书、B站、美团全生态记忆！ #iPhone技巧 #效率工具 #AI记忆 https://v.douyin.com/demo123/"
        ),
        DeepDemoScenario(
            platform: .wechatOfficial,
            title: "微信公众号长文全文",
            subtitle: "提取 #js_content 全文与多张配图",
            sourceURL: "https://mp.weixin.qq.com/s/demo-ai-memory",
            hintCategory: .article,
            sampleContent: "微信公众号：AI 产品前线\n个人 AI 记忆系统演进白皮书\n过去两年大模型解决了对话能力，但真正的私人助理必须具备跨应用长期记忆（Memory）与用户画像（Persona）。本文深度对比端侧离线、纯云端多模态与端云协同三种方案的隐私、延时与成本模型。"
        ),
        DeepDemoScenario(
            platform: .meituan,
            title: "美团探店团购卡片",
            subtitle: "提取评分/团购价/地址并唤起地图",
            sourceURL: "https://i.meituan.com/demo-deal",
            hintCategory: .place,
            sampleContent: "【美团团购】外婆家（湖滨银泰店）\n评分：4.6分\n团购套餐：双人招牌江南套餐 ¥128（原价 ¥186）\n地址：杭州市上城区延安路258号湖滨银泰in77 B区4楼\n营业时间：10:30 - 21:30\n推荐菜：茶香鸡、麻婆豆腐、龙井虾仁"
        ),
        DeepDemoScenario(
            platform: .dianping,
            title: "大众点评高分餐厅",
            subtitle: "精确提取电话、菜系、推荐菜与人均",
            sourceURL: "https://www.dianping.com/shop/demo",
            hintCategory: .place,
            sampleContent: "【大众点评】福缘居酒楼（河坊街店）\n菜系：杭帮菜\n评分：4.8分 人均：¥92\n电话：0571-87028866\n地址：杭州市上城区河坊街35号\n营业时间：11:00 - 21:00\n推荐菜：脆皮大肠、油爆虾、酒酿圆子、西湖牛肉羹"
        ),
        DeepDemoScenario(
            platform: .xiaoyuzhouPodcast,
            title: "小宇宙播客 + 逐字稿",
            subtitle: "提取 Shownotes 全文与音频直链转写",
            sourceURL: "https://www.xiaoyuzhoufm.com/episode/demo-memory",
            hintCategory: .video,
            sampleContent: "【小宇宙播客】AI 浪潮观察 · 个人记忆系统为什么是下一代 OS？\n00:00 端侧记忆与云端推理的协同\n12:30 为什么用户需要一键闪记与 Persona 画像\n28:40 隐私脱敏与本地离线架构实践\nShownotes：本期深度拆解个人 AI 记忆产品的核心架构与多应用信息捕获方案。"
        ),
        DeepDemoScenario(
            platform: .taobao,
            title: "淘宝/京东好物比价",
            subtitle: "解析淘口令价格、规格与优惠",
            sourceURL: "https://m.tb.cn/demo-item",
            hintCategory: .product,
            sampleContent: "￥A9B8C7D6￥ 淘宝好物推荐：Apple AirPods Pro 2（USB-C版）券后到手 ¥1499，政府补贴立减 15%，支持 12 期免息。 #数码好物 #耳机推荐"
        ),
        DeepDemoScenario(
            platform: .railway12306,
            title: "12306 高铁行程入日历",
            subtitle: "识别车次时间地点并同步系统日历",
            sourceURL: nil,
            hintCategory: .schedule,
            sampleContent: "【铁路12306】您已购买明天 08:30 上海虹桥站 → 杭州东站 G7505次列车，检票口 12A，05车厢06F座。"
        ),
        DeepDemoScenario(
            platform: .studyQuiz,
            title: "驾校 / 医学错题本",
            subtitle: "结构化整理题干、答案与解析要点",
            sourceURL: nil,
            hintCategory: .article,
            sampleContent: "【驾校宝典错题】夜间在没有照明或照明不良的道路上行驶，车速低于 30 公里/小时应使用什么灯光？\n正确答案：近光灯\n试题解析：车速低于 30km/h 且无对向来车时使用近光灯；会车距对向来车 150 米以外应改用近光灯。"
        )
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 说明卡片
                VStack(alignment: .leading, spacing: 8) {
                    Label("如何突破 iOS 沙盒读取原帖全部内容？", systemImage: "arrow.triangle.branch")
                        .font(.headline)
                        .foregroundStyle(Color(hex: "#6366F1"))
                    Text("通过**「分享扩展直传（含视频/9图）+ GET短链解包 + SSR/JSON-LD全文解析 + 截屏二维码识别 + 原生音视频口播转写/关键帧OCR」**五通道融合架构，完整获取帖子全文、原图、B站/小宇宙字幕与视频逐字稿、探店电话与团购卡片。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("提示：对于需要登录态的私密页面，受平台安全策略限制，不会绕过鉴权，而是自动回退为口令文案 + 多图长截屏 OCR 拼接 / 相册录屏转写。")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(16)
                .fluidCard()

                // 一键深度抓取演示
                VStack(alignment: .leading, spacing: 10) {
                    Text("一键体验 \(deepDemos.count) 大主流应用深度抓取")
                        .font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(deepDemos) { demo in
                            Button {
                                Task {
                                    if let item = await viewModel.captureMemory(
                                        text: demo.sampleContent,
                                        sourceApp: demo.platform.displayName,
                                        sourceURL: demo.sourceURL,
                                        hintCategory: demo.hintCategory
                                    ) {
                                        viewModel.activeMemoryDetail = item
                                    }
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: demo.platform.systemImage)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(Color(hex: demo.platform.accentHex))
                                        Spacer()
                                        Text(demo.platform.displayName)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Text(demo.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(demo.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fluidCard(cornerRadius: 14)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isProcessingCapture)
                        }
                    }
                }

                // 6 大场景 · 24+ 应用支持清单
                ForEach(PlatformGroup.allCases) { group in
                    let apps = SupportedAppPlatform.allCases.filter { $0.group == group }
                    VStack(alignment: .leading, spacing: 10) {
                        Label(group.rawValue, systemImage: group.systemImage)
                            .font(.headline)
                            .foregroundStyle(Color(hex: group.accentHex))

                        VStack(spacing: 8) {
                            ForEach(apps) { app in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 10) {
                                        Image(systemName: app.systemImage)
                                            .font(.subheadline)
                                            .foregroundStyle(.white)
                                            .frame(width: 30, height: 30)
                                            .background(Color(hex: app.accentHex), in: RoundedRectangle(cornerRadius: 8))
                                        VStack(alignment: .leading, spacing: 2) {
                                            HStack(spacing: 6) {
                                                Text(app.displayName)
                                                    .font(.subheadline.weight(.bold))
                                                if app.isFullLinkFetchSupported {
                                                    MemoryBadgeView(text: "支持回源", color: Color(hex: "#10B981"))
                                                }
                                            }
                                            Text(app.recommendedTrigger)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 6) {
                                            ForEach(app.capabilities, id: \.self) { cap in
                                                Text(cap)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3)
                                                    .background(Color(.tertiarySystemFill), in: Capsule())
                                            }
                                        }
                                    }
                                }
                                .padding(12)
                                .fluidCard(cornerRadius: 14)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("支持应用矩阵 (\(SupportedAppPlatform.allCases.count))")
        .navigationBarTitleDisplayMode(.inline)
    }
}
