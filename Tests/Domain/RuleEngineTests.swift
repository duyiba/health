import XCTest
@testable import HealthArchive

final class RuleEngineTests: XCTestCase {
    var ruleEngine: RuleEngine!
    var baselineMetrics: [HealthMetricType: [HealthMetric]] = [:]
    var testProfile: UserProfile!

    override func setUp() {
        super.setUp()
        ruleEngine = RuleEngine()
        testProfile = UserProfile(
            name: "测试用户",
            dateOfBirth: Calendar.current.date(byAdding: .year, value: -30, to: Date()),
            biologicalSex: .male
        )
        baselineMetrics = createBaselineMetrics()
    }

    override func tearDown() {
        ruleEngine = nil
        baselineMetrics = [:]
        testProfile = nil
        super.tearDown()
    }

    // MARK: - Recovery State Tests

    func test_recoveryState_goodSleepAndStableRHR_returnsGoodOrBetter() {
        // Given: good sleep and stable RHR
        let recentMetrics = createRecentMetrics(
            sleepAvg: 7.5,      // Good sleep
            rhrAvg: 62.0,       // Stable RHR (close to baseline 60)
            heartRateAvg: 72.0,
            stepsAvg: 8000,
            activeEnergyAvg: 400
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        // When
        let result = ruleEngine.evaluate(type: .recovery, context: context)

        // Then
        XCTAssertNotNil(result)
        XCTAssertGreaterThanOrEqual(result!.level, .normal)
    }

    func test_recoveryState_poorSleepAndElevatedRHR_returnsPoorOrWorse() {
        // Given: poor sleep and elevated RHR
        let recentMetrics = createRecentMetrics(
            sleepAvg: 4.5,      // Poor sleep (baseline is 7)
            rhrAvg: 70.0,       // Elevated RHR (baseline is 60, +16.7%)
            heartRateAvg: 78.0,
            stepsAvg: 6000,
            activeEnergyAvg: 300
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        // When
        let result = ruleEngine.evaluate(type: .recovery, context: context)

        // Then
        XCTAssertNotNil(result)
        XCTAssertLessThanOrEqual(result!.level, .poor)
        XCTAssertTrue(result!.contributingFactors.count > 0)
        XCTAssertFalse(result!.summary.isEmpty)
    }

    // MARK: - Energy State Tests

    func test_energyState_adequateSleep_returnsGoodOrBetter() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 8.0,      // Above recommended 7h
            rhrAvg: 62.0,
            heartRateAvg: 72.0,
            stepsAvg: 8000,
            activeEnergyAvg: 400
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .energy, context: context)

        XCTAssertNotNil(result)
        XCTAssertGreaterThanOrEqual(result!.level, .good)
    }

