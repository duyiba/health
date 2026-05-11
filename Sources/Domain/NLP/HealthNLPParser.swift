import Foundation

/// 自然语言健康事件解析器
/// 将用户输入的"像记笔记一样的话"解析为结构化 HealthEvent
struct HealthNLPParser {

    // MARK: - 解析结果

    struct ParsedEvent: Equatable {
        var type: HealthEventType = .unknown
        var title: String = ""
        var summary: String = ""
        var tags: [String] = []
        var keywords: [String] = []
        var possibleHospital: String?
        var possibleSymptom: String?
        var possibleMedication: String?
        var possibleCheckup: String?
        var possibleDate: Date?
        var possibleBodyPart: String?
    }

    // MARK: - 主解析入口

    static func parse(_ input: String) -> ParsedEvent {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ParsedEvent(summary: trimmed)
        }

        var result = ParsedEvent(summary: trimmed)
        result.type = classifyEventType(trimmed)
        result.possibleDate = extractDate(from: trimmed)
        result.possibleSymptom = extractSymptom(from: trimmed)
        result.possibleBodyPart = extractBodyPart(from: trimmed)
        result.possibleHospital = extractHospital(from: trimmed)
        result.possibleCheckup = extractCheckupType(from: trimmed)
        result.possibleMedication = extractMedication(from: trimmed)
        result.keywords = extractKeywords(from: trimmed)
        result.tags = generateTags(from: result)
        result.title = generateTitle(from: result)

