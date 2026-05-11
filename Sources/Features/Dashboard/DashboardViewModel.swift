import SwiftUI
import Observation

// MARK: - View Model

@Observable
final class DashboardViewModel {
    var bodyStates: [BodyState] = []
    var trendSummaries: [TrendSummaryItem] = []
    var significantChanges: [SignificantChangeItem] = []
    var isSyncing = false
    var lastSyncDate: Date?
    var errorMessage: String?

    var hasSignificantChanges: Bool {
        significantChanges.isNotEmpty
    }

    private let syncService: HealthKitSyncService
    private let metricRepository: any HealthMetricRepository
    private let bodyStateRepository: any BodyStateRepository
    private let ruleEngine: RuleEngineProtocol

    init(
        syncService: HealthKitSyncService = HealthKitSyncService(),
        metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl(),
        bodyStateRepository: any BodyStateRepository = BodyStateRepositoryImpl(),
        ruleEngine: RuleEngineProtocol = RuleEngine()
    ) {
        self.syncService = syncService
        self.metricRepository = metricRepository
        self.bodyStateRepository = bodyStateRepository
        self.ruleEngine = ruleEngine

        self.lastSyncDate = UserDefaults.standard.object(forKey: "sync.last_sync_date") as? Date
    }

    func loadInitialData() async {
        await refresh()
    }

    func refresh() async {
        await syncHealthData()
        await loadBodyStates()
        await loadTrendSummaries()
        await detectChanges()
    }

    func syncHealthData() async {
        guard !isSyncing else { return }

        isSyncing = true

        do {
            try await syncService.syncAll()
            lastSyncDate = Date()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }

        isSyncing = false
    }

    private func loadBodyStates() async {
        do {
            let states = try await bodyStateRepository.fetchLatest()
            bodyStates = states
        } catch {
            // Silently handle - data may not be available yet
        }
    }

    private func loadTrendSummaries() async {
        var summaries: [TrendSummaryItem] = []

        let types: [HealthMetricType] = [.sleep, .restingHeartRate, .steps, .bloodOxygen]

        for type in types {
            if let baseline = try? await metricRepository.fetchBaseline(by: type, days: 30),
               baseline.count >= 5 {
                let recent = baseline.suffix(7)
                let trend = Array(recent).trendDescription
                let avg = recent.map(\.value).mean
                let baselineAvg = baseline.map(\.value).mean

                var summaryText: String
                if baselineAvg > 0 {
                    let change = avg.percentageChange(from: baselineAvg)
                    if abs(change) < 5 {
                        summaryText = "与个人基线基本持平"
                    } else {
                        let direction = change > 0 ? "上升" : "下降"
                        summaryText = "较基线\(direction) \(abs(change).formattedDecimal0)%"
                    }
                } else {
                    summaryText = "平均 \(avg.formattedDecimal1) \(type.unit)"
                }

                summaries.append(TrendSummaryItem(
                    id: UUID(),
                    metricName: type.displayName,
                    iconName: type.iconName,
                    summaryText: summaryText,
                    trend: trend
                ))
            }
        }

        trendSummaries = summaries
    }

    private func detectChanges() async {
        var changes: [SignificantChangeItem] = []

        // Check for significant metric changes
        let types: [(HealthMetricType, StateLevel)] = [
            (.restingHeartRate, .poor),
            (.sleep, .poor),
            (.steps, .poor),
            (.bloodOxygen, .critical)
        ]

        for (type, threshold) in types {
            if let baseline = try? await metricRepository.fetchBaseline(by: type, days: 30),
               baseline.count >= 5 {
                let recent = Array(baseline.suffix(7))
                let trend = recent.trendDescription
                let avg = recent.map(\.value).mean
                let baselineAvg = baseline.map(\.value).mean

                if baselineAvg > 0 {
                    let change = avg.percentageChange(from: baselineAvg)

                    if type == .restingHeartRate && change > 10 {
                        changes.append(SignificantChangeItem(
                            id: UUID(),
                            title: "静息心率升高",
                            description: "近7天静息心率较基线高 \(change.formattedDecimal0)%，可能身体正在恢复或处于压力状态。",
                            iconName: "heart",
                            level: .poor
                        ))
                    } else if type == .sleep && change < -15 {
                        changes.append(SignificantChangeItem(
                            id: UUID(),
                            title: "睡眠时长下降",
                            description: "近7天睡眠时长较基线下降 \(abs(change).formattedDecimal0)%，建议关注睡眠质量。",
                            iconName: "bed.double",
                            level: .poor
                        ))
                    } else if type == .steps && change < -30 {
                        changes.append(SignificantChangeItem(
                            id: UUID(),
                            title: "活动量下降",
                            description: "近7天活动量较基线下降 \(abs(change).formattedDecimal0)%，保持规律运动有益健康。",
                            iconName: "figure.walk",
                            level: .normal
                        ))
                    } else if type == .bloodOxygen && avg < 95 {
                        changes.append(SignificantChangeItem(
                            id: UUID(),
                            title: "血氧偏低",
                            description: "近7天平均血氧 \(avg.formattedDecimal1)%，低于正常范围。建议关注呼吸系统健康状态。",
                            iconName: "lungs",
                            level: .critical
                        ))
                    }
                }

                // Check for long-term declining trend
                if trend == .declining && type == .steps && recent.count >= 5 {
                    changes.append(SignificantChangeItem(
                        id: UUID(),
                        title: "\(type.displayName)持续下降",
                        description: "活动量呈持续下降趋势，建议适当增加日常运动。",
                        iconName: type.iconName,
                        level: .normal
                    ))
                }
            }
        }

        // Also check body state changes
        if bodyStates.isNotEmpty {
            for state in bodyStates where state.level <= .poor {
                changes.append(SignificantChangeItem(
                    id: UUID(),
                    title: "\(state.type.displayName)偏低",
                    description: state.summary,
                    iconName: state.type.iconName,
                    level: state.level
                ))
            }
        }

        significantChanges = changes
    }

    func logSymptom(content: String, severity: Int) async {
        let log = SymptomLog(
            content: content,
            severityLevel: min(5, max(1, severity)),
            date: Date()
        )
        let context = CoreDataStack.shared.newBackgroundContext()
        do {
            try await context.perform {
                let mo = CDSymptomLogMO(context: context)
                mo.update(from: log)
                try context.save()
            }
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - Supporting Types

struct TrendSummaryItem: Identifiable {
    let id: UUID
    let metricName: String
    let iconName: String
    let summaryText: String
    let trend: TrendDirection
}

struct SignificantChangeItem: Identifiable {
    let id: UUID
    let title: String
    let description: String
    let iconName: String
    let level: StateLevel
}
