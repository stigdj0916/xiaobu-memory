import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(Speech)
import Speech
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Vision)
import Vision
#endif

// MARK: - 视频 / 播客音视频原生内容提取结果

public struct VideoMediaKnowledge: Sendable {
    public var durationSeconds: Int?
    public var durationText: String?
    public var fullTranscript: String?
    public var keyframeOCRText: String?
    public var keyframeImages: [Data]
    public var chapters: [VideoChapter]
    public var methodNote: String

    public init(
        durationSeconds: Int? = nil,
        durationText: String? = nil,
        fullTranscript: String? = nil,
        keyframeOCRText: String? = nil,
        keyframeImages: [Data] = [],
        chapters: [VideoChapter] = [],
        methodNote: String
    ) {
        self.durationSeconds = durationSeconds
        self.durationText = durationText
        self.fullTranscript = fullTranscript
        self.keyframeOCRText = keyframeOCRText
        self.keyframeImages = keyframeImages
        self.chapters = chapters
        self.methodNote = methodNote
    }
}

// MARK: - 线程安全的单次 Resume 容器

private final class OnceResumeBox<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var hasResumed = false
    private let continuation: CheckedContinuation<T, Never>

    init(_ continuation: CheckedContinuation<T, Never>) {
        self.continuation = continuation
    }

    func resume(returning value: T) {
        lock.lock()
        let shouldResume = !hasResumed
        if shouldResume { hasResumed = true }
        lock.unlock()
        if shouldResume {
            continuation.resume(returning: value)
        }
    }
}

// MARK: - 视频关键帧 OCR + 语音口播逐字稿原生提取器（100% Extension 安全）

