import AppIntents
import SwiftUI

// MARK: - Health Status Intent

/// "今天我的身体状态怎么样" — Checks today's body state and returns natural language summary
struct HealthStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "查询身体状态"
    static let description = IntentDescription(
        "查询今天您的身体状态，包括恢复、精力、压力和活动状态。",
        categoryName: "健康",
        searchKeywords: ["身体状态", "健康", "状态", "今天"]
    )

    @MainActor
    func perform() async throws -> some ReturnsValue<String> & ProvidesDialog {
        let metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl()
        let bodyStateRepository: any BodyStateRepository = BodyStateRepositoryImpl()
        let ruleEngine: RuleEngineProtocol = RuleEngine()

        let useCase = AnalyzeHealthDataUseCase(
            ruleEngine: ruleEngine,
            metricRepository: metricRepository,
            bodyStateRepository: bodyStateRepository,
            userProfile: UserProfile()
        )

        do {
            let result = try await useCase.execute()

            guard result.bodyStates.isNotEmpty else {
                return .result(
                    value: "暂无足够的健康数据。请确保已授权Apple健康数据访问。",
                    dialog: "目前没有足够的健康数据进行分析。请打开健康档案App完成健康数据授权。"
                )
            }

            let summary = buildSummary(from: result.bodyStates)
            return .result(value: summary, dialog: "\(result.bodyStates.count)项身体状态已更新。\(summary)")
        } catch {
            return .result(
                value: "无法获取身体状态数据，请检查健康数据授权。",
                dialog: "暂时无法获取健康数据。"
            )
        }
    }

    private func buildSummary(from states: [BodyState]) -> String {
        var parts: [String] = []

        for state in states {
            parts.append("\(state.type.displayName)\(state.level.displayName)")
        }

        let goodStates = states.filter { $0.level >= .good }
        let poorStates = states.filter { $0.level <= .poor }

        if poorStates.isEmpty {
            return "您的身体状态良好。" + parts.joined(separator: "，")
        } else {
            let poorNames = poorStates.map(\.type.displayName).joined(separator: "和")
            return "需要关注您的\(poorNames)。" + parts.joined(separator: "，")
        }
    }
}

// MARK: - Abnormal Check Intent

/// "最近我哪里不对劲" — Checks for abnormal health patterns
struct AbnormalCheckIntent: AppIntent {
    static let title: LocalizedStringResource = "检查异常情况"
    static let description = IntentDescription(
        "检查最近健康数据中的异常变化。",
        categoryName: "健康",
        searchKeywords: ["不对劲", "异常", "身体", "最近"]
    )

    @MainActor
    func perform() async throws -> some ReturnsValue<String> & ProvidesDialog {
        let metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl()

        var abnormalFindings: [String] = []

        let types: [HealthMetricType] = [.restingHeartRate, .sleep, .steps, .bloodOxygen]
        for type in types {
            if let baseline = try? await metricRepository.fetchBaseline(by: type, days: 30),
               baseline.count >= 5 {
                let recent = Array(baseline.suffix(7))
                let trend = recent.trendDescription
                let avg = recent.map(\.value).mean
                let baselineAvg = baseline.map(\.value).mean

                if baselineAvg > 0 {
                    let change = avg.percentageChange(from: baselineAvg)

                    if type == .restingHeartRate && change > 10 {
                        abnormalFindings.append("静息心率比平时升高了\(change.formattedDecimal0)%，可能身体在恢复或处于压力中")
                    } else if type == .sleep && change < -15 {
                        abnormalFindings.append("睡眠时长比平时减少了\(abs(change).formattedDecimal0)%")
                    } else if type == .bloodOxygen && avg < 95 {
                        abnormalFindings.append("血氧饱和度偏低，平均\(avg.formattedDecimal1)%")
                    }
                }

                if trend == .declining {
                    abnormalFindings.append("\(type.displayName)呈持续下降趋势")
                }
            }
        }

        if abnormalFindings.isEmpty {
            return .result(
                value: "最近未检测到明显异常。各项健康指标与您的个人基线相比基本稳定。",
                dialog: "最近没有发现明显的异常情况。您的健康指标看起来稳定。"
            )
        }

        let summary = "检测到以下变化：" + abnormalFindings.joined(separator: "。")
        return .result(value: summary, dialog: "发现了几项需要关注的变化。\(summary)")
    }
}

// MARK: - Generate Summary Intent

