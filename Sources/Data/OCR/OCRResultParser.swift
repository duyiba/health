import Foundation

/// Parses raw OCR results from medical reports into structured data
struct OCRResultParser {

    struct ParsedResult {
        var hospitalName: String?
        var examinationDate: Date?
        var examinationType: String?
        var conclusion: String?
        var indicators: [LabIndicator]
        var tags: [String]

        init(
            hospitalName: String? = nil,
            examinationDate: Date? = nil,
            examinationType: String? = nil,
            conclusion: String? = nil,
            indicators: [LabIndicator] = [],
            tags: [String] = []
        ) {
            self.hospitalName = hospitalName
            self.examinationDate = examinationDate
            self.examinationType = examinationType
            self.conclusion = conclusion
            self.indicators = indicators
            self.tags = tags
        }
    }

    static func parse(_ ocrResult: OCRResult) -> ParsedResult {
        let rawText = ocrResult.rawText
        let lines = ocrResult.lines

        var result = ParsedResult()

        result.hospitalName = extractHospitalName(from: lines)
        result.examinationDate = extractExaminationDate(from: rawText)
        result.examinationType = extractExaminationType(from: lines)
        result.conclusion = extractConclusion(from: rawText)
        result.indicators = extractIndicators(from: lines)
        result.tags = inferTags(from: result)

        return result
    }

    // MARK: - Hospital Name Extraction

