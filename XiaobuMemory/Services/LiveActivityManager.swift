import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// 管理取餐码 / 取件码在 iPhone 灵动岛与锁屏的实时活动（复刻 ColorOS 流体云体验）
@MainActor
final class LiveActivityManager: ObservableObject {
    static let shared = LiveActivityManager()

    @Published private(set) var activeMemoryIDs: Set<String> = []
    @Published private(set) var lastStatusMessage: String?

    private init() {
        syncActiveActivities()
    }

    func syncActiveActivities() {
        #if canImport(ActivityKit)
        var ids = Set<String>()
        for activity in Activity<MemoryLiveActivityAttributes>.activities {
            ids.insert(activity.attributes.memoryID)
        }
        activeMemoryIDs = ids
        #endif
    }

    func isOnIsland(memoryID: UUID) -> Bool {
        activeMemoryIDs.contains(memoryID.uuidString)
    }

    func startOrUpdate(for item: MemoryItem) {
        #if canImport(ActivityKit)
        guard let pickup = item.pickup else { return }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            lastStatusMessage = "系统设置中未开启「实时活动」权限，请前往设置开启后重试。"
            return
        }

        let state = MemoryLiveActivityAttributes.ContentState(
            code: pickup.code,
            statusText: pickup.isCompleted ? "已领取" : (pickup.kind == .meal ? "待取餐" : "待取件"),
            locationHint: pickup.addressOrLocker ?? (pickup.kind == .meal ? "点击查看取餐详情" : "点击查看驿站信息"),
            updatedAt: .now
        )

        if let existing = Activity<MemoryLiveActivityAttributes>.activities.first(
            where: { $0.attributes.memoryID == item.id.uuidString }
        ) {
            Task {
                await existing.update(ActivityContent(state: state, staleDate: nil))
                syncActiveActivities()
            }
            lastStatusMessage = "已更新灵动岛流体云：\(pickup.code)"
            return
        }

        let attributes = MemoryLiveActivityAttributes(
            memoryID: item.id.uuidString,
            kindRaw: pickup.kind.rawValue,
            merchantOrStation: pickup.merchantOrStation
        )

        do {
            _ = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: .now.addingTimeInterval(3600 * 6)),
                pushType: nil
            )
            activeMemoryIDs.insert(item.id.uuidString)
            lastStatusMessage = "已登上灵动岛：\(pickup.merchantOrStation) \(pickup.code)"
        } catch {
            lastStatusMessage = "灵动岛启动失败：\(error.localizedDescription)"
        }
        #else
        lastStatusMessage = "当前环境不支持 ActivityKit 实时活动。"
        #endif
    }

    func end(memoryID: UUID) {
        #if canImport(ActivityKit)
        Task {
            for activity in Activity<MemoryLiveActivityAttributes>.activities
            where activity.attributes.memoryID == memoryID.uuidString {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            syncActiveActivities()
        }
        activeMemoryIDs.remove(memoryID.uuidString)
        lastStatusMessage = "已从灵动岛收起。"
        #endif
    }
}
