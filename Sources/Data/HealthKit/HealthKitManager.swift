import Foundation
import HealthKit

/// Manages HealthKit authorization, data fetching, and type mapping
final class HealthKitManager: HealthKitProvider, ObservableObject {
    static let shared = HealthKitManager()

    private let store = HKHealthStore()

    @Published var authorizationStatus: HealthKitAuthStatus = .notDetermined

    private init() {
        updateAuthStatus()
    }

    // MARK: - Type Mapping

    private func hkType(for metricType: HealthMetricType) -> HKObjectType? {
        switch metricType {
        case .steps:
            return HKObjectType.quantityType(forIdentifier: .stepCount)
        case .heartRate:
            return HKObjectType.quantityType(forIdentifier: .heartRate)
        case .restingHeartRate:
            return HKObjectType.quantityType(forIdentifier: .restingHeartRate)
        case .sleep:
            return HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        case .bloodOxygen:
            return HKObjectType.quantityType(forIdentifier: .oxygenSaturation)
        case .weight:
            return HKObjectType.quantityType(forIdentifier: .bodyMass)
        case .activeEnergy:
            return HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
        case .bloodPressureSystolic:
            return HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic)
        case .bloodPressureDiastolic:
            return HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic)
        case .bloodGlucose:
            return HKObjectType.quantityType(forIdentifier: .bloodGlucose)
        }
    }

    func hkUnit(for metricType: HealthMetricType) -> HKUnit {
        switch metricType {
        case .steps: return .count()
        case .heartRate: return HKUnit(from: "count/min")
        case .restingHeartRate: return HKUnit(from: "count/min")
        case .sleep: return .hour()
        case .bloodOxygen: return .percent()
        case .weight: return .gramUnit(with: .kilo)
        case .activeEnergy: return .kilocalorie()
        case .bloodPressureSystolic: return HKUnit.millimeterOfMercury()
        case .bloodPressureDiastolic: return HKUnit.millimeterOfMercury()
        case .bloodGlucose: return HKUnit(from: "mmol/L")
        }
    }

    // MARK: - Authorization

    private var allReadTypes: Set<HKObjectType> {
        Set(HealthMetricType.allCases.compactMap { hkType(for: $0) })
    }

    private func updateAuthStatus() {
        let readTypes = allReadTypes
        let unauthorized = readTypes.filter { store.authorizationStatus(for: $0) == .sharingDenied }

        if unauthorized.isEmpty && readTypes.allSatisfy({ store.authorizationStatus(for: $0) == .sharingAuthorized }) {
            authorizationStatus = .authorized(partial: false)
        } else if unauthorized.count == readTypes.count {
            authorizationStatus = .denied
        } else if !readTypes.isEmpty && unauthorized.count < readTypes.count {
            authorizationStatus = .authorized(partial: unauthorized.isNotEmpty)
        } else {
            authorizationStatus = .notDetermined
        }
    }

    func requestAuthorization() async throws -> Bool {
        let readTypes = allReadTypes

        guard HKHealthStore.isHealthDataAvailable() else {
            authorizationStatus = .denied
            return false
        }

        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            updateAuthStatus()

            if case .authorized = authorizationStatus {
                return true
            }
            return false
        } catch {
            authorizationStatus = .denied
            throw error
        }
    }

    // MARK: - Fetch Metrics

    func fetchMetrics(
        types: [HealthMetricType],
        from start: Date,
        to end: Date
    ) async throws -> [HealthMetric] {
        var allMetrics: [HealthMetric] = []

        try await withThrowingTaskGroup(of: [HealthMetric].self) { group in
            for type in types {
                group.addTask {
                    try await self.fetchSingleMetric(type: type, from: start, to: end)
                }
            }

            for try await metrics in group {
                allMetrics.append(contentsOf: metrics)
            }
        }

        return allMetrics.sorted { $0.date > $1.date }
    }

    private func fetchSingleMetric(type: HealthMetricType, from start: Date, to end: Date) async throws -> [HealthMetric] {
        guard let hkObjectType = hkType(for: type) else { return [] }

        if type == .sleep {
            return try await fetchSleepData(from: start, to: end)
        }

        guard let quantityType = hkObjectType as? HKQuantityType else { return [] }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictEndDate)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: quantityType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                let metrics = (samples as? [HKQuantitySample])?.map { sample -> HealthMetric in
                    let unit = self.hkUnit(for: type)
                    let value = sample.quantity.doubleValue(for: unit)

                    return HealthMetric(
                        type: type,
                        value: value,
                        unit: type.unit,
                        date: sample.endDate,
                        source: .healthKit,
                        metadata: [
                            "source_name": sample.sourceRevision.source.name,
                            "source_bundle": sample.sourceRevision.source.bundleIdentifier
                        ]
                    )
                } ?? []

                continuation.resume(returning: metrics)
            }
            self.store.execute(query)
        }
    }

    private func fetchSleepData(from start: Date, to end: Date) async throws -> [HealthMetric] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictEndDate)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                let sleepSamples = samples as? [HKCategorySample] ?? []

                // Group sleep samples by night and calculate total sleep duration
                let calendar = Calendar.current
                let groupedByNight = Dictionary(grouping: sleepSamples) { sample -> Date in
                    // Assign to the day the sleep started
                    calendar.startOfDay(for: sample.startDate)
                }

                let metrics: [HealthMetric] = groupedByNight.compactMap { night, samples -> HealthMetric? in
                    let totalSeconds = samples.reduce(0.0) { total, sample in
                        let duration = sample.endDate.timeIntervalSince(sample.startDate)
                        // Only count in-bed and asleep values
                        if sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue {
                            return total + duration
                        }
                        return total
                    }

                    guard totalSeconds > 0 else { return nil }
                    let hours = totalSeconds / 3600.0

                    return HealthMetric(
                        type: .sleep,
                        value: hours,
                        unit: "小时",
                        date: night,
                        source: .healthKit
                    )
                }

                continuation.resume(returning: metrics)
            }
            self.store.execute(query)
        }
    }

    // MARK: - Background Delivery

    @MainActor
    func enableBackgroundDelivery(for types: [HealthMetricType]) async throws {
        for type in types {
            guard let hkType = hkType(for: type) else { continue }

            try await store.enableBackgroundDelivery(for: hkType, frequency: .immediate)
        }
    }
}