/// "生成就医摘要" — Generates a clinic-ready health summary
struct GenerateSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "生成就医摘要"
    static let description = IntentDescription(
        "生成一份医生版健康摘要，包含最近的身体状态、趋势分析和异常指标。可以导出为PDF。",
        categoryName: "健康",
        searchKeywords: ["就医", "摘要", "报告", "医生"]
    )

    @MainActor
    func perform() async throws -> some ReturnsValue<String> & ProvidesDialog & OpensIntent {
        let metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl()
        let bodyStateRepository: any BodyStateRepository = BodyStateRepositoryImpl()
        let recordRepository: any MedicalRecordRepository = MedicalRecordRepositoryImpl()

        let useCase = GenerateHealthSummaryUseCase(
            metricRepository: metricRepository,
            recordRepository: recordRepository,
            bodyStateRepository: bodyStateRepository,
            userProfile: UserProfile()
        )

        do {
            let summary = try await useCase.execute()

            var result = "就医健康摘要已生成。\n"

            let poorStates = summary.recentBodyStates.filter { $0.level <= .poor }
            if poorStates.isNotEmpty {
                result += "需要关注：" + poorStates.map(\.type.displayName).joined(separator: "、") + "。"
            }

            result += summary.anomalySummary

            result += "打开App可查看完整摘要并导出PDF。"

            return .result(
                value: result,
                dialog: "就医摘要已生成。\(poorStates.isNotEmpty ? "有几项身体状态需要关注。" : "整体状态良好。")打开健康档案查看详情。"
            )
        } catch {
            return .result(
                value: "生成摘要失败，请确认有足够的健康数据。",
                dialog: "暂时无法生成就医摘要。"
            )
        }
    }
}

// MARK: - Log Feeling Intent

/// "记录一个身体感受" — Logs a symptom or feeling
struct LogFeelingIntent: AppIntent {
    static let title: LocalizedStringResource = "记录身体感受"
    static let description = IntentDescription(
        "记录一个身体感受或症状，方便后续追踪。",
        categoryName: "健康",
        searchKeywords: ["记录", "感受", "症状", "身体"]
    )

    @Parameter(title: "感受描述")
    var content: String

    @Parameter(title: "严重程度", default: 3)
    var severity: Int

    init() {}

    init(content: String, severity: Int) {
        self.content = content
        self.severity = severity
    }

    @MainActor
    func perform() async throws -> some ReturnsValue<String> & ProvidesDialog {
        let log = SymptomLog(
            content: content,
            severityLevel: min(5, max(1, severity)),
            date: Date()
        )

        // Save to CoreData
        let context = CoreDataStack.shared.newBackgroundContext()
        try await context.perform {
            let mo = CDSymptomLogMO(context: context)
            mo.update(from: log)
            try context.save()
        }

        let severityText = ["", "轻微", "轻度", "中度", "较重", "严重"][min(5, max(1, severity))]
        return .result(
            value: "已记录：\(severityText)程度的「\(content)」",
            dialog: "已记录您的身体感受。"
        )
    }
}

// MARK: - Shortcuts Provider

struct HealthArchiveShortcuts: AppShortcutsProvider {
    static var shortcutTileColor = ShortcutTileColor.navy

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: HealthStatusIntent(),
            phrases: [
                "在${applicationName}查看今天身体状态",
                "用${applicationName}查询健康状态",
                "让${applicationName}告诉我身体怎么样",
                "通过${applicationName}查看恢复状态"
            ],
            shortTitle: "查询身体状态",
            systemImageName: "heart.text.square"
        )

        AppShortcut(
            intent: AbnormalCheckIntent(),
            phrases: [
                "在${applicationName}检查最近哪里不对劲",
                "用${applicationName}检查身体异常",
                "让${applicationName}查看健康变化",
                "通过${applicationName}查看异常指标"
            ],
            shortTitle: "检查异常",
            systemImageName: "exclamationmark.shield"
        )

        AppShortcut(
            intent: GenerateSummaryIntent(),
            phrases: [
                "在${applicationName}生成就医摘要",
                "用${applicationName}生成健康摘要",
                "让${applicationName}准备就医报告",
                "通过${applicationName}生成医生报告"
            ],
            shortTitle: "生成就医摘要",
            systemImageName: "cross.case"
        )

        AppShortcut(
            intent: LogFeelingIntent(),
            phrases: [
                "在${applicationName}记录身体感受",
                "用${applicationName}记录症状",
                "让${applicationName}记录我的感受",
                "通过${applicationName}记录身体状况"
            ],
            shortTitle: "记录感受",
            systemImageName: "pencil.and.outline"
        )
    }
}
