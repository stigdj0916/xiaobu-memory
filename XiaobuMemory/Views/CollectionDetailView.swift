import SwiftUI
import Charts
import UniformTypeIdentifiers

struct CollectionDetailView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @State private var isImportingCSV = false
    let collectionID: UUID

    private var collection: MemoryCollection? {
        viewModel.collections.first { $0.id == collectionID }
    }

    var body: some View {
        Group {
            if let col = collection {
                let items = viewModel.memories(in: col)
                let isBillCollection = col.linkedCategories.contains(.bill)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        headerCard(col, itemCount: items.count)

                        if isBillCollection {
                            billChartSection(items: items)
                        }

                        digestSection(col)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("合集内记忆（\(items.count)）")
                                .font(.headline)
                            if items.isEmpty {
                                Text("暂无关联记忆，闪记相关内容时将自动归入此合集。")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 12)
                            } else {
                                ForEach(items) { item in
                                    MemoryCardRow(item: item)
                                        .onTapGesture {
                                            viewModel.activeMemoryDetail = item
                                        }
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle(col.name)
                .navigationBarTitleDisplayMode(.inline)
                .fileImporter(
                    isPresented: $isImportingCSV,
                    allowedContentTypes: [.commaSeparatedText, .plainText],
                    allowsMultipleSelection: false
                ) { result in
                    if case .success(let urls) = result, let url = urls.first {
                        let accessed = url.startAccessingSecurityScopedResource()
                        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                        if let csv = try? String(contentsOf: url, encoding: .utf8) {
                            viewModel.importBillCSV(csv)
                        }
                    }
                }
            } else {
                ContentUnavailableView("合集不存在", systemImage: "folder.badge.questionmark")
            }
        }
    }

    private func headerCard(_ col: MemoryCollection, itemCount: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: col.icon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Color(hex: col.accentHex), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(col.name)
                    .font(.title3.weight(.bold))
                Text(col.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !col.autoMatchKeywords.isEmpty {
                    Text("自动匹配：\(col.autoMatchKeywords.prefix(5).joined(separator: " · "))")
                        .font(.caption2)
                        .foregroundStyle(Color(hex: col.accentHex))
                }
            }
            Spacer()
        }
        .padding(16)
        .fluidCard()
    }

    private func digestSection(_ col: MemoryCollection) -> some View {
        let isLoading = viewModel.generatingDigestCollectionID == col.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("AI 精华总结 / 攻略", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Button {
                    Task { await viewModel.generateDigest(for: col) }
                } label: {
                    if isLoading {
                        ProgressView()
                    } else {
                        Label(col.aiDigestMarkdown == nil ? "一键生成" : "重新提炼", systemImage: "wand.and.stars")
                            .font(.caption.weight(.semibold))
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: col.accentHex))
                .controlSize(.small)
                .disabled(isLoading)
            }

            if let md = col.aiDigestMarkdown {
                Text(LocalizedStringKey(md))
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                if let date = col.digestUpdatedAt {
                    Text("更新于 \(date.formatted(date: .abbreviated, time: .shortened)) · 引擎：\(viewModel.settings.mode.badgeTitle)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("点击右上角「一键生成」，让 \(viewModel.settings.mode.title) 引擎将合集内碎片信息提炼为结构化总结或专属行程攻略。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func billChartSection(items: [MemoryItem]) -> some View {
        let bills = items.compactMap(\.bill)
        let total = bills.reduce(0.0) { $0 + $1.amount }
        var grouped: [String: Double] = [:]
        for b in bills {
            grouped[b.expenseCategory, default: 0] += b.amount
        }
        let slices = grouped.map { CategorySpend(category: $0.key, amount: $0.value) }
            .sorted { $0.amount > $1.amount }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("账单消费统计（11 类精细分类）")
                        .font(.headline)
                    Text("共 \(bills.count) 笔 · 预算 ¥\(String(format: "%.0f", viewModel.persona.spendingMonthlyBudget))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(String(format: "¥%.2f", total))
                    .font(.title2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(Color(hex: "#10B981"))
            }

            if !slices.isEmpty {
                Chart(slices) { slice in
                    BarMark(
                        x: .value("金额", slice.amount),
                        y: .value("类目", slice.category)
                    )
                    .foregroundStyle(Color(hex: "#10B981").gradient)
                    .cornerRadius(6)
                }
                .frame(height: max(120, CGFloat(slices.count) * 34))
            }

            HStack(spacing: 10) {
                Button {
                    isImportingCSV = true
                } label: {
                    Label("导入微信/支付宝 CSV", systemImage: "square.and.arrow.down")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "#10B981"))

                Button {
                    viewModel.importSampleBillCSV()
                } label: {
                    Label("体验示例账单", systemImage: "sparkles")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .fluidCard()
    }
}

private struct CategorySpend: Identifiable {
    let id = UUID()
    let category: String
    let amount: Double
}
