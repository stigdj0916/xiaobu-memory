import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

private struct PickedVideoFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent("xiaobu-picked-\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

struct CaptureSheetView: View {
    @EnvironmentObject private var viewModel: MemoryStoreViewModel
    @StateObject private var voiceRecorder = VoiceRecorderService()
    @Environment(\.dismiss) private var dismiss

    let initialMode: CaptureInputTab

    @State private var selectedTab: CaptureInputTab
    @State private var selectedEngineMode: AIEngineMode = .hybrid
    @State private var inputText: String = ""
    @State private var videoURL: String = ""
    @State private var videoNotes: String = ""
    @State private var videoPickerItem: PhotosPickerItem? = nil
    @State private var pickedVideoURL: URL? = nil
    @State private var isLoadingVideo = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var pickedImagesData: [Data] = []
    @State private var isLoadingPhotos = false

    init(initialMode: CaptureInputTab = .quick) {
        self.initialMode = initialMode
        _selectedTab = State(initialValue: initialMode)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 1. 本次闪记使用的 AI 引擎三选一
                    engineModePicker

                    // 2. 输入模式切换
                    Picker("输入方式", selection: $selectedTab) {
                        ForEach(CaptureInputTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)

                    switch selectedTab {
                    case .quick:
                        quickTextAndDemoSection
                    case .screenshot:
                        screenshotPickerSection
                    case .voice:
                        voiceCaptureSection
                    case .video:
                        videoSummarySection
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AI 一键闪记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        voiceRecorder.stopRecording()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if viewModel.isProcessingCapture {
                        ProgressView()
                    } else {
                        Button("立即解析") {
                            Task { await submitCurrentInput() }
                        }
                        .bold()
                        .disabled(!canSubmit)
                    }
                }
            }
            .onAppear {
                selectedEngineMode = viewModel.settings.mode
            }
            .onDisappear {
                voiceRecorder.stopRecording()
            }
        }
    }

    private var engineModePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选择本次解析引擎")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(AIEngineMode.allCases) { mode in
                    Button {
                        selectedEngineMode = mode
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: mode.systemImage)
                                .font(.subheadline.weight(.semibold))
                            Text(mode.badgeTitle)
                                .font(.caption2.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundStyle(selectedEngineMode == mode ? .white : mode.accentColor)
                        .background(
                            selectedEngineMode == mode ? mode.accentColor : mode.accentColor.opacity(0.1),
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var quickTextAndDemoSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("粘贴文本 / 短信 / 小红书笔记 / 日程")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button("读取剪贴板") {
                        if let text = UIPasteboard.general.string {
                            inputText = text
                        }
                    }
                    .font(.caption.weight(.semibold))
                }
                TextEditor(text: $inputText)
                    .frame(minHeight: 110)
                    .padding(8)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("一键体验 6 大真实闪记场景")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(FlashDemoScenario.presets) { demo in
                        Button {
                            Task {
                                if let item = await viewModel.captureMemory(
                                    text: demo.content,
                                    sourceApp: demo.sourceApp,
                                    sourceURL: demo.sourceURL,
                                    hintCategory: demo.hintCategory,
                                    overrideMode: selectedEngineMode
                                ) {
                                    dismiss()
                                    viewModel.activeMemoryDetail = item
                                }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: demo.icon)
                                    .font(.headline)
                                    .foregroundStyle(Color(hex: demo.accentHex))
                                Text(demo.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text(demo.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .fluidCard(cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.isProcessingCapture)
                    }
                }

                NavigationLink {
                    SupportedAppsMatrixView()
                } label: {
                    HStack {
                        Image(systemName: "square.grid.3x3.fill")
                            .foregroundStyle(Color(hex: "#6366F1"))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("查看 \(SupportedAppPlatform.allCases.count) 款支持应用与原帖全文抓取演示")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("小红书 · 抖音 · B站 · 公众号 · 小宇宙 · 美团 · 大众点评 · 淘宝 · 错题本")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .fluidCard(cornerRadius: 14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var screenshotPickerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: 9,
                matching: .images
            ) {
                VStack(spacing: 8) {
                    Image(systemName: "photo.badge.plus.fill")
                        .font(.largeTitle)
                        .foregroundStyle(Color(hex: "#6366F1"))
                    Text(pickedImagesData.isEmpty ? "选择屏幕截图或多图帖子（最多 9 张）" : "已选择 \(pickedImagesData.count) 张图片，点击更换")
                        .font(.subheadline.weight(.semibold))
                    Text("多张连续滚动截图自动重叠去重拼接 · 自动识别截屏内二维码链接回源")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .fluidCard(cornerRadius: 16)
            }
            .onChange(of: pickerItems) { _, newItems in
                Task {
                    isLoadingPhotos = true
                    var loaded: [Data] = []
                    for item in newItems {
                        if let raw = try? await item.loadTransferable(type: Data.self),
                           let uiImg = UIImage(data: raw),
                           let compressed = uiImg.jpegData(compressionQuality: 0.78) {
                            loaded.append(compressed)
                        }
                    }
                    pickedImagesData = loaded
                    isLoadingPhotos = false
                }
            }

            if isLoadingPhotos {
                HStack {
                    ProgressView()
                    Text("正在加载图片...").font(.caption).foregroundStyle(.secondary)
                }
            }

            if !pickedImagesData.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(pickedImagesData.indices, id: \.self) { idx in
                            if let img = UIImage(data: pickedImagesData[idx]) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 90, height: 120)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                }
            }

            TextField("可选补充说明（如：这是杭州攻略 / 报销小票）", text: $inputText)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var voiceCaptureSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#06B6D4").opacity(voiceRecorder.isRecording ? 0.18 : 0.08))
                    .frame(width: voiceRecorder.isRecording ? 150 + CGFloat(voiceRecorder.audioLevel * 40) : 130)
                    .animation(.easeInOut(duration: 0.12), value: voiceRecorder.audioLevel)

                Button {
                    if voiceRecorder.isRecording {
                        voiceRecorder.stopRecording()
                    } else {
                        Task {
                            await voiceRecorder.startRecording(requireOnDevice: selectedEngineMode == .onDeviceOnly)
                        }
                    }
                } label: {
                    Image(systemName: voiceRecorder.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 92, height: 92)
                        .background(
                            LinearGradient(
                                colors: voiceRecorder.isRecording
                                    ? [Color.red, Color.orange]
                                    : [Color(hex: "#06B6D4"), Color(hex: "#6366F1")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                }
            }
            .frame(height: 180)

            Text(voiceRecorder.isRecording ? "正在聆听... 再次点击停止转写" : "点击麦克风开始「随口记」")
                .font(.subheadline.weight(.semibold))
            Text(selectedEngineMode == .onDeviceOnly ? "当前为纯端侧模式：将优先启用 iOS 离线中文语音识别" : "自动将语音灵感转为结构化笔记与待办清单")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let err = voiceRecorder.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            if !voiceRecorder.transcript.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("实时转写结果")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(voiceRecorder.transcript)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(12)
                .fluidCard(cornerRadius: 14)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var videoSummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("视频 / 播客链接（B站 / 抖音 / 小红书 / 小宇宙 / YouTube）")
                .font(.subheadline.weight(.semibold))
            TextField("https://www.bilibili.com/video/... 或 b23.tv/...", text: $videoURL)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)

            PhotosPicker(selection: $videoPickerItem, matching: .videos) {
                HStack(spacing: 10) {
                    Image(systemName: pickedVideoURL == nil ? "film.stack.fill" : "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(pickedVideoURL == nil ? Color(hex: "#6366F1") : .green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pickedVideoURL == nil ? "或从相册选择视频 / 屏幕录制" : "已选择视频：\(pickedVideoURL?.lastPathComponent ?? "")")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("自动提取原声语音口播逐字稿 + 画面关键帧字幕 OCR")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isLoadingVideo {
                        ProgressView()
                    }
                }
                .padding(12)
                .fluidCard(cornerRadius: 14)
            }
            .buttonStyle(.plain)
            .onChange(of: videoPickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    isLoadingVideo = true
                    if let old = pickedVideoURL { try? FileManager.default.removeItem(at: old) }
                    pickedVideoURL = (try? await newItem.loadTransferable(type: PickedVideoFile.self))?.url
                    isLoadingVideo = false
                }
            }

            Text("粘贴字幕 / 简介 / 时间戳要点（可选）")
                .font(.subheadline.weight(.semibold))
            TextEditor(text: $videoNotes)
                .frame(minHeight: 110)
                .padding(8)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var canSubmit: Bool {
        switch selectedTab {
        case .quick:
            return !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .screenshot:
            return !pickedImagesData.isEmpty || !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .voice:
            return !voiceRecorder.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .video:
            return pickedVideoURL != nil
                || !videoURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !videoNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private func submitCurrentInput() async {
        voiceRecorder.stopRecording()
        let result: MemoryItem?
        switch selectedTab {
        case .quick:
            result = await viewModel.captureMemory(
                text: inputText,
                sourceApp: "手动闪记",
                overrideMode: selectedEngineMode
            )
        case .screenshot:
            result = await viewModel.captureMemory(
                text: inputText,
                images: pickedImagesData,
                sourceApp: "截图识屏",
                overrideMode: selectedEngineMode
            )
        case .voice:
            result = await viewModel.captureMemory(
                text: voiceRecorder.transcript,
                sourceApp: "随口记语音",
                hintCategory: .voice,
                overrideMode: selectedEngineMode
            )
        case .video:
            let tempVideo = pickedVideoURL
            result = await viewModel.captureMemory(
                text: videoNotes,
                mediaFileURL: tempVideo,
                sourceApp: tempVideo != nil ? "相册视频 / 录屏" : "视频分享",
                sourceURL: videoURL.isEmpty ? nil : videoURL,
                hintCategory: .video,
                overrideMode: selectedEngineMode
            )
            if let tempVideo {
                try? FileManager.default.removeItem(at: tempVideo)
                pickedVideoURL = nil
            }
        }
        if let result {
            dismiss()
            viewModel.activeMemoryDetail = result
        }
    }
}
