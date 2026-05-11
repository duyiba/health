import Foundation

/// Coordinates HealthKit data syncing: fetches from HealthKit, merges with local store, triggers re-analysis
final class HealthKitSyncService: ObservableObject {
    private let healthKit: any HealthKitProvider
    private let metricRepository: any HealthMetricRepository
    private let ruleEngine: RuleEngineProtocol
    private let bodyStateRepository: any BodyStateRepository
    private let userProfile: UserProfile

    @Published var isSyncing = false
    @Published var lastSyncDate: Date?
    @Published var syncError: Error?

    init(
        healthKit: any HealthKitProvider = HealthKitManager.shared,
        metricRepository: any HealthMetricRepository = HealthMetricRepositoryImpl(),
        ruleEngine: RuleEngineProtocol = RuleEngine(),
        bodyStateRepository: any BodyStateRepository = BodyStateRepositoryImpl(),
        userProfile: UserProfile = UserProfile()
    ) {
        self.healthKit = healthKit
        self.metricRepository = metricRepository
        self.ruleEngine = ruleEngine
        self.bodyStateRepository = bodyStateRepository
        self.userProfile = userProfile

        self.lastSyncDate = UserDefaults.standard.object(forKey: "sync.last_sync_date") as? Date
    }

    /// Full sync: fetch all metrics from HealthKit and update local store
    func syncAll() async throws {
        guard !isSyncing else { return }

        await MainActor.run { isSyncing = true }

        do {
            // 1. Check authorization
            let authStatus = await healthKit.authorizationStatus
            if case .denied = authStatus {
                let granted = try await healthKit.requestAuthorization()
                if !granted {
                    throw SyncError.authorizationDenied
                }
            }

            // 2. Fetch all metric types from HealthKit (last 90 days)
            let end = Date()
            let start = end.daysAgo(90)
            let allTypes = HealthMetricType.allCases

            let hkMetrics = try await healthKit.fetchMetrics(types: allTypes, from: start, to: end)

            // 3. Merge with local store (upsert)
            try await metricRepository.batchSave(hkMetrics)

            // 4. Run body state analysis
            let analyzeUseCase = AnalyzeHealthDataUseCase(
                ruleEngine: ruleEngine,
                metricRepository: metricRepository,
                bodyStateRepository: bodyStateRepository,
                userProfile: userProfile
            )
            _ = try await analyzeUseCase.execute()

            // 5. Update sync timestamp
            await MainActor.run {
                self.lastSyncDate = Date()
                self.isSyncing = false
                self.syncError = nil
            }
            UserDefaults.standard.set(Date(), forKey: "sync.last_sync_date")

        } catch {
            await MainActor.run {
                self.syncError = error
                self.isSyncing = false
            }
            throw error
        }
    }

    /// Incremental sync for specific metric types (used for background delivery)
    func incrementalSync(types: [HealthMetricType]) async throws {
        let end = Date()
        let start = (lastSyncDate ?? end.daysAgo(1))

        let newMetrics = try await healthKit.fetchMetrics(types: types, from: start, to: end)

        guard newMetrics.isNotEmpty else { return }

        try await metricRepository.batchSave(newMetrics)

        // Re-analyze only for affected state types
        let affectedStateTypes = inferAffectedStateTypes(from: types)
        if affectedStateTypes.isNotEmpty {
            // Fetch updated context
            let recentStart = end.daysAgo(7)
            var recentMetrics: [HealthMetricType: [HealthMetric]] = [:]
            var baselineMetrics: [HealthMetricType: [HealthMetric]] = [:]

            for type in HealthMetricType.allCases {
                recentMetrics[type] = (try? await metricRepository.fetch(by: type, from: recentStart, to: end)) ?? []
                baselineMetrics[type] = (try? await metricRepository.fetchBaseline(by: type, days: 30)) ?? []
            }

            let previousStates = (try? await bodyStateRepository.fetchLatest()) ?? []

            let context = RuleEvaluationContext(
                metrics: recentMetrics,
                baseline: baselineMetrics,
                profile: userProfile,
                previousStates: previousStates
            )

            for stateType in affectedStateTypes {
                if let newState = ruleEngine.evaluate(type: stateType, context: context) {
                    try? await bodyStateRepository.save(newState)
                }
            }
        }

        await MainActor.run { lastSyncDate = Date() }
        UserDefaults.standard.set(Date(), forKey: "sync.last_sync_date")
    }

    /// Determine which body state types are affected by changes in the given metric types
    private func inferAffectedStateTypes(from metricTypes: [HealthMetricType]) -> [BodyStateType] {
        var affected: Set<BodyStateType> = []

        for metricType in metricTypes {
            switch metricType {
            case .sleep:
                affected.insert(.recovery)
                affected.insert(.energy)
                affected.insert(.stress)
            case .restingHeartRate, .heartRate:
                affected.insert(.recovery)
                affected.insert(.stress)
            case .steps, .activeEnergy:
                affected.insert(.activity)
                affected.insert(.energy)
            case .bloodOxygen:
                affected.insert(.recovery)
            default:
                break
            }
        }

        return Array(affected)
    }

    /// Whether a sync should be performed (last sync was more than 1 hour ago)
    var shouldSync: Bool {
        guard let lastSync = lastSyncDate else { return true }
        return Date().timeIntervalSince(lastSync) > 3600 // 1 hour
    }
}

enum SyncError: LocalizedError {
    case authorizationDenied
    case notAvailable

    var errorDescription: String? {
        switch self {
        case .authorizationDenied:
            return "健康数据访问权限被拒绝。请在系统设置中允许访问。"
        case .notAvailable:
            return "此设备不支持健康数据。"
        }
    }
}
