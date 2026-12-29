import SwiftUI

struct MemoriesHomeView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @ObservedObject private var liveActivity = LiveActivityManager.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    // 1. 小布建议 · 流体云卡片横向滚动区
                    if !viewModel.suggestionCards.isEmpty {
                        suggestionSection
                    }

                    // 2. 分类横向胶囊筛选
                    categoryFilterBar

                    // 3. 记忆时间轴卡片列表
                    if viewModel.filteredMemories.isEmpty {
                        emptyStateView
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.filteredMemories) { item in
                                MemoryCardRow(item: item)
                                    .onTapGesture {
                                        viewModel.activeMemoryDetail = item
                                    }
                                    .contextMenu {
                                        if item.pickup != nil {
                                            Button {
                                                liveActivity.startOrUpdate(for: item)
                                                viewModel.showToast("已推送至灵动岛")
                                            } label: {
                                                Label("登上灵动岛（流体云）", systemImage: "platter.filled.top.iphone")
                                            }
                                            Button {
                                                viewModel.togglePickupCompleted(item)
                                            } label: {
                                                Label(item.pickup?.isCompleted == true ? "恢复待取" : "标记已取", systemImage: "checkmark.circle")
                                            }
                                        }
                                        Button(role: .destructive) {
                                            viewModel.deleteMemory(item)
                                        } label: {
                                            Label("删除记忆", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("小布记忆")
            .searchable(text: $viewModel.searchText, prompt: "意图搜索：取餐码、杭州美食、会议...")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    EngineModeSwitcherPill()
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        viewModel.captureInitialMode = .voice
                        viewModel.isShowingCaptureSheet = true
                    } label: {
                        Image(systemName: "mic.fill")
                            .font(.subheadline)
                            .foregroundStyle(Color(hex: "#06B6D4"))
                    }
                    .accessibilityLabel("随口记语音")
                }
            }
            .refreshable {
                viewModel.reloadAll()
            }
        }
    }

    private var suggestionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("小布建议 · 流体云", systemImage: "sparkle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                NavigationLink {
                    SupportedAppsMatrixView()
                } label: {
                    Label("\(SupportedAppPlatform.allCases.count)款支持应用", systemImage: "square.grid.3x3.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: "#6366F1"))
                }
                Text("· \(viewModel.memories.count) 条")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(viewModel.suggestionCards) { card in
                        SuggestionCardView(card: card) {
                            if let memID = card.targetMemoryID,
                               let found = viewModel.memories.first(where: { $0.id == memID }) {
                                viewModel.activeMemoryDetail = found
                            } else if card.targetCollectionID != nil {
                                viewModel.selectedTab = 1
                            }
                        } onIslandTap: {
                            if let memID = card.targetMemoryID,
                               let found = viewModel.memories.first(where: { $0.id == memID }) {
                                liveActivity.startOrUpdate(for: found)
                                viewModel.showToast("已同步至灵动岛（流体云）")
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "全部", isSelected: viewModel.selectedCategory == nil, color: Color(hex: "#6366F1")) {
                    viewModel.selectedCategory = nil
                }
                ForEach(MemoryCategory.allCases) { cat in
                    FilterChip(
                        title: cat.shortTitle,
                        icon: cat.systemImage,
                        isSelected: viewModel.selectedCategory == cat,
                        color: cat.accentColor
                    ) {
                        viewModel.selectedCategory = (viewModel.selectedCategory == cat) ? nil : cat
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("没有匹配的记忆", systemImage: "sparkles")
        } description: {
            Text("点击右下角「闪记」体验截图 OCR、取餐码上岛、随口记语音与视频摘要。")
        } actions: {
            Button("立即体验一键闪记") {
                viewModel.isShowingCaptureSheet = true
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.top, 40)
    }
}

private struct SuggestionCardView: View {
    let card: SuggestionCard
    let onTap: () -> Void
    let onIslandTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    MemoryBadgeView(text: card.badge, icon: card.icon, color: Color(hex: card.accentHex))
                    Spacer()
                    if card.kind == .pickupActive {
                        Button(action: onIslandTap) {
                            Image(systemName: "platter.filled.top.iphone")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color(hex: card.accentHex))
                                .padding(6)
                                .background(Color(hex: card.accentHex).opacity(0.14), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text(card.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(card.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(width: 235, alignment: .leading)
            .fluidCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }
}

private struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2)
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? color : Color(.secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct MemoryCardRow: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    let item: MemoryItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                MemoryBadgeView(text: item.category.title, icon: item.category.systemImage, color: item.category.accentColor)
                if item.sourceMeta?.isFullContentFetched == true {
                    MemoryBadgeView(text: "全文", icon: "checkmark.seal.fill", color: Color(hex: "#10B981"))
                }
                if item.wasPrivacyRedacted {
                    MemoryBadgeView(text: "已脱敏", icon: "checkmark.shield.fill", color: .green)
                }
                Spacer()
                Text(item.createdAt, style: .relative)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Text(item.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)

                if let pickup = item.pickup {
                    VStack(spacing: 2) {
                        Text(pickup.code)
                            .font(.title3.weight(.heavy).monospacedDigit())
                            .foregroundStyle(pickup.isCompleted ? Color.secondary : Color(hex: "#F59E0B"))
                        Text(pickup.isCompleted ? "已取" : pickup.kind.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(hex: "#F59E0B").opacity(pickup.isCompleted ? 0.08 : 0.14), in: RoundedRectangle(cornerRadius: 12))
                } else if let bill = item.bill {
                    Text(bill.formattedAmount)
                        .font(.headline.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(hex: "#10B981"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: "#10B981").opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                } else if let rating = item.place?.rating {
                    VStack(spacing: 1) {
                        Text(String(format: "%.1f分", rating))
                            .font(.subheadline.weight(.heavy).monospacedDigit())
                            .foregroundStyle(Color(hex: "#F97316"))
                        Text("探店")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color(hex: "#F97316").opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                } else if let price = item.product?.priceText {
                    Text(price)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(hex: "#E11D48"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color(hex: "#E11D48").opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }
            }

            if !item.imageFilenames.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(item.imageFilenames.prefix(3), id: \.self) { filename in
                            if let data = AppGroupStore.shared.loadImageData(filename: filename),
                               let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
            }

            HStack(spacing: 6) {
                if let col = viewModel.collection(for: item.collectionID) {
                    Text("📁 \(col.name)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Label(item.engineUsed.badgeTitle, systemImage: item.engineUsed.systemImage)
                    .font(.caption2)
                    .foregroundStyle(item.engineUsed.accentColor)
                Text("· \(item.sourceApp)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .fluidCard(cornerRadius: 18)
    }
}
