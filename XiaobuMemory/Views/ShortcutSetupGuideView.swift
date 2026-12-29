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
                    title: "分享扩展（跨应用保存多图与链接）",
                    detail: "在 Safari、小红书、B站、微信中点击「分享」→ 找到「小布记忆闪记」，即可在不跳出当前 App 的情况下抓取文字、链接和多张配图。"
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
