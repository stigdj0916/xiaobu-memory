import Foundation

/// 三模式 AI 引擎统一路由器：根据用户在应用内实时选择的模式动态分发
public final class AIEngineRouter: @unchecked Sendable {
    public static let shared = AIEngineRouter()

    public let onDeviceEngine = OnDeviceAIEngine()
    public let cloudEngine = CloudMultimodalAIEngine()
    public lazy var hybridEngine = HybridAIEngine(
        onDevice: onDeviceEngine,
        cloud: cloudEngine
    )

    private init() {}

    public func engine(for mode: AIEngineMode) -> MemoryAIEngine {
        switch mode {
        case .hybrid:
            return hybridEngine
        case .cloudMultimodal:
            return cloudEngine
        case .onDeviceOnly:
            return onDeviceEngine
        }
    }

    public func currentEngine() -> MemoryAIEngine {
        engine(for: AppGroupStore.shared.loadSettings().mode)
    }

    public func analyzeCapture(
        _ input: MemoryCaptureInput,
        collections: [MemoryCollection],
        overrideMode: AIEngineMode? = nil
    ) async throws -> MemoryAnalysisOutput {
        let targetMode = overrideMode ?? AppGroupStore.shared.loadSettings().mode
        return try await engine(for: targetMode).analyzeCapture(input, collections: collections)
    }

    public func answerQuestion(
        _ question: String,
        scopeMemories: [MemoryItem],
        persona: PersonaProfile,
        history: [ChatMessage],
        overrideMode: AIEngineMode? = nil
    ) async throws -> (answer: String, citations: [MemoryCitation], engineUsed: AIEngineMode) {
        let targetMode = overrideMode ?? AppGroupStore.shared.loadSettings().mode
        return try await engine(for: targetMode).answerQuestion(
            question,
            scopeMemories: scopeMemories,
            persona: persona,
            history: history
        )
    }

    public func generateCollectionDigest(
        for collection: MemoryCollection,
        memories: [MemoryItem],
        overrideMode: AIEngineMode? = nil
    ) async throws -> String {
        let targetMode = overrideMode ?? AppGroupStore.shared.loadSettings().mode
        return try await engine(for: targetMode).generateCollectionDigest(for: collection, memories: memories)
    }
}
