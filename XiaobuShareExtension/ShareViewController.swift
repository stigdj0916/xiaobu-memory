import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 系统分享扩展（Share Extension）：
/// 用户可在小红书、微信、Safari、B站 等任意 App 内点击「分享 → 小布记忆闪记」，无需跳转即可保存多图/链接/文本。
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()

        let rootView = ShareExtensionSheet(
            extensionContext: extensionContext,
            onFinish: { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
            },
            onCancel: { [weak self] in
                self?.extensionContext?.cancelRequest(withError: NSError(domain: "XiaobuShare", code: 0))
            }
        )

        let host = UIHostingController(rootView: rootView)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        host.didMove(toParent: self)
    }
}

private struct ShareExtensionSheet: View {
    let extensionContext: NSExtensionContext?
    let onFinish: () -> Void
    let onCancel: () -> Void

    @State private var extractedText: String = ""
    @State private var extractedURL: String? = nil
    @State private var extractedImages: [Data] = []
    @State private var extractedMediaURL: URL? = nil
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var statusMessage: String? = nil
    @State private var selectedMode: AIEngineMode = AppGroupStore.shared.loadSettings().mode

    private var detectedPlatform: SupportedAppPlatform? {
        if extractedMediaURL != nil && extractedURL == nil && extractedText.isEmpty {
            return .localVideoRecording
        }
        return PlatformDetector.detect(url: extractedURL, text: extractedText)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                if isLoading {
                    Spacer()
                    HStack {
                        Spacer()
                        ProgressView("正在读取分享内容...")
                        Spacer()
                    }
                    Spacer()
                } else {
                    if let platform = detectedPlatform {
                        HStack(spacing: 8) {
                            Image(systemName: platform.systemImage)
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(Color(hex: platform.accentHex), in: RoundedRectangle(cornerRadius: 7))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("已识别来源：\(platform.displayName)")
                                    .font(.caption.weight(.bold))
                                Text(platform.isFullLinkFetchSupported ? "保存时将自动回源抓取全文、原图或视频字幕章节" : "将执行端侧 OCR 与结构化要点提炼")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }

                    // 三模式实时切换
                    HStack(spacing: 8) {
                        ForEach(AIEngineMode.allCases) { mode in
                            Button {
                                selectedMode = mode
                            } label: {
                                Label(mode.badgeTitle, systemImage: mode.systemImage)
                                    .font(.caption2.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .foregroundStyle(selectedMode == mode ? .white : mode.accentColor)
                                    .background(selectedMode == mode ? mode.accentColor : mode.accentColor.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !extractedImages.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(extractedImages.indices, id: \.self) { idx in
                                    if let uiImage = UIImage(data: extractedImages[idx]) {
                                        Image(uiImage: uiImage)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 72, height: 92)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                }
                            }
                        }
                    }

                    if let mediaURL = extractedMediaURL {
                        Label("已附带音视频：\(mediaURL.lastPathComponent)（将提取口播逐字稿与关键帧字幕）", systemImage: "film.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(hex: "#6366F1"))
                            .lineLimit(2)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(hex: "#6366F1").opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                    }

                    if let url = extractedURL {
                        Label(url, systemImage: "link")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    TextEditor(text: $extractedText)
                        .frame(minHeight: 100)
                        .padding(8)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundStyle(statusMessage.contains("成功") ? .green : .red)
                    }

                    Spacer()

                    Button {
                        Task { await performSave() }
                    } label: {
                        HStack {
                            if isSaving {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "sparkles")
                                Text("抓取全文并闪记")
                                    .fontWeight(.bold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.white)
                        .background(Color(hex: "#6366F1"), in: RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(isSaving)
                }
            }
            .padding(16)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("小布记忆闪记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { onCancel() }
                }
            }
            .task {
                await loadAttachments()
            }
        }
    }

    private func loadAttachments() async {
        defer { isLoading = false }
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else { return }

        var texts: [String] = []
        var images: [Data] = []
        var foundURL: String? = nil
        var foundMediaURL: URL? = nil

        for item in items {
            if let content = item.attributedContentText?.string, !content.isEmpty {
                texts.append(content)
            }
            for provider in item.attachments ?? [] {
                if foundMediaURL == nil && (
                    provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) ||
                    provider.hasItemConformingToTypeIdentifier(UTType.audiovisualContent.identifier) ||
                    provider.hasItemConformingToTypeIdentifier(UTType.audio.identifier)
                ) {
                    let targetType: UTType = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier)
                        ? .movie
                        : (provider.hasItemConformingToTypeIdentifier(UTType.audio.identifier) ? .audio : .audiovisualContent)
                    if let tempMedia = await loadMediaFileURL(from: provider, type: targetType) {
                        foundMediaURL = tempMedia
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                    if let loaded = await loadImageData(from: provider) {
                        images.append(loaded)
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    if let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
                        foundURL = url.absoluteString
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    if let str = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                        texts.append(str)
                    }
                }
            }
        }

        extractedText = texts.joined(separator: "\n")
        extractedURL = foundURL ?? ShareTextUnwrapper.extractURL(from: extractedText)
        extractedImages = Array(images.prefix(9))
        extractedMediaURL = foundMediaURL
    }

    private func loadMediaFileURL(from provider: NSItemProvider, type: UTType) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                guard let url else {
                    continuation.resume(returning: nil)
                    return
                }
                let ext = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
                let dest = FileManager.default.temporaryDirectory
                    .appendingPathComponent("share-media-\(UUID().uuidString).\(ext)")
                do {
                    try FileManager.default.copyItem(at: url, to: dest)
                    continuation.resume(returning: dest)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadImageData(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.image.identifier, options: nil) { item, _ in
                if let url = item as? URL, let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
                    continuation.resume(returning: img.jpegData(compressionQuality: 0.78))
                } else if let img = item as? UIImage {
                    continuation.resume(returning: img.jpegData(compressionQuality: 0.78))
                } else if let data = item as? Data, let img = UIImage(data: data) {
                    continuation.resume(returning: img.jpegData(compressionQuality: 0.78))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func performSave() async {
        isSaving = true
        statusMessage = nil
        defer {
            if let mediaURL = extractedMediaURL {
                try? FileManager.default.removeItem(at: mediaURL)
            }
            isSaving = false
        }

        let store = AppGroupStore.shared
        let collections = store.loadCollections()
        let sourceLabel = detectedPlatform?.displayName ?? "分享扩展"

        do {
            let input = MemoryCaptureInput(
                text: extractedText,
                primaryImageData: extractedImages.first,
                additionalImages: extractedImages.count > 1 ? Array(extractedImages.dropFirst()) : [],
                mediaFileURL: extractedMediaURL,
                sourceApp: sourceLabel,
                sourceURL: extractedURL
            )
            let output = try await AIEngineRouter.shared.analyzeCapture(
                input,
                collections: collections,
                overrideMode: selectedMode
            )

            var filenames: [String] = []
            for img in (extractedImages + output.downloadedImages).prefix(9) {
                if let saved = store.saveImageData(img, prefix: "share") {
                    filenames.append(saved)
                }
            }

            let newItem = MemoryItem(
                title: output.title,
                summary: output.summary,
                rawContent: output.rawContent,
                markdownPoints: output.markdownPoints,
                category: output.category,
                tags: output.tags,
                collectionID: output.suggestedCollectionID,
                sourceApp: sourceLabel,
                sourceURL: output.resolvedSourceURL ?? extractedURL,
                imageFilenames: filenames,
                engineUsed: output.engineUsed,
                wasPrivacyRedacted: output.wasPrivacyRedacted,
                processingPipelineNote: output.pipelineNote,
                pickup: output.pickup,
                bill: output.bill,
                schedule: output.schedule,
                video: output.video,
                contact: output.contact,
                place: output.place,
                product: output.product,
                sourceMeta: output.sourceMeta,
                todos: output.todos
            )
            store.appendMemory(newItem)
            statusMessage = "闪记成功：\(newItem.title)"
            try? await Task.sleep(for: .milliseconds(550))
            onFinish()
        } catch {
            statusMessage = "闪记失败：\(error.localizedDescription)"
        }
    }
}