public actor VideoAudioTranscriber {
    public static let shared = VideoAudioTranscriber()

    private let maxDownloadBytes = 25 * 1024 * 1024 // 25 MB 上限，避免分享扩展或蜂窝流量过载
    private let session: URLSession
    private let browserUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    public init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        cfg.timeoutIntervalForResource = 18
        self.session = URLSession(configuration: cfg)
    }

    public func extractKnowledge(
        localFileURL: URL?,
        remoteStreamURL: String?,
        referer: String? = nil,
        requireOnDevice: Bool = false
    ) async -> VideoMediaKnowledge? {
        #if canImport(AVFoundation)
        var targetURL: URL?
        var shouldDeleteTemp = false

        if let local = localFileURL, FileManager.default.fileExists(atPath: local.path) {
            targetURL = local
        } else if let remote = remoteStreamURL,
                  remote.hasPrefix("http://") || remote.hasPrefix("https://"),
                  let downloaded = await downloadLimitedMedia(from: remote, referer: referer) {
            targetURL = downloaded
            shouldDeleteTemp = true
        }

        guard let fileURL = targetURL else { return nil }
        defer {
            if shouldDeleteTemp {
                try? FileManager.default.removeItem(at: fileURL)
            }
        }

        let asset = AVURLAsset(url: fileURL)
        let durationTime = try? await asset.load(.duration)
        let rawSeconds = durationTime.map { CMTimeGetSeconds($0) } ?? 0
        let durationSec: Int? = (rawSeconds.isFinite && rawSeconds > 0) ? Int(rawSeconds.rounded()) : nil
        let durationText = durationSec.map { formatSeconds($0) }

        let videoTracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
        let audioTracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []

        // 1. 视频关键帧抽样 + 画面内烧录字幕 OCR（最多 4 帧）
        var keyframeImages: [Data] = []
        var frameEntries: [(seconds: Int, text: String)] = []

        if !videoTracks.isEmpty, let dur = durationSec, dur > 0 {
            let sampled = await sampleKeyframesAndOCR(asset: asset, durationSeconds: dur)
            keyframeImages = sampled.images
            frameEntries = sampled.entries
        }
        let ocrTexts = frameEntries.map(\.text).filter { !$0.isEmpty }
        let stitchedOCR = ocrTexts.isEmpty ? nil : VisionBarcodeAndStitchHelper.stitchOCRTexts(ocrTexts)

        // 2. 音轨口播语音转文字（iOS 原生 SFSpeechRecognizer）
        var transcript: String? = nil
        var speechChapters: [VideoChapter] = []

        if !audioTracks.isEmpty || videoTracks.isEmpty {
            if let speech = await transcribeAudioFile(url: fileURL, requireOnDevice: requireOnDevice) {
                transcript = speech.transcript
                speechChapters = speech.chapters
            }
        }

        // 3. 构建章节时间轴
        var chapters = speechChapters
        if chapters.isEmpty && !frameEntries.isEmpty {
            chapters = frameEntries.compactMap { entry in
                let trimmed = entry.text.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                return VideoChapter(
                    timestamp: formatSeconds(entry.seconds),
                    seconds: entry.seconds,
                    heading: String(trimmed.prefix(18)),
                    summary: String(trimmed.prefix(80))
                )
            }
        }

        guard transcript != nil || stitchedOCR != nil || !keyframeImages.isEmpty else {
            return nil
        }

        var parts: [String] = []
        if transcript != nil { parts.append("语音口播逐字稿") }
        if stitchedOCR != nil { parts.append("关键帧字幕 OCR") }
        if !keyframeImages.isEmpty { parts.append("抽样 \(keyframeImages.count) 帧") }
        let methodNote = parts.joined(separator: " + ")

        return VideoMediaKnowledge(
            durationSeconds: durationSec,
            durationText: durationText,
            fullTranscript: transcript,
            keyframeOCRText: stitchedOCR,
            keyframeImages: keyframeImages,
            chapters: chapters,
            methodNote: methodNote
        )
        #else
        return nil
        #endif
    }

    // MARK: - 下载受大小限制的公开直链媒体

    private func downloadLimitedMedia(from urlString: String, referer: String?) async -> URL? {
        guard let url = URL(string: urlString) else { return nil }
        var req = URLRequest(url: url)
        req.setValue(browserUA, forHTTPHeaderField: "User-Agent")
        req.setValue("bytes=0-\(maxDownloadBytes)", forHTTPHeaderField: "Range")
        if let referer { req.setValue(referer, forHTTPHeaderField: "Referer") }

        guard let (tempURL, resp) = try? await session.download(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode) || http.statusCode == 206 else {
            return nil
        }

        // 防止过大文件占用内存与磁盘
        if let attrs = try? FileManager.default.attributesOfItem(atPath: tempURL.path),
           let size = attrs[.size] as? Int64,
           size > Int64(maxDownloadBytes) + 1024 * 1024 {
            try? FileManager.default.removeItem(at: tempURL)
            return nil
        }

        let ext = inferFileExtension(urlString: urlString, mimeType: http.mimeType)
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("xiaobu-media-\(UUID().uuidString).\(ext)")
        do {
            try FileManager.default.moveItem(at: tempURL, to: dest)
            return dest
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            return nil
        }
    }

    private func inferFileExtension(urlString: String, mimeType: String?) -> String {
        let lowerURL = urlString.lowercased()
        if lowerURL.contains(".m4a") || (mimeType?.contains("mp4a") == true) || (mimeType?.contains("m4a") == true) {
            return "m4a"
        }
        if lowerURL.contains(".mp3") || (mimeType?.contains("mpeg") == true) || (mimeType?.contains("mp3") == true) {
            return "mp3"
        }
        if lowerURL.contains(".mov") || (mimeType?.contains("quicktime") == true) {
            return "mov"
        }
        return "mp4"
    }

    // MARK: - 关键帧抽样与画面文字 OCR

    #if canImport(AVFoundation)
    private func sampleKeyframesAndOCR(
        asset: AVURLAsset,
        durationSeconds: Int
    ) async -> (images: [Data], entries: [(seconds: Int, text: String)]) {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 960, height: 960)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 1.0, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 1.0, preferredTimescale: 600)

        let rawPoints: [Double]
        if durationSeconds <= 4 {
            rawPoints = [0.5, Double(durationSeconds) * 0.65]
        } else {
            rawPoints = [0.5, Double(durationSeconds) * 0.25, Double(durationSeconds) * 0.55, Double(durationSeconds) * 0.85]
        }
        let uniqueSeconds = Array(Set(rawPoints.map { max(0, min(durationSeconds - 1, Int($0))) })).sorted().prefix(4)

        var images: [Data] = []
        var entries: [(seconds: Int, text: String)] = []

        for sec in uniqueSeconds {
            let cmTime = CMTime(seconds: Double(sec), preferredTimescale: 600)
            guard let frameResult = try? await generator.image(at: cmTime) else { continue }
            let cgImage = frameResult.image
            #if canImport(UIKit)
            let uiImage = UIImage(cgImage: cgImage)
            if let jpeg = uiImage.jpegData(compressionQuality: 0.76) {
                images.append(jpeg)
            }
            #endif
            let text = await recognizeText(in: cgImage)
            if !text.isEmpty {
                entries.append((seconds: sec, text: text))
            }
        }
        return (images, entries)
    }
    #endif

    #if canImport(Vision)
    private func recognizeText(in cgImage: CGImage) async -> String {
        await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { req, _ in
                let obs = (req.results as? [VNRecognizedTextObservation]) ?? []
                let lines = obs.compactMap { $0.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                continuation.resume(returning: lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(returning: "")
            }
        }
    }
    #endif

    // MARK: - 原生语音转逐字稿（带单次 resume 与 16s 超时保护）

    private func transcribeAudioFile(
        url: URL,
        requireOnDevice: Bool
    ) async -> (transcript: String, chapters: [VideoChapter])? {
        #if canImport(Speech)
        let isAppExtension = Bundle.main.bundlePath.hasSuffix(".appex")
        var status = SFSpeechRecognizer.authorizationStatus()
        if status == .notDetermined && !isAppExtension {
            status = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { newStatus in
                    continuation.resume(returning: newStatus)
                }
            }
        }
        guard status == .authorized else { return nil }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
              recognizer.isAvailable else { return nil }

        let request = SFSpeechURLRecognitionRequest(url: url)
        request.shouldReportPartialResults = false
        if requireOnDevice && recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        let segmentsResult: (text: String, segments: [(timestamp: TimeInterval, text: String)])? = await withCheckedContinuation { continuation in
            let box = OnceResumeBox<(text: String, segments: [(timestamp: TimeInterval, text: String)])?>(continuation)
            let task = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    let segs = result.bestTranscription.segments.map { ($0.timestamp, $0.substring) }
                    box.resume(returning: (result.bestTranscription.formattedString, segs))
                } else if error != nil {
                    box.resume(returning: nil)
                }
            }

            Task {
                try? await Task.sleep(for: .seconds(16))
                task.cancel()
                box.resume(returning: nil)
            }
        }

        guard let segmentsResult else { return nil }
        let cleanFull = segmentsResult.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanFull.isEmpty else { return nil }

        // 每 ~15 秒聚合为一行逐字稿
        var transcriptLines: [String] = []
        var currentLineStart = 0
        var currentLineText = ""

        for seg in segmentsResult.segments {
            let sec = Int(seg.timestamp)
            if currentLineText.isEmpty {
                currentLineStart = sec
                currentLineText = seg.text
            } else if sec - currentLineStart >= 15 {
                transcriptLines.append("[\(formatSeconds(currentLineStart))] \(currentLineText)")
                currentLineStart = sec
                currentLineText = seg.text
            } else {
                currentLineText += seg.text
            }
        }
        if !currentLineText.isEmpty {
            transcriptLines.append("[\(formatSeconds(currentLineStart))] \(currentLineText)")
        }

        let finalTranscript = transcriptLines.isEmpty ? cleanFull : transcriptLines.joined(separator: "\n")

        // 每 ~45 秒聚合为一个章节要点
        var chapters: [VideoChapter] = []
        var chStart = 0
        var chText = ""
        for seg in segmentsResult.segments {
            let sec = Int(seg.timestamp)
            if chText.isEmpty {
                chStart = sec
                chText = seg.text
            } else if sec - chStart >= 45 {
                chapters.append(
                    VideoChapter(
                        timestamp: formatSeconds(chStart),
                        seconds: chStart,
                        heading: String(chText.prefix(18)),
                        summary: String(chText.prefix(80))
                    )
                )
                chStart = sec
                chText = seg.text
            } else {
                chText += seg.text
            }
        }
        if !chText.isEmpty {
            chapters.append(
                VideoChapter(
                    timestamp: formatSeconds(chStart),
                    seconds: chStart,
                    heading: String(chText.prefix(18)),
                    summary: String(chText.prefix(80))
                )
            )
        }

        return (finalTranscript, chapters)
        #else
        return nil
        #endif
    }

    private func formatSeconds(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}
