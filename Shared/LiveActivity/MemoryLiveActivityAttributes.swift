import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// 灵动岛与锁屏实时活动（对应 ColorOS 流体云取餐码/取件码胶囊）
public struct MemoryLiveActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var code: String
        public var statusText: String
        public var locationHint: String
        public var updatedAt: Date

        public init(
            code: String,
            statusText: String,
            locationHint: String,
            updatedAt: Date = .now
        ) {
            self.code = code
            self.statusText = statusText
            self.locationHint = locationHint
            self.updatedAt = updatedAt
        }
    }

    public var memoryID: String
    public var kindRaw: String
    public var merchantOrStation: String

    public init(memoryID: String, kindRaw: String, merchantOrStation: String) {
        self.memoryID = memoryID
        self.kindRaw = kindRaw
        self.merchantOrStation = merchantOrStation
    }

    public var isMealPickup: Bool {
        kindRaw == PickupKind.meal.rawValue
    }
}
#endif
