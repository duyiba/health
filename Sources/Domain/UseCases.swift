import Foundation

// MARK: - Analyze Health Data Use Case

/// Main use case: takes raw health metrics and produces body state analysis + trend analysis
struct AnalyzeHealthDataUseCase {
    private let ruleEngine: RuleEngineProtocol
    private let metricRepository: any HealthMetricRepository
    private let bodyStateRepository: any BodyStateRepository
    private let userProfile: UserProfile

    init(
        ruleEngine: RuleEngineProtocol,
        metricRepository: any HealthMetricRepository,
        bodyStateRepository: any BodyStateRepository,
        userProfile: UserProfile
    ) {
        self.ruleEngine = ruleEngine
        self.metricRepository = metricRepository
        self.bodyStateRepository = bodyStateRepository
        self.userProfile = userProfile
    }

    func execute() async throws -> AnalysisResult {
        // 1. Fetch recent metrics (last 7 days)
        let recentStart = Date().daysAgo(7)
        let recentEnd = Date()
        var recentMetrics: [HealthMetricType: [HealthMetric]] = [:]
        var baselineMetrics: [HealthMetricType: [HealthMetric]] = [:]

        let types: [HealthMetricType] = [.sleep, .restingHeartRate, .heartRate, .steps, .activeEnergy, .bloodOxygen]

        for type in types {
            recentMetrics[type] = (try? await metricRepository.fetch(by: type, from: recentStart, to: recentEnd)) ?? []
            baselineMetrics[type] = (try? await metricRepository.fetchBaseline(by: type, days: 30)) ?? []
        }

        // 2. Get previous states for trend comparison
        let previousStates = (try? await bodyStateRepository.fetchLatest()) ?? []

        // 3. Build evaluation context
        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: userProfile,
            previousStates: previousStates
        )

        // 4. Run rule engine
        let bodyStates = ruleEngine.evaluateAll(context: context)

        // 5. Save new body states
        for state in bodyStates {
            try? await bodyStateRepository.save(state)
        }

        // 6. Generate trend analyses for key metrics
        var trendAnalyses: [TrendAnalysis] = []
        for type in types {
            if let analysis = await generateTrendAnalysis(
                type: type,
                metrics: recentMetrics[type] ?? [],
                baseline: baselineMetrics[type] ?? [],
                period: .month
            ) {
                trendAnalyses.append(analysis)
            }
        }

