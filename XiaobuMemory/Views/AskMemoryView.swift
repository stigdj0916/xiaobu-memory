import SwiftUI

struct AskMemoryView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @State private var questionText = ""
    @State private var selectedScopeCollectionID: UUID? = nil

    private let quickPrompts = [
        "我有哪些待取的取餐码和取件码？",
        "汇总一下我的杭州旅行攻略和美食",
        "最近账单总共花了多少钱？",
        "我明天有什么会议或待办事项？"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 问答范围选择（全部记忆 / 某个特定合集）
                scopeSelectorBar
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground))

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            if viewModel.chatMessages.isEmpty {
                                welcomeCard
                            } else {
                                ForEach(viewModel.chatMessages) { msg in
                                    ChatBubbleView(message: msg) { citedID in
                                        if let found = viewModel.memories.first(where: { $0.id == citedID }) {
                                            viewModel.activeMemoryDetail = found
                                        }
                                    }
                                    .id(msg.id)
                                }
                            }

                            if viewModel.isAskingQuestion {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("小布正在检索记忆库（\(viewModel.settings.mode.badgeTitle)）...")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .fluidCard(cornerRadius: 14)
                            }
                        }
                        .padding(16)
                    }
                    .onChange(of: viewModel.chatMessages.count) { _, _ in
                        if let lastID = viewModel.chatMessages.last?.id {
                            withAnimation {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }

                // 底部输入框
                HStack(spacing: 10) {
                    TextField("向小布提问你的任意记忆...", text: $questionText, axis: .vertical)
                        .lineLimit(1...3)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))

                    Button {
                        let q = questionText
                        questionText = ""
                        Task {
                            await viewModel.sendQuestion(q, scopeCollectionID: selectedScopeCollectionID)
                        }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(questionText.trimmingCharacters(in: .whitespaces).isEmpty ? Color.secondary : Color(hex: "#6366F1"))
                    }
                    .disabled(questionText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isAskingQuestion)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.bar)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("问小布")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("清空") {
                        viewModel.clearChatHistory()
                    }
                    .disabled(viewModel.chatMessages.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EngineModeSwitcherPill()
                }
            }
        }
    }

    private var scopeSelectorBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                scopeChip(title: "全部记忆", id: nil)
                ForEach(viewModel.collections) { col in
                    scopeChip(title: col.name, id: col.id)
                }
            }
        }
    }

    private func scopeChip(title: String, id: UUID?) -> some View {
        let selected = selectedScopeCollectionID == id
        return Button {
            selectedScopeCollectionID = id
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? .white : .primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(selected ? Color(hex: "#6366F1") : Color(.tertiarySystemFill), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(Color(hex: "#6366F1"))
                Text("有记忆的小布，自然更懂你")
                    .font(.headline)
            }
            Text("当前引擎：**\(viewModel.settings.mode.title)** · 支持基于全部记忆或指定合集深度问答，所有回答附带可点击溯源卡片。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                ForEach(quickPrompts, id: \.self) { prompt in
                    Button {
                        Task {
                            await viewModel.sendQuestion(prompt, scopeCollectionID: selectedScopeCollectionID)
                        }
                    } label: {
                        HStack {
                            Text(prompt)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .fluidCard()
    }
}

private struct ChatBubbleView: View {
    let message: ChatMessage
    let onTapCitation: (UUID) -> Void

    var body: some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 8) {
            HStack {
                if message.role == .user { Spacer(minLength: 48) }

                VStack(alignment: .leading, spacing: 6) {
                    Text(LocalizedStringKey(message.content))
                        .font(.subheadline)
                        .foregroundStyle(message.role == .user ? .white : .primary)

                    if let engine = message.engineUsed, message.role == .assistant {
                        Label("由「\(engine.badgeTitle)」生成", systemImage: engine.systemImage)
                            .font(.caption2)
                            .foregroundStyle(engine.accentColor)
                    }
                }
                .padding(12)
                .background(
                    message.role == .user
                        ? AnyShapeStyle(Color(hex: "#6366F1"))
                        : AnyShapeStyle(.regularMaterial),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )

                if message.role == .assistant { Spacer(minLength: 24) }
            }

            if !message.citations.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(message.citations) { cite in
                            Button {
                                onTapCitation(cite.memoryID)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: cite.category.systemImage)
                                        .font(.caption2)
                                        .foregroundStyle(cite.category.accentColor)
                                    Text(cite.title)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}
