# xiaobu-memory · iOS 版「小布记忆」

基于 **SwiftUI (iOS 17+)** 复刻 OPPO ColorOS「小布记忆」核心体验的原生多 Target iOS 工程，并内置 **三种可实时切换的 AI 引擎模式**。

## 一、OPPO「小布记忆」核心功能与 iOS 技术映射

| 小布记忆 (ColorOS 15/16/17) 能力 | 原版体验 | 本项目 iOS 原生实现 |
| :--- | :--- | :--- |
| **AI 一键闪记（截图/多图/文章）** | 侧边快捷键 / 三指上滑抓取屏幕内容并智能摘要、打标 | `AppIntents` (`FlashCaptureScreenshotIntent`) + **动作按钮 / 轻点背面**快捷指令 + `XiaobuShareExtension` 分享扩展（支持最多 6 张配图与网页 URL） |
| **随口记（语音灵感）** | 长按闪记键说话，自动转为结构化笔记与待办 | 悬浮「闪记」胶囊**长按**启动 `VoiceRecorderService` (`AVAudioEngine` + 中文 `SFSpeechRecognizer`)，支持端侧离线识别 |
| **取餐码 / 取件码上流体云** | 奶茶咖啡与快递码自动飘进顶部流体云胶囊提醒 | `ActivityKit` + `WidgetKit` (`PickupCodeLiveActivity`)，一键登上 **iPhone 灵动岛**（紧凑态 / 最小态 / 展开态）与锁屏实时活动 |
| **记账单 & 专属账单合集** | 外卖、网购、小票一键记账并统计月度支出趋势 | 自动提取金额/商户/消费类目归入「专属账单合集」，采用原生 `SwiftCharts` 渲染分类统计图 |
| **记日程 / 待办 / 联系人** | 识别聊天截图日程与名片，联动系统应用 | `EventKit` 一键写入系统**日历 / 提醒事项**；`Contacts` 一键保存**通讯录** |
| **记视频（分段章节摘要）** | 提取长视频核心观点与时间戳章节 | 分享/粘贴 B站、YouTube、小红书视频链接与字幕，生成时间轴章节 (`VideoChapter`) |
| **智能记忆合集 (Collections)** | 自动归类碎片记忆并提炼精华攻略 | 内置 + 自定义智能合集，支持一键 AI 生成/更新**合集结构化精华综述 / 旅行攻略** |
| **记忆搜索、问答与 Persona X** | 自然语言意图搜索、合集深度问答、主动服务卡片 | 全部/单合集范围问答（附**可点击溯源引用卡片**）+ `PersonaEngine` 自动提炼画像与首页「小布建议」卡片 |

---

## 二、三种可自由切换的 AI 引擎模式

在应用**顶部胶囊**、**闪记面板**、**问小布页面**或**引擎与设置页面**均可随时切换以下三种模式，Share Extension 与快捷指令会同步读取当前选择：

1. **端云协同模式 (`hybrid`，默认推荐)**
   - 端侧先用 Apple `Vision` OCR 秒级提取截图文字并锁定取餐码/取件码/金额；
   - `PrivacyRedactor` 在端侧自动对**身份证号、银行卡号、手机号、验证码**执行掩码脱敏；
   - 再交由云端大模型（即使配置的是 DeepSeek 等纯文本模型也能解析截图）完成深度摘要、标签与合集归类；
   - **零 Key 或断网时自动无缝降级为纯端侧结果**，确保闪记永不失败。
2. **纯云端多模态模式 (`cloudMultimodal`)**
   - 直接通过 OpenAI Chat Completions 兼容接口传输截图 Base64 与文本，端到端完成结构化提取与深度 RAG 问答。
   - 内置预设：**DeepSeek**、**OpenAI GPT-4o**、**Google Gemini**、**通义千问 Qwen-VL** 以及**自定义兼容端点**（API Key 安全保存于 iOS `Keychain`）。
3. **纯端侧离线模式 (`onDeviceOnly`)**
   - **100% 离线本地运行，阻断一切外部 AI 网络请求**；
   - 基于 Apple `Vision` 高精度中英文 OCR、`Speech`（强制 `requiresOnDeviceRecognition = true`）、`NaturalLanguage` (`NLTagger` + `NLEmbedding` 语义匹配)、`NSDataDetector`（日期/电话检测）与本地规则引擎完成提取、统计与问答。

---

## 三、工程结构（3 个 Target）

```text
xiaobu-memory/
├── Shared/                        # 三端共享核心模块（严禁调用 UIApplication.shared）
│   ├── AI/                        # AIEngineProtocol / OnDevice / CloudMultimodal / Hybrid / Router
│   ├── LiveActivity/              # MemoryLiveActivityAttributes (ActivityKit)
│   ├── Models/                    # MemoryItem / Collection / Payload / Persona / Chat
│   ├── Security/                  # KeychainService / PrivacyRedactor
│   ├── Storage/                   # AppGroupStore（含无签名模拟器回退 + 演示种子数据）
│   └── Utils/                     # ColorHex
├── XiaobuMemory/                  # 主应用 Target（SwiftUI + AppIntents + EventKit）
│   ├── Intents/                   # 动作按钮 / 轻点背面 / Siri AppIntents
│   ├── Services/                  # LiveActivityManager / VoiceRecorder / SystemIntegration / PersonaEngine
│   ├── ViewModels/                # MemoryStoreViewModel + 6 个演示闪记场景
│   └── Views/                     # 记忆首页 / 详情 / 闪记工作台 / 合集图表 / 问小布 / 引擎设置 / 配置指南
├── XiaobuShareExtension/          # 系统分享扩展 Target（多图 / 链接 / 文本闪记）
├── XiaobuWidgetExtension/         # 灵动岛实时活动 + 桌面「小布建议」小组件 Target
├── XiaobuMemory.xcodeproj/        # Xcode 15/16+ 可直接打开的工程文件
├── project.yml                    # XcodeGen 工程描述文件
├── ShortcutsGuide.md              # 动作按钮 / 轻点背面配置图文教程
└── .github/workflows/ios-build.yml
```

---

## 四、在 Mac / Xcode 中运行

1. 克隆仓库后，直接双击打开 **`XiaobuMemory.xcodeproj`**（或若已安装 XcodeGen，也可运行 `xcodegen generate` 重新生成）。
2. 在 Signing & Capabilities 中：
   - **模拟器运行**：无需配置开发者团队，项目已内置 **App Group 无签名回退至沙盒 Documents** 的兼容逻辑，选择 `iPhone 16 Pro` 等 iOS 17+ 模拟器直接点击 **Run (⌘R)** 即可体验完整演示数据。
   - **真机运行**：将 3 个 Target（`XiaobuMemory`、`XiaobuShareExtension`、`XiaobuWidgetExtension`）切换为你的 Apple Developer Team，并确保三者使用相同的 App Group ID（`group.com.stigdj0916.xiaobumemory`）。
3. 首次打开后，可点击右下角 **「闪记」** 体验 6 个内置场景（喜茶取餐码上灵动岛、丰巢短信脱敏、小票记账、微信日程同步日历、B站长视频章节摘要、名片保存通讯录）。
4. 动作按钮与背面轻点设置方法请查看 [ShortcutsGuide.md](ShortcutsGuide.md)。

## 五、说明

本项目为个人学习与原型复刻项目，与 OPPO 官方「小布记忆」应用无关。所有云端 API Key 均仅存于用户设备本地 iOS `Keychain`。
