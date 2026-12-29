import SwiftUI

struct CollectionsView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @State private var isShowingNewCollection = false
    @State private var newName = ""
    @State private var newDescription = ""
    @State private var newKeywords = ""
    @State private var newAccentHex = "#6366F1"

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private let palette = ["#6366F1", "#3B82F6", "#10B981", "#F59E0B", "#EF4444", "#06B6D4", "#EC4899"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("自动归类碎片记忆，支持一键 AI 提炼合集精华总结或旅行攻略。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(viewModel.collections) { col in
                            let count = viewModel.memories(in: col).count
                            NavigationLink {
                                CollectionDetailView(collectionID: col.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Image(systemName: col.icon)
                                            .font(.title3.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .frame(width: 40, height: 40)
                                            .background(Color(hex: col.accentHex), in: RoundedRectangle(cornerRadius: 12))
                                        Spacer()
                                        Text("\(count)")
                                            .font(.title3.weight(.bold).monospacedDigit())
                                            .foregroundStyle(.primary)
                                    }

                                    Text(col.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    Text(col.description)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)

                                    if col.aiDigestMarkdown != nil {
                                        MemoryBadgeView(text: "已生成 AI 攻略", icon: "sparkles", color: Color(hex: col.accentHex))
                                    }
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fluidCard(cornerRadius: 18)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 96)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("智能合集")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingNewCollection = true
                    } label: {
                        Label("新建合集", systemImage: "folder.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $isShowingNewCollection) {
                NavigationStack {
                    Form {
                        Section("合集信息") {
                            TextField("例如：日本关西旅行 / 驾照错题本", text: $newName)
                            TextField("合集用途说明", text: $newDescription)
                            TextField("自动匹配关键词（逗号分隔）", text: $newKeywords)
                        }
                        Section("主题色") {
                            HStack(spacing: 12) {
                                ForEach(palette, id: \.self) { hex in
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(.white, lineWidth: newAccentHex == hex ? 3 : 0)
                                        )
                                        .shadow(radius: newAccentHex == hex ? 3 : 0)
                                        .onTapGesture { newAccentHex = hex }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .navigationTitle("新建智能合集")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("取消") { isShowingNewCollection = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("创建") {
                                let kws = newKeywords
                                    .components(separatedBy: CharacterSet(charactersIn: ",， "))
                                    .map { $0.trimmingCharacters(in: .whitespaces) }
                                    .filter { !$0.isEmpty }
                                viewModel.createCollection(
                                    name: newName,
                                    icon: "folder.fill",
                                    accentHex: newAccentHex,
                                    description: newDescription.isEmpty ? "自动聚合相关主题记忆" : newDescription,
                                    keywords: kws
                                )
                                newName = ""
                                newDescription = ""
                                newKeywords = ""
                                isShowingNewCollection = false
                            }
                            .bold()
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }
}
