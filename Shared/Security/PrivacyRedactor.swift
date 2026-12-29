import Foundation

/// 端侧隐私脱敏引擎：在端云协同模式下将身份证、银行卡、手机号、验证码掩码后再发往云端
public struct PrivacyRedactor: Sendable {
    public struct RedactionResult: Sendable {
        public let sanitizedText: String
        public let wasRedacted: Bool
        public let redactedCount: Int
        public let redactedTypes: [String]
    }

    private struct Rule {
        let label: String
        let pattern: String
        let transform: (String) -> String
    }

    private static let rules: [Rule] = [
        // 18位中国大陆身份证号
        Rule(
            label: "身份证号",
            pattern: "(?<!\\d)[1-9]\\d{5}(19|20)\\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\\d|3[01])\\d{3}[0-9Xx](?!\\d)",
            transform: { value in
                guard value.count == 18 else { return value }
                return "\(value.prefix(4))**********\(value.suffix(4))"
            }
        ),
        // 16-19位银行卡号
        Rule(
            label: "银行卡号",
            pattern: "(?<!\\d)\\d{4}[- ]?\\d{4}[- ]?\\d{4}[- ]?\\d{4,7}(?!\\d)",
            transform: { value in
                let digits = value.filter(\.isNumber)
                guard digits.count >= 16 else { return value }
                return "\(digits.prefix(4)) **** **** \(digits.suffix(4))"
            }
        ),
        // 11位中国大陆手机号
        Rule(
            label: "手机号",
            pattern: "(?<!\\d)1[3-9]\\d{9}(?!\\d)",
            transform: { value in
                guard value.count == 11 else { return value }
                return "\(value.prefix(3))****\(value.suffix(4))"
            }
        ),
        // 4-6位短信验证码
        Rule(
            label: "验证码",
            pattern: "(?:验证码|动态码|校验码)[：:\\s是为]*([0-9]{4,6})",
            transform: { value in
                let digits = value.filter(\.isNumber)
                if digits.isEmpty { return value }
                return value.replacingOccurrences(of: digits, with: String(repeating: "*", count: digits.count))
            }
        )
    ]

    public static func redact(_ input: String) -> RedactionResult {
        var text = input
        var totalCount = 0
        var hitLabels: [String] = []

        for rule in rules {
            guard let regex = try? NSRegularExpression(pattern: rule.pattern, options: []) else {
                continue
            }
            let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
            let matches = regex.matches(in: text, options: [], range: fullRange)
            if matches.isEmpty { continue }

            var ruleHit = false
            for match in matches.reversed() {
                guard let range = Range(match.range, in: text) else { continue }
                let original = String(text[range])
                let replaced = rule.transform(original)
                if replaced != original {
                    text.replaceSubrange(range, with: replaced)
                    totalCount += 1
                    ruleHit = true
                }
            }
            if ruleHit && !hitLabels.contains(rule.label) {
                hitLabels.append(rule.label)
            }
        }

        return RedactionResult(
            sanitizedText: text,
            wasRedacted: totalCount > 0,
            redactedCount: totalCount,
            redactedTypes: hitLabels
        )
    }
}
