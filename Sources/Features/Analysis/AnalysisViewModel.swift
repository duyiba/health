import SwiftUI
import Observation

@Observable
final class AnalysisViewModel {
    var currentAnalysis: TrendAnalysis?
    var isLoading = false
    var errorMessage: String?

    private let metricRepository: any HealthMetricRepository
    private let userProfile: UserProfile

    init(
        metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl(),
        userProfile: UserProfile = UserProfile()
    ) {
        self.metricRepository = metricRepository
        self.userProfile = userProfile
    }

    func analyze(metric type: HealthMetricType, period: AnalysisPeriod) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let end = Date()
            let start = end.daysAgo(period.days)

            let recentMetrics = try await metricRepository.fetch(by: type, from: start, to: end)
            let baselineMetrics = try await metricRepository.fetchBaseline(by: type, days: max(period.days, 30))

            guard recentMetrics.count >= 3 else {
                currentAnalysis = nil
                return
            }

            let values = recentMetrics.map(\.value)
            let avg = values.mean
            let med = values.median
            let stdDev = values.standardDeviation
            let trend = recentMetrics.trendDescription

            // Detect anomalies
            var anomalies: [AnomalyPoint] = []
            for metric in recentMetrics {
                let deviation = abs(metric.value - avg)
                if stdDev > 0 && deviation > 2 * stdDev {
                    let severity: AnomalySeverity
                    if deviation > 3 * stdDev {
                        severity = .significant
                    } else if deviation > 2.5 * stdDev {
                        severity = .moderate
                    } else {
                        severity = .mild
                    }
                    anomalies.append(AnomalyPoint(
                        date: metric.date,
                        value: metric.value,
                        deviationFromMean: deviation,
                        severity: severity
                    ))
                }
            }

            // Generate summary
            let baselineAvg = baselineMetrics.map(\.value).mean
            let summaryText: String

            if baselineMetrics.isNotEmpty && baselineAvg > 0 {
                let change = avg.percentageChange(from: baselineAvg)

                if abs(change) < 5 {
                    summaryText = "过去\(period.days)天，\(type.displayName)平均为 \(avg.formattedDecimal1) \(type.unit)，与个人基线基本持平，趋势\(trend.displayName)。数据波动在正常范围内。"
                } else if abs(change) < 15 {
                    let direction = change > 0 ? "上升" : "下降"
                    summaryText = "过去\(period.days)天，\(type.displayName)平均为 \(avg.formattedDecimal1) \(type.unit)，较个人基线\(direction)了 \(abs(change).formattedDecimal0)%。趋势\(trend.displayName)。"
                } else {
                    let direction = change > 0 ? "显著上升" : "显著下降"
                    summaryText = "过去\(period.days)天，\(type.displayName)平均为 \(avg.formattedDecimal1) \(type.unit)，较个人基线\(direction)（\(abs(change).formattedDecimal0)%）。趋势\(trend.displayName)。建议关注此变化趋势，如有不适请咨询医生。"
                }
            } else {
                summaryText = "过去\(period.days)天，\(type.displayName)平均为 \(avg.formattedDecimal1) \(type.unit)，趋势\(trend.displayName)。继续收集数据将提供更有意义的趋势分析。"
            }

            currentAnalysis = TrendAnalysis(
                metricType: type,
                period: period,
                startDate: start,
                endDate: end,
                average: avg,
                median: med,
                min: values.minMax?.min ?? 0,
                max: values.minMax?.max ?? 0,
                standardDeviation: stdDev,
                slope: recentMetrics.linearRegression()?.slope,
                trend: trend,
                anomalies: anomalies,
                summaryText: summaryText,
                dataPoints: recentMetrics
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