    private static func extractHospitalName(from lines: [OCRLine]) -> String? {
        // Common hospital name patterns in Chinese
        let hospitalPatterns = [
            "医院",
            "卫生院",
            "卫生服务中心",
            "诊所",
            "体检中心",
            "医疗中心"
        ]

        // Check first few lines (header) with higher priority
        let headerLines = lines.prefix(5)
        for line in headerLines {
            for pattern in hospitalPatterns {
                if line.text.contains(pattern) && line.confidence > 0.4 {
                    return line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        // Fallback: search all lines
        for line in lines {
            for pattern in hospitalPatterns {
                if line.text.contains(pattern) && line.confidence > 0.4 {
                    return line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        return nil
    }

    // MARK: - Date Extraction

    private static let datePatterns: [(regex: NSRegularExpression, format: String)] = {
        let patterns: [(String, String)] = [
            ("\\d{4}[-/年]\\d{1,2}[-/月]\\d{1,2}[日]?", "yyyy-MM-dd"),
            ("\\d{1,2}[-/月]\\d{1,2}[日][/]?\\d{2,4}", "MM-dd-yyyy"),
            ("\\d{4}年\\d{1,2}月\\d{1,2}日", "yyyy年MM月dd日"),
        ]

        return patterns.compactMap { pattern, format in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
                return nil
            }
            return (regex, format)
        }
    }()

    private static func extractExaminationDate(from rawText: String) -> Date? {
        // Date-related keywords
        let dateKeywords = ["检查日期", "检验日期", "报告日期", "采样日期", "日期", "Date"]

        for (regex, format) in datePatterns {
            let range = NSRange(rawText.startIndex..., in: rawText)
            if let match = regex.firstMatch(in: rawText, options: [], range: range) {
                let matchedString = (rawText as NSString).substring(with: match.range)
                let normalized = normalizeDateString(matchedString, format: format)
                if let date = parseDate(normalized, format: format) {
                    return date
                }
            }
        }

        return nil
    }

    private static func normalizeDateString(_ string: String, format: String) -> String {
        var result = string
            .replacingOccurrences(of: "年", with: "-")
            .replacingOccurrences(of: "月", with: "-")
            .replacingOccurrences(of: "日", with: "")
            .replacingOccurrences(of: "/", with: "-")

        // Ensure yyyy-MM-dd format
        return result
    }

    private static func parseDate(_ string: String, format: String) -> Date? {
        let normalizedFormat = "yyyy-MM-dd"
        let formatter = DateFormatter()
        formatter.dateFormat = normalizedFormat
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.date(from: normalizeDateString(string, format: format))
    }

    // MARK: - Examination Type Extraction

    private static let examTypeKeywords: [String: String] = [
        "血常规": "血常规",
        "尿常规": "尿常规",
        "生化全套": "生化检查",
        "肝功能": "肝功能",
        "肾功能": "肾功能",
        "血脂": "血脂检查",
        "血糖": "血糖检查",
        "心电图": "心电图",
        "B超": "B超检查",
        "彩超": "彩超检查",
        "CT": "CT检查",
        "X光": "X光检查",
        "核磁共振": "核磁共振",
        "MRI": "核磁共振",
        "体检": "体检报告",
        "入院记录": "入院记录",
        "出院记录": "出院记录",
        "门诊病历": "门诊病历",
    ]

    private static func extractExaminationType(from lines: [OCRLine]) -> String? {
        let headerLines = lines.prefix(8)
        for line in headerLines {
            for (keyword, type) in examTypeKeywords {
                if line.text.contains(keyword) && line.confidence > 0.4 {
                    return type
                }
            }
        }
        return nil
    }

    // MARK: - Conclusion Extraction

    private static func extractConclusion(from rawText: String) -> String? {
        let conclusionKeywords = [
            "结论", "诊断", "印象", "建议", "结果",
            "Conclusion", "Diagnosis", "Impression"
        ]

        // Find the conclusion section
        for keyword in conclusionKeywords {
            if let range = rawText.range(of: keyword) {
                // Extract text after the keyword
                let afterKeyword = rawText[range.upperBound...]
                // Take until we hit a clear section break or end
                let sentences = afterKeyword
                    .components(separatedBy: CharacterSet.newlines)
                    .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

                let conclusionText = sentences.prefix(5).joined(separator: "\n")
                if conclusionText.count > 5 {
                    return conclusionText.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        return nil
    }

    // MARK: - Lab Indicator Extraction

    /// Common lab indicator patterns in Chinese medical reports
    private static let indicatorPattern = try? NSRegularExpression(
        pattern: #"([\u4e00-\u9fff\w]+)\s+([\d.]+)\s*([\u4e00-\u9fff\w/%]+)?\s*([\d.]+[-~][\d.]+|[\d.<>]+[-~][\d.<>]+)?"#,
        options: []
    )

    private static let knownIndicators: Set<String> = [
        "白细胞", "WBC", "红细胞", "RBC", "血红蛋白", "HGB", "血小板", "PLT",
        "谷丙转氨酶", "ALT", "谷草转氨酶", "AST", "总蛋白", "白蛋白",
        "总胆红素", "直接胆红素", "肌酐", "尿素氮", "尿酸",
        "空腹血糖", "餐后血糖", "糖化血红蛋白", "HbA1c",
        "总胆固醇", "甘油三酯", "高密度脂蛋白", "低密度脂蛋白",
        "收缩压", "舒张压", "心率", "体温", "BMI", "体重指数",
        "钾", "钠", "氯", "钙", "镁", "铁"
    ]

    private static func extractIndicators(from lines: [OCRLine]) -> [LabIndicator] {
        var indicators: [LabIndicator] = []

        for line in lines {
            guard line.confidence > 0.4 else { continue }

            let text = line.text.trimmingCharacters(in: .whitespaces)

            // Try to match indicator pattern
            for knownIndicator in knownIndicators {
                if text.contains(knownIndicator) {
                    if let parsed = parseIndicatorLine(text, indicatorName: knownIndicator) {
                        indicators.append(parsed)
                        break
                    }
                }
            }
        }

        // Deduplicate by name
        var seen: Set<String> = []
        indicators = indicators.filter { seen.insert($0.name).inserted }

        return indicators
    }

    private static func parseIndicatorLine(_ text: String, indicatorName: String) -> LabIndicator? {
        // Extract numeric value from the line
        let numberPattern = try? NSRegularExpression(pattern: #"(\d+\.?\d*)"#, options: [])
        guard let regex = numberPattern else { return nil }

        let range = NSRange(text.startIndex..., in: text)
        let matches = regex.matches(in: text, options: [], range: range)

        let numbers = matches.compactMap { match -> Double? in
            let str = (text as NSString).substring(with: match.range)
            return Double(str)
        }

        guard let value = numbers.first else { return nil }

        // Try to find reference range (contains ~ or -)
        let referenceRange: String? = {
            let refPattern = try? NSRegularExpression(pattern: #"([\d.]+[-~][\d.]+)|([<≤>≥]?\s*[\d.]+)"#, options: [])
            guard let refRegex = refPattern else { return nil }
            let matches = refRegex.matches(in: text, options: [], range: range)
            if matches.count >= 2 {
                return (text as NSString).substring(with: matches[1].range)
            }
            return nil
        }()

        // Determine if value is abnormal (simple range check)
        var isAbnormal = false
        if let refRange = referenceRange {
            isAbnormal = !isValueInRange(value, rangeString: refRange)
        }

        // Infer category
        let category = inferIndicatorCategory(indicatorName)

        return LabIndicator(
            name: indicatorName,
            value: value,
            unit: inferUnit(indicatorName),
            referenceRange: referenceRange,
            isAbnormal: isAbnormal,
            category: category,
            date: Date()
        )
    }

    private static func isValueInRange(_ value: Double, rangeString: String) -> Bool {
        let parts = rangeString.components(separatedBy: CharacterSet(charactersIn: "-~"))
        guard parts.count == 2,
              let lower = Double(parts[0].trimmingCharacters(in: .whitespaces)),
              let upper = Double(parts[1].trimmingCharacters(in: .whitespaces)) else {
            return true // Can't determine, assume in range
        }
        return value >= lower && value <= upper
    }

    private static func inferUnit(_ indicatorName: String) -> String? {
        let unitMap: [String: String] = [
            "白细胞": "10^9/L", "WBC": "10^9/L",
            "红细胞": "10^12/L", "RBC": "10^12/L",
            "血红蛋白": "g/L", "HGB": "g/L",
            "血小板": "10^9/L", "PLT": "10^9/L",
            "谷丙转氨酶": "U/L", "ALT": "U/L",
            "谷草转氨酶": "U/L", "AST": "U/L",
            "肌酐": "μmol/L", "尿素氮": "mmol/L", "尿酸": "μmol/L",
            "空腹血糖": "mmol/L", "餐后血糖": "mmol/L",
            "总胆固醇": "mmol/L", "甘油三酯": "mmol/L",
            "高密度脂蛋白": "mmol/L", "低密度脂蛋白": "mmol/L",
            "收缩压": "mmHg", "舒张压": "mmHg",
            "心率": "bpm", "体温": "°C",
            "钾": "mmol/L", "钠": "mmol/L", "氯": "mmol/L",
            "钙": "mmol/L", "镁": "mmol/L", "铁": "μmol/L",
        ]
        return unitMap[indicatorName]
    }

    private static func inferIndicatorCategory(_ name: String) -> String {
        let bloodRoutine: Set<String> = ["白细胞", "WBC", "红细胞", "RBC", "血红蛋白", "HGB", "血小板", "PLT"]
        let liverFunction: Set<String> = ["谷丙转氨酶", "ALT", "谷草转氨酶", "AST", "总蛋白", "白蛋白", "总胆红素", "直接胆红素"]
        let kidneyFunction: Set<String> = ["肌酐", "尿素氮", "尿酸"]
        let bloodSugar: Set<String> = ["空腹血糖", "餐后血糖", "糖化血红蛋白", "HbA1c"]
        let bloodLipid: Set<String> = ["总胆固醇", "甘油三酯", "高密度脂蛋白", "低密度脂蛋白"]
        let electrolytes: Set<String> = ["钾", "钠", "氯", "钙", "镁", "铁"]

        if bloodRoutine.contains(name) { return "血常规" }
        if liverFunction.contains(name) { return "肝功能" }
        if kidneyFunction.contains(name) { return "肾功能" }
        if bloodSugar.contains(name) { return "血糖" }
        if bloodLipid.contains(name) { return "血脂" }
        if electrolytes.contains(name) { return "电解质" }

        return "其他"
    }

    // MARK: - Tag Inference

    private static func inferTags(from result: ParsedResult) -> [String] {
        var tags: [String] = []

        if let examType = result.examinationType {
            tags.append(examType)
        }

        if let hospital = result.hospitalName {
            tags.append(hospital.components(separatedBy: CharacterSet(charactersIn: " -（）()")).first ?? hospital)
        }

        let categories = Set(result.indicators.compactMap(\.category))
        tags.append(contentsOf: categories)

        return Array(tags)
    }
}
