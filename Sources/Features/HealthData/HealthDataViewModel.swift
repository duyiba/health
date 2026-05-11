import SwiftUI
import Observation

@Observable
final class HealthDataViewModel {
    var isAuthorized = false
    var needsAuthorization = false
    var isSyncing = false
    var lastSyncDate: Date?
    var latestMetrics: [HealthMetricType: HealthMetric] = [:]

    private let healthKit: any HealthKitProvider
    private let syncService: HealthKitSyncService
    private let metricRepository: any HealthMetricRepository

    init(
        healthKit: any HealthKitProvider = HealthKitManager.shared,
        syncService: HealthKitSyncService = HealthKitSyncService(),
        metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl()
    ) {
        self.healthKit = healthKit
        self.syncService = syncService
        self.metricRepository = metricRepository

        self.lastSyncDate = UserDefaults.standard.object(forKey: "sync.last_sync_date") as? Date
    }

    func checkAuthorization() async {
        let status = await healthKit.authorizationStatus

        switch status {
        case .authorized:
            isAuthorized = true
            needsAuthorization = false
            await loadLatestMetrics()
        case .denied:
            isAuthorized = false
            needsAuthorization = false
        case .notDetermined:
            isAuthorized = false
            needsAuthorization = true
        }
    }

    func requestAuthorization() async {
        do {
            let granted = try await healthKit.requestAuthorization()
            isAuthorized = granted
            needsAuthorization = !granted
            if granted {
                await loadLatestMetrics()
            }
        } catch {
            isAuthorized = false
        }
    }

    func refresh() async {
        isSyncing = true
        defer { isSyncing = false }

        do {
            try await syncService.syncAll()
            lastSyncDate = Date()
            await loadLatestMetrics()
        } catch {
            // Handle error silently
        }
    }

    func isMetricAvailable(_ type: HealthMetricType) -> Bool {
        latestMetrics[type] != nil
    }

    func latestValue(for type: HealthMetricType) -> String {
        guard let metric = latestMetrics[type] else { return "--" }
        return "\(metric.value.formattedDecimal1) \(metric.unit)"
    }

    private func loadLatestMetrics() async {
        for type in HealthMetricType.allCases {
            if let metric = try? await metricRepository.fetchLatest(by: type) {
                latestMetrics[type] = metric
            }
        }
    }
}
