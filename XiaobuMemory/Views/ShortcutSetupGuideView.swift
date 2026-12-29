import SwiftUI

struct ShortcutSetupGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("在 iPhone 上复刻「物理按键一键闪记」", systemImage: "bolt.circle.fill")
                        .font(.headline)
                        .foregroundStyle(Color(hex: "#6366F1"))
                    Text("iOS 虽然限制后台静默截图，但通过「AppIntents + 系统快捷指令」，可以将侧边**动作按钮 (Action Button)** 或 **轻点背面 (Back Tap)** 变成与 ColorOS 侧边闪记键完全一致的体验。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .fluidCard()

                stepCard(
                    number: 1,
                    title: "创建「小布一键闪记」快捷指令",
                    detail: "打开 iOS 系统「快捷指令」App → 点击右上角「+」→ 添加以下两个动作：\n• 动作 1：「截屏」（Take Screenshot）\n• 动作 2：「用小布记忆一键闪记」（传入变量「截屏」）"
                )
                stepCard(
                    number: 2,
                    title: "绑定到动作按钮（iPhone 15 Pro 及以上）",
                    detail: "打开「设置」→「操作按钮」→ 滑动至「快捷指令」→ 选择刚才创建的「小布一键闪记」。之后浏览小红书、公众号、取餐码时，长按侧边按钮即可秒级闪记并自动登上灵动岛！"
                )
                stepCard(
                    number: 3,
                    title: "或绑定到轻点背面（全系 iPhone）",
                    detail: "打开「设置」→「辅助功能」→「触控」→「轻点背面」→ 选择「轻点两下」或「轻点三下」→ 勾选「小布一键闪记」。"
                )
                stepCard(
                    number: 4,
                    title: "进阶：「复制链接 + 动作按钮」抓取原帖全文",
                    detail: "新建快捷指令：\n• 动作 1：「获取剪贴板」（Get Clipboard）\n• 动作 2：「截屏」（Take Screenshot）\n• 动作 3：「小布全能闪记（截屏+口令全文）」（分别传入剪贴板与截屏）\n在小红书、抖音、B站、美团、淘宝复制口令或链接后按下动作按钮，即可回源拉取完整正文、多图与字幕章节！"
                )
                stepCard(
                    number: 5,
                    title: "分享扩展（推荐免跳出抓取全文与多图）",
                    detail: "在 Safari、小红书、B站、抖音、公众号、美团、大众点评中点击「分享」→ 找到「小布记忆闪记」，即可自动识别来源平台并拉取完整正文与最多 9 张配图。"
                )
                stepCard(
                    number: 6,
                    title: "需登录页：多张连续截图自动去重拼接",
                    detail: "对于微信聊天记录或需要登录态的 App 内订单页，在「闪记 → 截图识别」中一次选中 2~9 张连续滚动截图，端侧将自动识别重叠行并拼接为完整长文。"
                )
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("一键闪记配置指南")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepCard(number: Int, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color(hex: "#6366F1"), in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fluidCard()
    }
}
