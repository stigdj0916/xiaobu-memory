import WidgetKit
import SwiftUI

struct XiaobuWidgetEntry: TimelineEntry {
    let date: Date
    let activePickup: MemoryItem?
    let latestMemory: MemoryItem?
    let totalCount: Int
    let engineMode: AIEngineMode
}

struct XiaobuWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> XiaobuWidgetEntry {
        XiaobuWidgetEntry(
            date: .now,
            activePickup: SampleDataSeeder.defaultMemories(collections: SampleDataSeeder.defaultCollections()).first,
            latestMemory: nil,
            totalCount: 9,
            engineMode: .hybrid
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (XiaobuWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<XiaobuWidgetEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: .now) ?? .now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> XiaobuWidgetEntry {
        let store = AppGroupStore.shared
        let items = store.loadMemories()
        let activePickup = items.first { $0.pickup?.isCompleted == false }
        let mode = store.loadSettings().mode
        return XiaobuWidgetEntry(
            date: .now,
            activePickup: activePickup,
            latestMemory: items.first,
            totalCount: items.count,
            engineMode: mode
        )
    }
}

struct XiaobuSuggestionWidgetView: View {
    var entry: XiaobuWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("小布建议", systemImage: "sparkles")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(hex: "#6366F1"))
                Spacer()
                Text(entry.engineMode.badgeTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(entry.engineMode.accentColor)
            }

            if let pickupItem = entry.activePickup, let pickup = pickupItem.pickup {
                VStack(alignment: .leading, spacing: 2) {
                    Text(pickup.merchantOrStation)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(pickup.code)
                        .font(.title2.weight(.black).monospacedDigit())
                        .foregroundStyle(Color(hex: "#F59E0B"))
                    if family != .systemSmall, let hint = pickup.addressOrLocker {
                        Text(hint)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } else if let latest = entry.latestMemory {
                VStack(alignment: .leading, spacing: 3) {
                    Text(latest.title)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(2)
                    Text(latest.summary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            } else {
                Text("暂无待办记忆，点击快速闪记")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            HStack {
                Text("\(entry.totalCount) 条记忆")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Link(destination: URL(string: "xiaobumemory://capture")!) {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(Color(hex: "#6366F1"))
                }
            }
        }
        .padding(14)
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
}

struct XiaobuSuggestionWidget: Widget {
    let kind: String = "XiaobuSuggestionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: XiaobuWidgetProvider()) { entry in
            XiaobuSuggestionWidgetView(entry: entry)
        }
        .configurationDisplayName("小布建议卡片")
        .description("在桌面随时查看待取餐码/取件码、最新记忆摘要与快速闪记入口。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