        return result
    }

    // MARK: - 事件分类

    private static func classifyEventType(_ text: String) -> HealthEventType {
        let symptomPatterns = [
            "痛", "疼", "酸", "麻", "胀", "晕", "吐", "咳", "烧",
            "不舒服", "难受", "失眠", "胸闷", "心悸", "乏力", "疲劳",
            "发烧", "发热", "头痛", "胃痛", "腹泻", "便秘", "恶心",
            "呕吐", "喘", "肿", "痒", "出血"
        ]
        let checkupPatterns = [
            "体检", "CT", "MRI", "X光", "B超", "超声", "胃镜", "肠镜",
            "化验", "血常规", "检查", "彩超", "心电图", "核磁", "拍片", "抽血"
        ]
        let medicationPatterns = [
            "吃药", "用药", "服用", "打针", "输液", "疫苗", "接种", "药"
        ]
        let visitPatterns = [
            "去医院", "看病", "就诊", "挂号", "急诊", "门诊", "复诊", "住院", "出院", "手术"
        ]
        let mentalPatterns = [
            "焦虑", "抑郁", "紧张", "压力", "烦躁", "心情", "情绪", "不安"
        ]

        var scores: [HealthEventType: Int] = [:]
        for p in symptomPatterns where text.contains(p) { scores[.symptom, default: 0] += 1 }
        for p in checkupPatterns where text.contains(p) { scores[.checkup, default: 0] += 2 }
        for p in medicationPatterns where text.contains(p) { scores[.medication, default: 0] += 2 }
        for p in visitPatterns where text.contains(p) { scores[.visit, default: 0] += 2 }
        for p in mentalPatterns where text.contains(p) { scores[.mental, default: 0] += 2 }

        if (scores[.symptom] ?? 0) >= 1 && (scores[.checkup] ?? 0) >= 1 {
            scores[.checkup]? += 1
        }
        return scores.max(by: { $0.value < $1.value })?.key ?? .unknown
    }

    // MARK: - 症状提取

    private static let symptomDict: [String: String] = [
        "头痛": "头痛", "头晕": "头晕", "发热": "发热", "咳嗽": "咳嗽",
        "胸闷": "胸闷", "心悸": "心悸", "乏力": "乏力", "失眠": "失眠",
        "胃痛": "胃痛", "腹泻": "腹泻", "便秘": "便秘", "恶心": "恶心",
        "呕吐": "呕吐", "皮疹": "皮疹", "疼痛": "疼痛"
    ]

    private static func extractSymptom(from text: String) -> String? {
        for (key, _) in symptomDict where text.contains(key) { return key }
        return nil
    }

    // MARK: - 身体部位提取

    private static let bodyParts = [
        "头", "脑", "眼", "耳", "鼻", "喉", "颈", "肩",
        "背", "腰", "胸", "腹", "胃", "肠", "肝", "肾",
        "心", "肺", "腿", "膝", "脚", "手", "臂", "皮肤"
    ]

    private static func extractBodyPart(from text: String) -> String? {
        for part in bodyParts where text.contains(part) {
            for length in [2, 3] {
                guard text.count >= length else { continue }
                for i in 0...(text.count - length) {
                    let start = text.index(text.startIndex, offsetBy: i)
                    let end = text.index(start, offsetBy: length)
                    let sub = String(text[start..<end])
                    if sub.hasSuffix(part) && sub != part { return sub }
                }
            }
        }
        return nil
    }

    // MARK: - 医院提取

    private static let hospitalSuffixes = ["医院", "卫生院", "诊所", "体检中心"]

    private static func extractHospital(from text: String) -> String? {
        for suffix in hospitalSuffixes {
            if let range = text.range(of: suffix) {
                let prefix = String(text[..<range.lowerBound]).suffix(10)
                    .trimmingCharacters(in: .whitespaces)
                return prefix.isEmpty ? suffix : prefix + suffix
            }
        }
        return nil
    }

    // MARK: - 检查类型提取

    private static let checkupTypes = [
        "CT", "MRI", "核磁", "超声", "B超", "彩超", "X光",
        "胃镜", "肠镜", "心电图", "血常规", "体检", "生化", "病理"
    ]

    private static func extractCheckupType(from text: String) -> String? {
        return checkupTypes.first { text.contains($0) }
    }

    // MARK: - 药品提取

    private static func extractMedication(from text: String) -> String? {
        let keywords = ["吃", "用", "服", "打", "输"]
        let suffixes = ["药", "片", "胶囊", "丸", "剂"]
        for kw in keywords {
            if let range = text.range(of: kw) {
                let after = text[range.upperBound...]
                for suf in suffixes {
                    if let sr = after.range(of: suf) {
                        let name = after[..<sr.lowerBound]
                            .trimmingCharacters(in: .whitespaces)
                        if !name.isEmpty && name.count <= 10 { return name + suf }
                    }
                }
            }
        }
        return nil
    }

    // MARK: - 日期提取

    private static func extractDate(from text: String) -> Date? {
        let calendar = Calendar.current
        if text.contains("今天") || text.contains("今日") { return Date() }
        if text.contains("昨天") || text.contains("昨日") {
            return calendar.date(byAdding: .day, value: -1, to: Date())
        }
        if text.contains("前天") {
            return calendar.date(byAdding: .day, value: -2, to: Date())
        }

        let datePatterns: [(String, String)] = [
            ("\\d{4}年\\d{1,2}月\\d{1,2}日", "yyyy年M月d日"),
            ("\\d{4}-\\d{1,2}-\\d{1,2}", "yyyy-M-d"),
            ("\\d{1,2}月\\d{1,2}日", "M月d日"),
        ]

        for (pattern, format) in datePatterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
                continue
            }
            let dateStr = String(text[Range(match.range, in: text)!])
            let df = DateFormatter()
            df.dateFormat = format
            df.locale = Locale(identifier: "zh_CN")
            if let date = df.date(from: dateStr) {
                if format.hasPrefix("yyyy") { return date }
                return calendar.date(from: DateComponents(
                    year: calendar.component(.year, from: Date()),
                    month: calendar.component(.month, from: date),
                    day: calendar.component(.day, from: date)
                ))
            }
        }
        return nil
    }

    // MARK: - 关键词提取

    private static func extractKeywords(from text: String) -> [String] {
        var keywords: [String] = []
        if let symptom = extractSymptom(from: text) { keywords.append(symptom) }
        if let bodyPart = extractBodyPart(from: text) { keywords.append(bodyPart) }
        if let checkup = extractCheckupType(from: text) { keywords.append(checkup) }
        if let medication = extractMedication(from: text) { keywords.append(medication) }
        let degreeWords = ["最近", "一直", "经常", "偶尔", "突然", "持续", "反复", "轻微"]
        for word in degreeWords where text.contains(word) { keywords.append(word) }
        return keywords
    }

    // MARK: - 标签生成

    private static func generateTags(from parsed: ParsedEvent) -> [String] {
        var tags = [parsed.type.displayName]
        let unique = Set(parsed.keywords)
        tags.append(contentsOf: unique.prefix(5))
        return tags
    }

    // MARK: - 标题生成

    private static func generateTitle(from parsed: ParsedEvent) -> String {
        let summary = parsed.summary
        if summary.count <= 20 { return summary }
        for sep in ["，", "。", "！", "？", ",", ".", "!", "?"] as [Character] {
            if let idx = summary.firstIndex(of: sep) {
                let first = String(summary[..<idx])
                if first.count >= 4 && first.count <= 20 { return first }
            }
        }
        return String(summary.prefix(15)) + "..."
    }

    /// 生成结构化摘要文本
    static func generateStructuredSummary(from parsed: ParsedEvent) -> String {
        var parts: [String] = []
        if let symptom = parsed.possibleSymptom { parts.append("症状：\(symptom)") }
        if let bodyPart = parsed.possibleBodyPart { parts.append("部位：\(bodyPart)") }
        if let checkup = parsed.possibleCheckup { parts.append("检查：\(checkup)") }
        if let hospital = parsed.possibleHospital { parts.append("医院：\(hospital)") }
        if let medication = parsed.possibleMedication { parts.append("用药：\(medication)") }
        if let date = parsed.possibleDate {
            let df = DateFormatter()
            df.dateFormat = "M月d日"
            df.locale = Locale(identifier: "zh_CN")
            parts.append("时间：\(df.string(from: date))")
        }
        return parts.isEmpty ? parsed.type.displayName : parts.joined(separator: " | ")
    }
}
