import SwiftUI

struct MemoryDetailView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @ObservedObject private var liveActivity = LiveActivityManager.shared
    @Environment(\.dismiss) private var dismiss

    let memoryID: UUID

    private var item: MemoryItem? {
        viewModel.memories.first { $0.id == memoryID }
    }

    var body: some View {
        Group {
            if let item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        headerSection(item)

                        if let pickup = item.pickup {
                            pickupCard(item, pickup: pickup)
                        }
                        if let bill = item.bill {
                            billCard(bill)
                        }
                        if let schedule = item.schedule {
                            scheduleCard(item, schedule: schedule)
                        }
                        if let video = item.video {
                            videoChaptersCard(video)
                        }
                        if let contact = item.contact {
                            contactCard(item, contact: contact)
                        }

                        summaryCard(item)

                        if !item.todos.isEmpty {
                            todosCard(item)
                        }

                        if !item.imageFilenames.isEmpty {
                            imagesGallery(item)
                        }

                        rawContentCard(item)
                        engineTraceCard(item)
                    }
                    .padding(16)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("记忆详情")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("关闭") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Menu("移动到合集") {
                                Button("不归属合集") {
                                    viewModel.assignCollection(nil, to: item)
                                }
                                ForEach(viewModel.collections) { col in
                                    Button(col.name) {
                                        viewModel.assignCollection(col.id, to: item)
                                    }
                                }
                            }
                            ShareLink(item: "\(item.title)\n\n\(item.summary)\n\n\(item.rawContent)") {
                                Label("分享记忆内容", systemImage: "square.and.arrow.up")
                            }
                            Divider()
                            Button(role: .destructive) {
                                viewModel.deleteMemory(item)
                                dismiss()
                            } label: {
                                Label("删除记忆", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            } else {
                ContentUnavailableView("记忆不存在或已删除", systemImage: "doc.questionmark")
            }
        }
    }

    private func headerSection(_ item: MemoryItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                MemoryBadgeView(text: item.category.title, icon: item.category.systemImage, color: item.category.accentColor)
                MemoryBadgeView(text: item.engineUsed.badgeTitle, icon: item.engineUsed.systemImage, color: item.engineUsed.accentColor)
                if item.wasPrivacyRedacted {
                    MemoryBadgeView(text: "端侧脱敏", icon: "checkmark.shield.fill", color: .green)
                }
            }
            Text(item.title)
                .font(.title2.weight(.bold))
            Text("\(item.sourceApp) · \(item.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func pickupCard(_ item: MemoryItem, pickup: PickupCodePayload) -> some View {
        let onIsland = liveActivity.isOnIsland(memoryID: item.id)
        return VStack(spacing: 12) {
            HStack {
                Label(pickup.merchantOrStation, systemImage: pickup.kind.systemImage)
                    .font(.headline)
                Spacer()
                Text(pickup.isCompleted ? "已完成" : "待领取")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(pickup.isCompleted ? .secondary : Color(hex: "#F59E0B"))
            }
            Text(pickup.code)
                .font(.system(size: 40, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(pickup.isCompleted ? Color.secondary : Color(hex: "#F59E0B"))
            if let loc = pickup.addressOrLocker {
                Text(loc)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Button {
                    if onIsland {
                        liveActivity.end(memoryID: item.id)
                        viewModel.showToast("已从灵动岛收起")
                    } else {
                        liveActivity.startOrUpdate(for: item)
                        viewModel.showToast("已登上灵动岛（流体云）")
                    }
                } label: {
                    Label(onIsland ? "从灵动岛收起" : "登上灵动岛", systemImage: "platter.filled.top.iphone")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "#F59E0B"))
                .disabled(pickup.isCompleted)

                Button {
                    viewModel.togglePickupCompleted(item)
                } label: {
                    Label(pickup.isCompleted ? "恢复待取" : "标记已取", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func billCard(_ bill: BillPayload) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(bill.merchant)
                    .font(.headline)
                Text("类目：\(bill.expenseCategory)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(bill.formattedAmount)
                .font(.title.weight(.bold).monospacedDigit())
                .foregroundStyle(Color(hex: "#10B981"))
        }
        .padding(16)
        .fluidCard()
    }

    private func scheduleCard(_ item: MemoryItem, schedule: SchedulePayload) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(schedule.eventTitle)
                .font(.headline)
            Label(schedule.startDate.formatted(date: .abbreviated, time: .shortened), systemImage: "clock.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let loc = schedule.location {
                Label(loc, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                Button {
                    Task { await viewModel.syncScheduleToCalendar(item) }
                } label: {
                    Label(schedule.syncedToCalendar ? "已入日历" : "写入日历", systemImage: "calendar.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "#8B5CF6"))

                Button {
                    Task { await viewModel.syncScheduleToReminders(item) }
                } label: {
                    Label(schedule.syncedToReminders ? "已入提醒" : "写入提醒", systemImage: "checklist")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func videoChaptersCard(_ video: VideoSummaryPayload) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("\(video.platform) · 视频章节摘要", systemImage: "play.rectangle.fill")
                    .font(.headline)
                Spacer()
                if let dur = video.durationText {
                    Text(dur)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(video.chapters) { ch in
                HStack(alignment: .top, spacing: 10) {
                    Text(ch.timestamp)
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color(hex: "#EF4444"))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color(hex: "#EF4444").opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ch.heading)
                            .font(.subheadline.weight(.semibold))
                        Text(ch.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func contactCard(_ item: MemoryItem, contact: ContactPayload) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(contact.name)
                .font(.headline)
            if let org = contact.organization { Text(org).font(.subheadline).foregroundStyle(.secondary) }
            if let phone = contact.phone { Label(phone, systemImage: "phone.fill").font(.subheadline) }
            if let email = contact.email { Label(email, systemImage: "envelope.fill").font(.subheadline) }
            Button {
                Task { await viewModel.saveContactToAddressBook(item) }
            } label: {
                Label("一键存入系统通讯录", systemImage: "person.crop.circle.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(hex: "#EC4899"))
        }
        .padding(16)
        .fluidCard()
    }

    private func summaryCard(_ item: MemoryItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("AI 摘要与要点", systemImage: "sparkles")
                .font(.headline)
            Text(item.summary)
                .font(.body)
            if !item.markdownPoints.isEmpty {
                Divider()
                ForEach(item.markdownPoints, id: \.self) { point in
                    HStack(alignment: .top, spacing: 6) {
                        Text("•").bold().foregroundStyle(item.category.accentColor)
                        Text(point).font(.subheadline)
                    }
                }
            }
            if !item.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(item.tags, id: \.self) { tag in
                            Text("#\(tag)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func todosCard(_ item: MemoryItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("提取待办清单", systemImage: "checklist")
                .font(.headline)
            ForEach(item.todos) { todo in
                Button {
                    viewModel.toggleTodo(item, todoID: todo.id)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(todo.isDone ? .green : .secondary)
                        Text(todo.text)
                            .font(.subheadline)
                            .strikethrough(todo.isDone)
                            .foregroundStyle(todo.isDone ? .secondary : .primary)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func imagesGallery(_ item: MemoryItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("闪记原图（\(item.imageFilenames.count) 张）", systemImage: "photo.on.rectangle.angled")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(item.imageFilenames, id: \.self) { filename in
                        if let data = AppGroupStore.shared.loadImageData(filename: filename),
                           let uiImage = UIImage(data: data) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 180, height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func rawContentCard(_ item: MemoryItem) -> some View {
        DisclosureGroup("查看 OCR / 原文内容") {
            Text(item.rawContent)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .textSelection(.enabled)
        }
        .padding(16)
        .fluidCard()
    }

    private func engineTraceCard(_ item: MemoryItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.engineUsed.systemImage)
                .foregroundStyle(item.engineUsed.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("本次解析引擎：\(item.engineUsed.title)")
                    .font(.caption.weight(.semibold))
                Text(item.processingPipelineNote ?? item.engineUsed.privacyLevel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .fluidCard(cornerRadius: 14)
    }
}
