import XCTest
@testable import HealthArchive

final class TrendAnalysisTests: XCTestCase {

    // MARK: - Linear Regression

    func test_linearRegression_positiveSlope_returnsIncreasingTrend() {
        // Given: values that are clearly increasing
        let metrics = createMetrics(values: [5.0, 5.5, 6.0, 6.5, 7.0, 7.5, 8.0])

        // When
        let regression = metrics.linearRegression()

        // Then
        XCTAssertNotNil(regression)
        XCTAssertGreaterThan(regression!.slope, 0.3) // Should have positive slope
        XCTAssertEqual(metrics.trendDescription, .improving)
    }

    func test_linearRegression_negativeSlope_returnsDecreasingTrend() {
        // Given: values that are clearly decreasing
        let metrics = createMetrics(values: [8.0, 7.5, 7.0, 6.5, 6.0, 5.5, 5.0])

        // When
        let regression = metrics.linearRegression()

        // Then
        XCTAssertNotNil(regression)
        XCTAssertLessThan(regression!.slope, -0.3)
        XCTAssertEqual(metrics.trendDescription, .declining)
    }

    func test_linearRegression_flatValues_returnsStableTrend() {
        // Given: values that are stable with small noise
        let metrics = createMetrics(values: [7.0, 7.1, 6.9, 7.0, 7.05, 6.95, 7.0])

        // When
        let trend = metrics.trendDescription

        // Then
        XCTAssertEqual(trend, .stable)
    }

    func test_linearRegression_singlePoint_returnsNil() {
        let metric = HealthMetric(type: .sleep, value: 7.0, date: Date())
        let regression = [metric].linearRegression()

        XCTAssertNil(regression)
    }

    // MARK: - Statistics

    func test_statistics_mean() {
        let values: [Double] = [2.0, 4.0, 6.0, 8.0, 10.0]
        XCTAssertEqual(values.mean, 6.0, accuracy: 0.001)
    }

    func test_statistics_median_odd() {
        let values: [Double] = [1.0, 3.0, 2.0, 5.0, 4.0]
        XCTAssertEqual(values.median, 3.0, accuracy: 0.001)
    }

    func test_statistics_median_even() {
        let values: [Double] = [1.0, 4.0, 2.0, 3.0]
        XCTAssertEqual(values.median, 2.5, accuracy: 0.001)
    }

    func test_statistics_standardDeviation() {
        let values: [Double] = [2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0]
        let stdDev = values.standardDeviation
        XCTAssertEqual(stdDev, 2.0, accuracy: 0.1)
    }

    func test_statistics_emptyArray() {
        let values: [Double] = []
        XCTAssertEqual(values.mean, 0)
        XCTAssertEqual(values.median, 0)
        XCTAssertEqual(values.standardDeviation, 0)
    }

    // MARK: - Percentage Change

    func test_percentageChange_increase() {
        let change = 120.0.percentageChange(from: 100.0)
        XCTAssertEqual(change, 20.0, accuracy: 0.01)
    }

    func test_percentageChange_decrease() {
        let change = 80.0.percentageChange(from: 100.0)
        XCTAssertEqual(change, -20.0, accuracy: 0.01)
    }

    func test_percentageChange_zeroBaseline() {
        let change = 50.0.percentageChange(from: 0.0)
        XCTAssertEqual(change, 0.0)
    }

    // MARK: - Date Extensions

    func test_daysAgo() {
        let now = Date()
        let threeDaysAgo = now.daysAgo(3)
        let diff = Calendar.current.dateComponents([.day], from: threeDaysAgo, to: now).day
        XCTAssertEqual(diff, 3)
    }

    func test_startOfDay() {
        let now = Date()
        let start = now.startOfDay
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: start)
        XCTAssertEqual(components.hour, 0)
        XCTAssertEqual(components.minute, 0)
        XCTAssertEqual(components.second, 0)
    }

    // MARK: - HealthMetricType

    func test_allMetricTypes_haveDisplayName() {
        for type in HealthMetricType.allCases {
            XCTAssertFalse(type.displayName.isEmpty)
            XCTAssertFalse(type.unit.isEmpty)
            XCTAssertFalse(type.iconName.isEmpty)
        }
    }

    func test_metricTypeCategory_assignment() {
        XCTAssertEqual(HealthMetricType.steps.category, .activity)
        XCTAssertEqual(HealthMetricType.restingHeartRate.category, .cardiovascular)
        XCTAssertEqual(HealthMetricType.sleep.category, .sleep)
        XCTAssertEqual(HealthMetricType.bloodOxygen.category, .respiratory)
        XCTAssertEqual(HealthMetricType.weight.category, .body)
        XCTAssertEqual(HealthMetricType.bloodGlucose.category, .metabolic)
    }

    // MARK: - BodyStateType

    func test_allBodyStateTypes_haveDisplayInfo() {
        for type in BodyStateType.allCases {
            XCTAssertFalse(type.displayName.isEmpty)
            XCTAssertFalse(type.iconName.isEmpty)
        }
    }

    func test_stateLevelOrdering() {
        XCTAssertLessThan(StateLevel.critical, StateLevel.poor)
        XCTAssertLessThan(StateLevel.poor, StateLevel.normal)
        XCTAssertLessThan(StateLevel.normal, StateLevel.good)
        XCTAssertLessThan(StateLevel.good, StateLevel.excellent)
    }

    // MARK: - Anomaly Detection

    func test_anomalyDetection_significantDeviation() {
        let metrics = createMetrics(values: [7.0, 7.0, 7.0, 7.0, 7.0, 7.0, 12.0]) // Last is outlier
        let values = metrics.map(\.value)
        let avg = values.mean
        let stdDev = values.standardDeviation

        // 12.0 should be > 2 std deviations from mean of ~7.7
        let lastValue = values.last!
        let deviation = abs(lastValue - avg)

        XCTAssertGreaterThan(deviation, 2 * stdDev)
    }

    // MARK: - Helpers

    private func createMetrics(values: [Double]) -> [HealthMetric] {
        values.enumerated().map { index, value in
            HealthMetric(
                type: .sleep,
                value: value,
                date: Date().daysAgo(values.count - 1 - index),
                source: .healthKit
            )
        }
    }
}
