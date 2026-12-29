import ActivityKit
import WidgetKit
import SwiftUI

/// iPhone 灵动岛与锁屏实时活动（复刻 ColorOS 流体云取餐码/取件码胶囊）
struct PickupCodeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MemoryLiveActivityAttributes.self) { context in
            // 锁屏与通知横幅视图
            HStack(spacing: 14) {
                Image(systemName: context.attributes.isMealPickup ? "cup.and.saucer.fill" : "shippingbox.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Color(hex: "#F59E0B"), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text(context.attributes.merchantOrStation)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(context.state.statusText) · \(context.state.locationHint)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
                Text(context.state.code)
                    .font(.system(size: 26, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(Color(hex: "#FBBF24"))
            }
            .padding(16)
            .activityBackgroundTint(Color(hex: "#111827"))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "xiaobumemory://memory/\(context.attributes.memoryID)"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.attributes.merchantOrStation)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                    } icon: {
                        Image(systemName: context.attributes.isMealPickup ? "cup.and.saucer.fill" : "shippingbox.fill")
                            .foregroundStyle(Color(hex: "#FBBF24"))
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.code)
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(Color(hex: "#FBBF24"))
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("\(context.state.statusText) · \(context.state.locationHint)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("小布流体云")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color(hex: "#6366F1"))
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Image(systemName: context.attributes.isMealPickup ? "cup.and.saucer.fill" : "shippingbox.fill")
                    .foregroundStyle(Color(hex: "#FBBF24"))
            } compactTrailing: {
                Text(context.state.code)
                    .font(.caption.weight(.heavy).monospacedDigit())
                    .foregroundStyle(Color(hex: "#FBBF24"))
            } minimal: {
                Image(systemName: context.attributes.isMealPickup ? "cup.and.saucer.fill" : "shippingbox.fill")
                    .foregroundStyle(Color(hex: "#FBBF24"))
            }
            .widgetURL(URL(string: "xiaobumemory://memory/\(context.attributes.memoryID)"))
        }
    }
}
