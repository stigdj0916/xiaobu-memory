import Foundation

/// 复刻 OPPO Persona X 记忆共生引擎：
/// 从用户的碎片记忆、账单与合集中动态提炼画像，并生成首页「小布建议」主动服务卡片。
enum PersonaEngine {
    static func rebuildPersona(from memories: [MemoryItem], current: PersonaProfile) -> PersonaProfile {
        var tagFreq: [String: Int] = [:]
        var categoryFreq: [MemoryCategory: Int] = [:]
        for item in memories {
            categoryFreq[item.category, default: 0] += 1
            for tag in item.tags {
                tagFreq[tag, default: 0] += 1
            }
        }

        let topTopics = tagFreq.sorted { $0.value > $1.value }.prefix(6).map(\.key)
        var traits: [String] = []
        if (categoryFreq[.pickup] ?? 0) >= 1 { traits.append("高频使用取餐码/取件码流体云") }
        if (categoryFreq[.article] ?? 0) >= 1 { traits.append("习惯收藏攻略做出行规划") }
        if (categoryFreq[.bill] ?? 0) >= 1 { traits.append("关注日常消费与小票记账") }
        if (categoryFreq[.video] ?? 0) >= 1 { traits.append("偏爱长视频分段摘要高效学习") }
        if (categoryFreq[.voice] ?? 0) >= 1 { traits.append("习惯用随口记捕捉灵感与待办") }
        if traits.isEmpty { traits = current.traits }

        return PersonaProfile(
            traits: traits,
            favoriteTopics: topTopics.isEmpty ? current.favoriteTopics : topTopics,
            spendingMonthlyBudget: current.spendingMonthlyBudget,
            lastUpdated: .now
        )
    }

    static func buildSuggestions(
        memories: [MemoryItem],
        collections: [MemoryCollection],
        persona: PersonaProfile
    ) -> [SuggestionCard] {
        var cards: [SuggestionCard] = []

        // 1. 待取餐 / 待取件（流体云灵动岛优先卡片）
        let pendingPickups = memories.filter { $0.pickup?.isCompleted == false }
        for item in pendingPickups.prefix(2) {
            guard let pickup = item.pickup else { continue }
            cards.append(
                SuggestionCard(
                    kind: .pickupActive,
                    title: "\(pickup.merchantOrStation) · \(pickup.code)",
                    subtitle: pickup.addressOrLocker ?? "点击登上灵动岛实时提醒",
                    badge: pickup.kind.title,
                    icon: pickup.kind.systemImage,
                    accentHex: "#F59E0B",
                    targetMemoryID: item.id
                )
            )
        }

        // 2. 近期日程建议卡
        if let upcoming = memories
            .filter({ ($0.schedule?.startDate ?? .distantPast) > .now.addingTimeInterval(-3600 * 2) })
            .sorted(by: { ($0.schedule?.startDate ?? .distantFuture) < ($1.schedule?.startDate ?? .distantFuture) })
            .first,
           let schedule = upcoming.schedule {
            let df = DateFormatter()
            df.locale = Locale(identifier: "zh_CN")
            df.dateFormat = "MM/dd HH:mm"
            cards.append(
                SuggestionCard(
                    kind: .upcomingSchedule,
                    title: schedule.eventTitle,
                    subtitle: "\(df.string(from: schedule.startDate)) · \(schedule.location ?? "待定地点")",
                    badge: "日程提醒",
                    icon: "calendar.badge.clock",
                    accentHex: "#8B5CF6",
                    targetMemoryID: upcoming.id
                )
            )
        }

        // 3. 本月账单支出洞察卡
        let calendar = Calendar.current
        let monthBills = memories.compactMap(\.bill).filter {
            calendar.isDate($0.transactionDate, equalTo: .now, toGranularity: .month)
        }
        if !monthBills.isEmpty {
            let total = monthBills.reduce(0.0) { $0 + $1.amount }
            let ratio = persona.spendingMonthlyBudget > 0 ? Int(min(100, (total / persona.spendingMonthlyBudget) * 100)) : 0
            let billCol = collections.first { $0.linkedCategories.contains(.bill) }
            cards.append(
                SuggestionCard(
                    kind: .spendingInsight,
                    title: String(format: "本月已记账 ¥%.2f", total),
                    subtitle: "共 \(monthBills.count) 笔支出 · 占预算 \(ratio)%",
                    badge: "账单洞察",
                    icon: "chart.pie.fill",
                    accentHex: "#10B981",
                    targetCollectionID: billCol?.id
                )
            )
        }

        return cards
    }
}
