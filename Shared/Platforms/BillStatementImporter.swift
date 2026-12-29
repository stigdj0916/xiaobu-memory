import Foundation

/// 复刻 OPPO 小布记忆 ColorOS 2026「账单导入」与 11 类精细消费分类
/// 支持直接解析微信支付 / 支付宝导出的 CSV 账单表格并批量归入「专属账单合集」。
public enum BillStatementImporter {
    public struct ImportedResult: Sendable {
        public let items: [MemoryItem]
        public let totalAmount: Double
        public let detectedPlatform: String
    }

    /// 11 类精细消费分类（对齐 ColorOS 2026 更新：数码、美妆、美容、二手交易、红包转账等）
    public static func classifyFineCategory(in text: String) -> String {
        if text.contains("茶") || text.contains("咖啡") || text.contains("星巴克") || text.contains("瑞幸") || text.contains("奶茶") || text.contains("喜茶") {
            return "饮品咖啡"
        }
        if text.contains("数码") || text.contains("Apple") || text.contains("充电") || text.contains("耳机") || text.contains("键盘") || text.contains("电子") || text.contains("手机") {
            return "数码电器"
        }
        if text.contains("美妆") || text.contains("口红") || text.contains("护肤") || text.contains("香水") || text.contains("面膜") || text.contains("丝芙兰") {
            return "美妆护肤"
        }
        if text.contains("理发") || text.contains("美容") || text.contains("SPA") || text.contains("护理") || text.contains("美甲") {
            return "美容护理"
        }
        if text.contains("闲鱼") || text.contains("转转") || text.contains("二手") {
            return "二手交易"
        }
        if text.contains("红包") || text.contains("转账") || text.contains("群收款") {
            return "红包转账"
        }
        if text.contains("盒马") || text.contains("超市") || text.contains("生鲜") || text.contains("山姆") || text.contains("菜") {
            return "餐饮食材"
        }
        if text.contains("餐厅") || text.contains("外卖") || text.contains("美团") || text.contains("麦当劳") || text.contains("肯德基") || text.contains("新周记") || text.contains("饭") || text.contains("面") {
            return "餐饮美食"
        }
        if text.contains("滴滴") || text.contains("地铁") || text.contains("打车") || text.contains("高铁") || text.contains("12306") || text.contains("机票") || text.contains("携程") {
            return "交通出行"
        }
        if text.contains("淘宝") || text.contains("京东") || text.contains("拼多多") || text.contains("购物") || text.contains("百货") {
            return "日常购物"
        }
        return "其他支出"
    }

    public static func importCSV(
        _ csvText: String,
        billCollectionID: UUID?
    ) -> ImportedResult {
        let lines = csvText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let platform = csvText.contains("支付宝") ? "支付宝账单" : (csvText.contains("微信") ? "微信支付账单" : "CSV账单导入")
        guard let headerIdx = lines.firstIndex(where: { $0.contains("交易时间") && ($0.contains("金额") || $0.contains("交易对方")) }) else {
            return ImportedResult(items: [], totalAmount: 0, detectedPlatform: platform)
        }

        let headers = parseCSVRow(lines[headerIdx])
        let timeCol = headers.firstIndex { $0.contains("交易时间") } ?? 0
        let merchantCol = headers.firstIndex { $0.contains("交易对方") } ?? 1
        let itemCol = headers.firstIndex { $0.contains("商品") } ?? 2
        let dirCol = headers.firstIndex { $0.contains("收/支") }
        let amountCol = headers.firstIndex { $0.contains("金额") } ?? 4

        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"

        var created: [MemoryItem] = []
        var total = 0.0

        for line in lines.dropFirst(headerIdx + 1) {
            let cols = parseCSVRow(line)
            guard cols.count > max(merchantCol, amountCol) else { continue }

            // 仅导入支出记录
            if let dirCol, dirCol < cols.count {
                let dir = cols[dirCol]
                if dir.contains("收入") || dir.contains("不计收支") { continue }
            }

            let rawAmt = cols[amountCol]
                .replacingOccurrences(of: "¥", with: "")
                .replacingOccurrences(of: "￥", with: "")
                .replacingOccurrences(of: ",", with: "")
                .trimmingCharacters(in: .whitespaces)
            guard let amount = Double(rawAmt), amount > 0 else { continue }

            let merchant = cols[merchantCol].trimmingCharacters(in: .whitespaces)
            let goods = (itemCol < cols.count ? cols[itemCol] : "").trimmingCharacters(in: .whitespaces)
            let combined = "\(merchant) \(goods)"
            let fineCat = classifyFineCategory(in: combined)
            let date = (timeCol < cols.count ? df.date(from: cols[timeCol]) : nil) ?? .now

            total += amount
            let item = MemoryItem(
                title: "\(merchant) · ¥\(String(format: "%.2f", amount))",
                summary: "由「\(platform)」批量导入：\(goods.isEmpty ? merchant : goods)，归入「\(fineCat)」。",
                rawContent: "来源：\(platform)\n商户：\(merchant)\n说明：\(goods)\n金额：¥\(String(format: "%.2f", amount))",
                markdownPoints: [
                    "商户：\(merchant)",
                    "类目：\(fineCat)",
                    "金额：¥\(String(format: "%.2f", amount))"
                ],
                category: .bill,
                tags: ["账单导入", fineCat, merchant],
                collectionID: billCollectionID,
                sourceApp: platform,
                createdAt: date,
                engineUsed: .onDeviceOnly,
                wasPrivacyRedacted: false,
                processingPipelineNote: "本地 CSV 表格解析 · 11 类精细消费分类（0 网络请求）",
                bill: BillPayload(
                    amount: amount,
                    currency: "CNY",
                    merchant: merchant,
                    expenseCategory: fineCat,
                    transactionDate: date
                ),
                sourceMeta: SourceFetchMetadata(
                    platformRaw: platform.contains("支付宝") ? SupportedAppPlatform.alipay.rawValue : SupportedAppPlatform.wechatPay.rawValue,
                    isFullContentFetched: true,
                    fetchedImageCount: 0,
                    fetchMethodDescription: "本地账单 CSV 表格批量导入"
                )
            )
            created.append(item)
        }

        return ImportedResult(items: created, totalAmount: total, detectedPlatform: platform)
    }

    public static let sampleWeChatAlipayCSV = """
    微信支付账单明细列表
    交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式
    2026-12-27 14:20:00,商户消费,Apple Store,MagSafe 充电器,支出,¥329.00,零钱
    2026-12-26 19:05:00,商户消费,丝芙兰美妆,润唇膏礼盒,支出,¥185.00,信用卡
    2026-12-25 12:18:00,扫二维码付款,闲鱼二手数码,二手蓝牙键盘,支出,¥240.00,零钱
    2026-12-24 09:12:00,微信红包,微信好友,圣诞红包,支出,¥66.00,零钱
    """

    private static func parseCSVRow(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }
        result.append(current)
        return result
    }
}
