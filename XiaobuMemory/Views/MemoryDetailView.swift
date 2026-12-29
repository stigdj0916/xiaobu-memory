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

                        if let meta = item.sourceMeta {
                            sourceMetaBanner(item, meta: meta)
                        }
                        if let pickup = item.pickup {
                            pickupCard(item, pickup: pickup)
                        }
                        if let place = item.place {
                            placeCard(item, place: place)
                        }
                        if let product = item.product {
                            productCard(item, product: product)
                        }
                        if let bill = item.bill {
                            billCard(bill)
                        }
                        if let schedule = item.schedule {
                            scheduleCard(item, schedule: schedule)
                        }
                        if let video = item.video {
                            videoChaptersCard(item, video: video)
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
                if item.sourceMeta?.isFullContentFetched == true {
                    MemoryBadgeView(text: "已抓全文", icon: "checkmark.seal.fill", color: Color(hex: "#10B981"))
                }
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

    private func sourceMetaBanner(_ item: MemoryItem, meta: SourceFetchMetadata) -> some View {
        HStack(spacing: 10) {
            Image(systemName: meta.isFullContentFetched ? "checkmark.circle.fill" : "info.circle.fill")
                .foregroundStyle(meta.isFullContentFetched ? Color(hex: "#10B981") : Color(hex: "#F59E0B"))
            VStack(alignment: .leading, spacing: 2) {
                Text(meta.authorName.map { "作者：\($0) · \(meta.fetchMethodDescription)" } ?? meta.fetchMethodDescription)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                if meta.fetchedImageCount > 0 {
                    Text("已关联 \(meta.fetchedImageCount) 张原图 / 配图")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let deep = meta.deepLinkURL ?? item.sourceURL, let url = URL(string: deep) {
                Link(destination: url) {
                    Text("原帖")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: "#6366F1").opacity(0.14), in: Capsule())
                }
            }
        }
        .padding(12)
        .fluidCard(cornerRadius: 14)
    }

    private func placeCard(_ item: MemoryItem, place: PlaceOrDealPayload) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(place.shopName)
                        .font(.headline)
                    HStack(spacing: 6) {
                        Text(place.platformName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let cuisine = place.categoryOrCuisine, !cuisine.isEmpty {
                            Text(cuisine)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Color(hex: "#F97316"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(hex: "#F97316").opacity(0.12), in: Capsule())
                        }
                    }
                }
                Spacer()
                if let rating = place.rating {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.caption)
                        Text(String(format: "%.1f", rating))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    .foregroundStyle(Color(hex: "#F97316"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(hex: "#F97316").opacity(0.14), in: Capsule())
                }
            }
            if let price = place.priceText {
                Label(price, systemImage: "yensign.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(hex: "#10B981"))
            }
            if let addr = place.address {
                Label(addr, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let phone = place.phoneNumber {
                Label("电话：\(phone)", systemImage: "phone.fill")
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            if let hours = place.businessHours {
                Label("营业时间：\(hours)", systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !place.highlights.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(place.highlights, id: \.self) { dish in
                            Text("推荐：\(dish)")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color(hex: "#F97316").opacity(0.12), in: Capsule())
                                .foregroundStyle(Color(hex: "#F97316"))
                        }
                    }
                }
            }
            HStack(spacing: 10) {
                if let query = (place.address ?? place.shopName).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                   let mapURL = URL(string: "http://maps.apple.com/?q=\(query)") {
                    Link(destination: mapURL) {
                        Label("Apple 地图导航", systemImage: "map.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(hex: "#F97316"))
                }
                if let phone = place.phoneNumber,
                   let telURL = URL(string: "tel://\(phone.filter { $0.isNumber || $0 == "+" || $0 == "-" })") {
                    Link(destination: telURL) {
                        Label("拨打商家电话", systemImage: "phone.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(Color(hex: "#10B981"))
                } else if let src = item.sourceURL, let url = URL(string: src) {
                    Link(destination: url) {
                        Label("打开原页面", systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(16)
        .fluidCard()
    }

    private func productCard(_ item: MemoryItem, product: ProductPayload) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(product.productName)
                        .font(.headline)
                    Text(product.platformName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let price = product.priceText {
                    Text(price)
                        .font(.title3.weight(.heavy).monospacedDigit())
                        .foregroundStyle(Color(hex: "#E11D48"))
                }
            }
            if let promo = product.specsOrPromo {
                Label(promo, systemImage: "tag.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(hex: "#E11D48"))
            }
            if let src = item.sourceURL, let url = URL(string: src) {
                Link(destination: url) {
                    Label("回到 \(product.platformName) 比价查看", systemImage: "arrow.up.right.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: "#E11D48"))
            }
        }
        .padding(16)
        .fluidCard()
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

    private func videoChaptersCard(_ item: MemoryItem, video: VideoSummaryPayload) -> some View {
        let detectedPlatform = item.sourceMeta?.platformRaw.flatMap(SupportedAppPlatform.init(rawValue:))
        return VStack(alignment: .leading, spacing: 10) {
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
            if let author = video.author {
                Text("作者 / UP主：\(author)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(video.chapters) { ch in
                HStack(alignment: .top, spacing: 10) {
                    if let jumpURL = detectedPlatform?.buildDeepLinkURL(sourceURL: item.sourceURL, bvid: video.bvid, videoSeconds: ch.seconds) {
                        Link(destination: jumpURL) {
                            Text(ch.timestamp)
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color(hex: "#EF4444"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color(hex: "#EF4444").opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                        }
                    } else {
                        Text(ch.timestamp)
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color(hex: "#EF4444"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color(hex: "#EF4444").opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ch.heading)
                            .font(.subheadline.weight(.semibold))
                        Text(ch.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let transcript = video.fullTranscript, !transcript.isEmpty {
                DisclosureGroup("查看完整 CC 字幕逐字稿") {
                    Text(transcript)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                        .textSelection(.enabled)
                }
                .font(.caption.weight(.semibold))
                .padding(.top, 4)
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
        let label = item.sourceMeta?.isFullContentFetched == true ? "查看原帖全文 / OCR 内容" : "查看 OCR / 原文内容"
        return DisclosureGroup(label) {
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
