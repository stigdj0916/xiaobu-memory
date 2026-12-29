import SwiftUI

struct SettingsAndEngineView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @State private var apiKeyDraft: String = ""
    @State private var isTestingConnection = false
    @State private var connectionResult: String? = nil
    @State private var isExportingSheet = false
    @State private var exportJSONString = ""

    var body: some View {
        NavigationStack {
            Form {
                // 1. 核心：三种 AI 引擎模式切换
                Section {
                    ForEach(AIEngineMode.allCases) { mode in
                        let isSelected = viewModel.settings.mode == mode
                        Button {
                            viewModel.switchEngineMode(mode)
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: mode.systemImage)
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? .white : mode.accentColor)
                                    .frame(width: 38, height: 38)
                                    .background(isSelected ? mode.accentColor : mode.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(mode.title)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(mode.accentColor)
                                        }
                                    }
                                    Text(mode.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("隐私级别：\(mode.privacyLevel)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(mode.accentColor)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("AI 引擎模式（随时切换，实时生效）")
                } footer: {
                    Text("Share Extension 分享扩展与动作按钮快捷指令会自动读取此处选中的引擎模式。")
                }

                // 2. 云端大模型配置（用于「端云协同」与「纯云端多模态」）
                Section {
                    Picker("模型服务预设", selection: Binding(
                        get: { viewModel.settings.cloudPreset },
                        set: { preset in
                            var updated = viewModel.settings
                            updated.applyPreset(preset)
                            viewModel.updateSettings(updated)
                            apiKeyDraft = KeychainService.shared.readAPIKey(for: preset) ?? ""
                            connectionResult = nil
                        }
                    )) {
                        ForEach(CloudProviderPreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }

                    Text(viewModel.settings.cloudPreset.hint)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextField("Base URL", text: Binding(
                        get: { viewModel.settings.baseURL },
                        set: { val in
                            var updated = viewModel.settings
                            updated.baseURL = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    TextField("模型名称", text: Binding(
                        get: { viewModel.settings.modelName },
                        set: { val in
                            var updated = viewModel.settings
                            updated.modelName = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    SecureField("API Key（安全存储于 iOS Keychain）", text: $apiKeyDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    HStack {
                        Button("保存 Key") {
                            viewModel.saveAPIKey(apiKeyDraft, for: viewModel.settings.cloudPreset)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button {
                            Task { await runConnectionTest() }
                        } label: {
                            if isTestingConnection {
                                ProgressView()
                            } else {
                                Text("测试连通性")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(isTestingConnection)

                        Spacer()
                        if viewModel.hasAPIKey(for: viewModel.settings.cloudPreset) {
                            Label("已配置", systemImage: "key.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }

                    if let connectionResult {
                        Text(connectionResult)
                            .font(.caption)
                            .foregroundStyle(connectionResult.contains("成功") ? .green : .red)
                    }
                } header: {
                    Text("云端大模型配置（OpenAI 兼容）")
                }

                // 3. 隐私与灵动岛
                Section("隐私脱敏与流体云") {
                    Toggle("端云协同模式启用端侧隐私脱敏", isOn: Binding(
                        get: { viewModel.settings.enablePrivacyRedactionInHybrid },
                        set: { val in
                            var updated = viewModel.settings
                            updated.enablePrivacyRedactionInHybrid = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    Toggle("识别取餐/取件码后自动登上灵动岛", isOn: Binding(
                        get: { viewModel.settings.autoStartLiveActivityForCodes },
                        set: { val in
                            var updated = viewModel.settings
                            updated.autoStartLiveActivityForCodes = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    Toggle("允许从分享链接回源抓取原帖全文/字幕", isOn: Binding(
                        get: { viewModel.settings.allowSourceLinkDeepFetch },
                        set: { val in
                            var updated = viewModel.settings
                            updated.allowSourceLinkDeepFetch = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    TextField("可选：自定义开源媒体解析网关 URL（留空使用官方公开接口）", text: Binding(
                        get: { viewModel.settings.customMediaParserEndpoint },
                        set: { val in
                            var updated = viewModel.settings
                            updated.customMediaParserEndpoint = val
                            viewModel.updateSettings(updated)
                        }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.caption)
                }

                // 4. iPhone 动作按钮 & 轻点背面配置指南
                Section("一键闪记系统触发入口") {
                    NavigationLink {
                        SupportedAppsMatrixView()
                    } label: {
                        Label("支持应用全矩阵（\(SupportedAppPlatform.allCases.count) 款应用与演示）", systemImage: "square.grid.3x3.fill")
                    }
                    NavigationLink {
                        ShortcutSetupGuideView()
                    } label: {
                        Label("配置动作按钮 / 轻点背面 / 全能口令闪记", systemImage: "iphone.radiowaves.left.and.right")
                    }
                    NavigationLink {
                        PersonaProfileView()
                    } label: {
                        Label("查看 Persona X 个人记忆画像", systemImage: "person.text.rectangle.fill")
                    }
                }

                // 5. 数据管理
                Section("数据与存储") {
                    HStack {
                        Text("共享存储通道")
                        Spacer()
                        Text(AppGroupStore.shared.isUsingAppGroup ? "App Group 共享" : "模拟器沙盒回退")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button("导出全部记忆 (JSON)") {
                        if let data = viewModel.exportJSONData(),
                           let text = String(data: data, encoding: .utf8) {
                            exportJSONString = text
                            isExportingSheet = true
                        }
                    }
                    Button("重置为演示种子数据", role: .destructive) {
                        viewModel.resetDemoData()
                    }
                }
            }
            .navigationTitle("引擎与设置")
            .onAppear {
                apiKeyDraft = KeychainService.shared.readAPIKey(for: viewModel.settings.cloudPreset) ?? ""
            }
            .sheet(isPresented: $isExportingSheet) {
                NavigationStack {
                    ScrollView {
                        Text(exportJSONString)
                            .font(.caption.monospaced())
                            .padding(16)
                            .textSelection(.enabled)
                    }
                    .navigationTitle("导出 JSON")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("完成") { isExportingSheet = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            ShareLink(item: exportJSONString)
                        }
                    }
                }
            }
        }
    }

    private func runConnectionTest() async {
        isTestingConnection = true
        connectionResult = nil
        defer { isTestingConnection = false }
        let key = apiKeyDraft.isEmpty ? (KeychainService.shared.readAPIKey(for: viewModel.settings.cloudPreset) ?? "") : apiKeyDraft
        do {
            let reply = try await AIEngineRouter.shared.cloudEngine.testConnection(settings: viewModel.settings, apiKey: key)
            connectionResult = "连接成功：\(reply.prefix(40))"
        } catch {
            connectionResult = "连接失败：\(error.localizedDescription)"
        }
    }
}

struct PersonaProfileView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel

    var body: some View {
        List {
            Section("偏好与习惯特征") {
                ForEach(viewModel.persona.traits, id: \.self) { trait in
                    Label(trait, systemImage: "sparkles")
                }
            }
            Section("高频记忆主题") {
                ForEach(viewModel.persona.favoriteTopics, id: \.self) { topic in
                    Label("#\(topic)", systemImage: "tag.fill")
                }
            }
            Section("账单预算") {
                HStack {
                    Text("月度预算目标")
                    Spacer()
                    Text(String(format: "¥%.0f", viewModel.persona.spendingMonthlyBudget))
                        .bold()
                }
            }
        }
        .navigationTitle("Persona X 记忆画像")
    }
}