        return AnalysisResult(
            bodyStates: bodyStates,
            trendAnalyses: trendAnalyses,
            generatedDate: Date()
        )
    }

    private func generateTrendAnalysis(
        type: HealthMetricType,
        metrics: [HealthMetric],
        baseline: [HealthMetric],
        period: AnalysisPeriod
    ) async -> TrendAnalysis? {
        guard metrics.count >= 3 else { return nil }

        let values = metrics.map(\.value)
        let avg = values.mean
        let med = values.median
        let stdDev = values.standardDeviation
        let trend = metrics.trendDescription

        // Detect anomalies (values > 2 standard deviations from mean)
        var anomalies: [AnomalyPoint] = []
        for metric in metrics {
            let deviation = abs(metric.value - avg)
            if deviation > 2 * stdDev && stdDev > 0 {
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

        // Generate natural language summary
        let summaryText: String
        let baselineAvg = baseline.map(\.value).mean

        if baseline.isNotEmpty && baselineAvg > 0 {
            let change = avg.percentageChange(from: baselineAvg)
            let trendText = trend.displayName

            switch abs(change) {
            case 0..<5:
                summaryText = "过去\(period.days)天\(type.displayName)与个人基线基本持平，\(trendText)。"
            case 5..<15:
                let direction = change > 0 ? "上升" : "下降"
                summaryText = "过去\(period.days)天\(type.displayName)较个人基线\(direction)了 \(abs(change).formattedDecimal0)%，\(trendText)。"
            default:
                let direction = change > 0 ? "上升" : "下降"
                summaryText = "过去\(period.days)天\(type.displayName)较个人基线显著\(direction)（\(abs(change).formattedDecimal0)%）。建议关注此变化。\(trendText)。"
            }
        } else {
            let trendText = trend.displayName
            summaryText = "过去\(period.days)天\(type.displayName)平均为 \(avg.formattedDecimal1) \(type.unit)，趋势\(trendText)。"
        }

        return TrendAnalysis(
            metricType: type,
            period: period,
            startDate: metrics.first?.date ?? Date(),
            endDate: metrics.last?.date ?? Date(),
            average: avg,
            median: med,
            min: values.minMax?.min ?? 0,
            max: values.minMax?.max ?? 0,
            standardDeviation: stdDev,
            slope: metrics.linearRegression()?.slope,
            trend: trend,
            anomalies: anomalies,
            summaryText: summaryText,
            dataPoints: metrics
        )
    }
}

struct AnalysisResult {
    let bodyStates: [BodyState]
    let trendAnalyses: [TrendAnalysis]
    let generatedDate: Date
}

// MARK: - Generate Health Summary Use Case

struct GenerateHealthSummaryUseCase {
    private let metricRepository: any HealthMetricRepository
    private let recordRepository: any MedicalRecordRepository
    private let bodyStateRepository: any BodyStateRepository
    private let ruleEngine: RuleEngineProtocol
    private let userProfile: UserProfile

    init(
        metricRepository: any HealthMetricRepository,
        recordRepository: any MedicalRecordRepository,
        bodyStateRepository: any BodyStateRepository,
        ruleEngine: RuleEngineProtocol = RuleEngine(),
        userProfile: UserProfile
    ) {
        self.metricRepository = metricRepository
        self.recordRepository = recordRepository
        self.bodyStateRepository = bodyStateRepository
        self.ruleEngine = ruleEngine
        self.userProfile = userProfile
    }

    func execute() async throws -> HealthSummary {
        // 1. Get recent body states
        let bodyStates = (try? await bodyStateRepository.fetchLatest()) ?? []

        // 2. Get recent medical records
        let records = (try? await recordRepository.fetchRecords(
            from: Date().daysAgo(365),
            to: Date()
        )) ?? []

        // 3. Generate trend analyses for all key metrics
        let analyzeUseCase = AnalyzeHealthDataUseCase(
            ruleEngine: ruleEngine,
            metricRepository: metricRepository,
            bodyStateRepository: bodyStateRepository,
            userProfile: userProfile
        )
        let analysis = (try? await analyzeUseCase.execute()) ?? AnalysisResult(
            bodyStates: [],
            trendAnalyses: [],
            generatedDate: Date()
        )

        // 4. Build anomaly summary
        let allAnomalies = analysis.trendAnalyses.flatMap(\.anomalies)
        let anomalySummary: String
        if allAnomalies.isEmpty {
            anomalySummary = "近期未检测到显著异常指标。"
        } else {
            let significantCount = allAnomalies.filter { $0.severity == .significant }.count
            if significantCount > 0 {
                anomalySummary = "检测到 \(allAnomalies.count) 个异常数据点，其中 \(significantCount) 个需要关注。"
            } else {
                anomalySummary = "检测到 \(allAnomalies.count) 个轻度异常数据点，总体趋势稳定。"
            }
        }

        // 5. Build timeline events
        var timeline: [HealthTimelineEvent] = []

        for state in bodyStates {
            if state.level <= .poor {
                timeline.append(HealthTimelineEvent(
                    date: state.date,
                    title: "\(state.type.displayName)偏低",
                    description: state.summary,
                    category: .bodyState,
                    importance: state.level
                ))
            }
        }

        for record in records.sorted(by: { $0.examinationDate > $1.examinationDate }).prefix(10) {
            timeline.append(HealthTimelineEvent(
                date: record.examinationDate,
                title: "\(record.hospitalName ?? "未知医院") - \(record.examinationType ?? "检查")",
                description: record.doctorConclusion ?? "无结论记录",
                category: .medicalRecord,
                importance: .normal
            ))
        }

        for anomaly in allAnomalies.filter({ $0.severity == .significant }).prefix(5) {
            timeline.append(HealthTimelineEvent(
                date: anomaly.date,
                title: "异常数据点",
                description: "偏离均值 \(anomaly.deviationFromMean.formattedDecimal1)",
                category: .anomaly,
                importance: .poor
            ))
        }

        timeline.sort { $0.date > $1.date }

        return HealthSummary(
            generatedDate: Date(),
            profile: userProfile,
            recentBodyStates: bodyStates,
            trendAnalyses: analysis.trendAnalyses,
            recentRecords: records,
            anomalySummary: anomalySummary,
            timeline: timeline
        )
    }
}

// MARK: - Import Medical Record Use Case

struct ImportMedicalRecordUseCase {
    private let recordRepository: any MedicalRecordRepository
    private let ocrService: OCRServiceProtocol

    init(recordRepository: any MedicalRecordRepository, ocrService: OCRServiceProtocol) {
        self.recordRepository = recordRepository
        self.ocrService = ocrService
    }

    /// Import a medical report from image data
    func execute(from imageData: Data) async throws -> MedicalRecord {
        // 1. OCR recognition
        let ocrResult = try await ocrService.recognizeText(from: imageData)

        // 2. Parse OCR result into structured data
        let parsed = OCRResultParser.parse(ocrResult)

        // 3. Create medical record
        var record = MedicalRecord(
            hospitalName: parsed.hospitalName,
            examinationDate: parsed.examinationDate ?? Date(),
            examinationType: parsed.examinationType,
            doctorConclusion: parsed.conclusion,
            indicators: parsed.indicators,
            tags: parsed.tags
        )

        // 4. Save
        try await recordRepository.save(record)
        return record
    }
}