    func test_energyState_severelyInsufficientSleep_returnsPoorOrWorse() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 4.0,      // Severely insufficient
            rhrAvg: 62.0,
            heartRateAvg: 72.0,
            stepsAvg: 2000,     // Very inactive
            activeEnergyAvg: 150
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .energy, context: context)

        XCTAssertNotNil(result)
        XCTAssertLessThanOrEqual(result!.level, .poor)
        XCTAssertTrue(result!.summary.contains("睡眠严重不足") || result!.summary.contains("睡眠时长不足"))
    }

    // MARK: - Stress State Tests

    func test_stressState_significantRHRElevation_returnsPoorOrWorse() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 6.0,
            rhrAvg: 72.0,       // +20% from baseline of 60
            heartRateAvg: 82.0,
            stepsAvg: 7000,
            activeEnergyAvg: 350
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .stress, context: context)

        XCTAssertNotNil(result)
        XCTAssertLessThanOrEqual(result!.level, .poor)
        XCTAssertTrue(result!.summary.contains("静息心率显著升高") || result!.summary.contains("压力"))
    }

    func test_stressState_stableMetrics_returnsNormalOrBetter() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 7.0,
            rhrAvg: 60.0,       // Same as baseline
            heartRateAvg: 70.0,
            stepsAvg: 8000,
            activeEnergyAvg: 400
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .stress, context: context)

        XCTAssertNotNil(result)
        XCTAssertGreaterThanOrEqual(result!.level, .normal)
    }

    // MARK: - Activity State Tests

    func test_activityState_majorStepDecline_returnsPoorOrWorse() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 7.0,
            rhrAvg: 62.0,
            heartRateAvg: 72.0,
            stepsAvg: 3000,     // -62.5% from baseline of 8000
            activeEnergyAvg: 200
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .activity, context: context)

        XCTAssertNotNil(result)
        XCTAssertLessThanOrEqual(result!.level, .poor)
        XCTAssertTrue(result!.summary.contains("活动量大幅下降"))
    }

    func test_activityState_healthyLevel_returnsGoodOrBetter() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 7.0,
            rhrAvg: 60.0,
            heartRateAvg: 70.0,
            stepsAvg: 11000,    // Above 10k recommended
            activeEnergyAvg: 500
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let result = ruleEngine.evaluate(type: .activity, context: context)

        XCTAssertNotNil(result)
        XCTAssertGreaterThanOrEqual(result!.level, .good)
    }

    // MARK: - Evaluate All

    func test_evaluateAll_returnsAllFourStateTypes() {
        let recentMetrics = createRecentMetrics(
            sleepAvg: 7.0,
            rhrAvg: 60.0,
            heartRateAvg: 70.0,
            stepsAvg: 8000,
            activeEnergyAvg: 400
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile
        )

        let results = ruleEngine.evaluateAll(context: context)

        XCTAssertEqual(results.count, 4)
        let types = Set(results.map(\.type))
        XCTAssertTrue(types.contains(.recovery))
        XCTAssertTrue(types.contains(.energy))
        XCTAssertTrue(types.contains(.stress))
        XCTAssertTrue(types.contains(.activity))

        // All should have valid summaries
        for result in results {
            XCTAssertFalse(result.summary.isEmpty)
            XCTAssertTrue((1...5).contains(result.level.rawValue))
        }
    }

    // MARK: - Trend Detection

    func test_trendDetection_previousStateComparison() {
        let previousState = BodyState(
            type: .recovery,
            level: .good,
            summary: "Previous good",
            date: Date().daysAgo(1)
        )

        let recentMetrics = createRecentMetrics(
            sleepAvg: 5.0,      // Degraded sleep
            rhrAvg: 68.0,       // Elevated RHR
            heartRateAvg: 75.0,
            stepsAvg: 6000,
            activeEnergyAvg: 300
        )

        let context = RuleEvaluationContext(
            metrics: recentMetrics,
            baseline: baselineMetrics,
            profile: testProfile,
            previousStates: [previousState]
        )

        let result = ruleEngine.evaluate(type: .recovery, context: context)

        XCTAssertNotNil(result)
        // Trend should be declining since previous was good and current is worse
        XCTAssertEqual(result!.trend, .declining)
    }

    // MARK: - Empty Data Handling

    func test_evaluateAll_withEmptyMetrics_returnsStatesWithDataNotAvailable() {
        let context = RuleEvaluationContext(
            metrics: [:],
            baseline: [:],
            profile: testProfile
        )

        let results = ruleEngine.evaluateAll(context: context)

        XCTAssertEqual(results.count, 4)
        // States should default to normal when no data
        for result in results {
            // Level should be reasonable even without data
            XCTAssertTrue((1...5).contains(result.level.rawValue))
            XCTAssertFalse(result.summary.isEmpty)
        }
    }

    // MARK: - Helpers

    private func createBaselineMetrics() -> [HealthMetricType: [HealthMetric]] {
        var baseline: [HealthMetricType: [HealthMetric]] = [:]

        // 30 days of baseline data
        let types: [(HealthMetricType, Double)] = [
            (.sleep, 7.0),
            (.restingHeartRate, 60.0),
            (.heartRate, 70.0),
            (.steps, 8000),
            (.activeEnergy, 400),
            (.bloodOxygen, 98.0)
        ]

        for (type, baseValue) in types {
            var metrics: [HealthMetric] = []
            for dayOffset in 0..<30 {
                let date = Date().daysAgo(dayOffset + 7) // 7-36 days ago (baseline)
                // Add small random variation
                let variation = Double.random(in: -0.05...0.05) * baseValue
                metrics.append(HealthMetric(
                    type: type,
                    value: baseValue + variation,
                    date: date,
                    source: .healthKit
                ))
            }
            baseline[type] = metrics
        }

        return baseline
    }

    private func createRecentMetrics(
        sleepAvg: Double,
        rhrAvg: Double,
        heartRateAvg: Double,
        stepsAvg: Double,
        activeEnergyAvg: Double
    ) -> [HealthMetricType: [HealthMetric]] {
        var metrics: [HealthMetricType: [HealthMetric]] = [:]

        let values: [(HealthMetricType, Double)] = [
            (.sleep, sleepAvg),
            (.restingHeartRate, rhrAvg),
            (.heartRate, heartRateAvg),
            (.steps, stepsAvg),
            (.activeEnergy, activeEnergyAvg)
        ]

        for (type, value) in values {
            var metricList: [HealthMetric] = []
            for dayOffset in 0..<7 {
                let date = Date().daysAgo(dayOffset)
                let variation = value > 0 ? Double.random(in: -0.03...0.03) * value : 0
                metricList.append(HealthMetric(
                    type: type,
                    value: value + variation,
                    date: date,
                    source: .healthKit
                ))
            }
            metrics[type] = metricList
        }

        return metrics
    }
}
