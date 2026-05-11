import Foundation

// MARK: - Rule Evaluation Context

/// All data a rule needs to evaluate body state
struct RuleEvaluationContext {
    let metrics: [HealthMetricType: [HealthMetric]]
    let baseline: [HealthMetricType: [HealthMetric]]
    let profile: UserProfile
    let previousStates: [BodyState]

    init(
        metrics: [HealthMetricType: [HealthMetric]],
        baseline: [HealthMetricType: [HealthMetric]],
        profile: UserProfile,
        previousStates: [BodyState] = []
    ) {
        self.metrics = metrics
        self.baseline = baseline
        self.profile = profile
        self.previousStates = previousStates
    }

    /// Get recent metrics for a type within last N days
    func recentMetrics(for type: HealthMetricType, days: Int = 7) -> [HealthMetric] {
        let cutoff = Date().daysAgo(days)
        return metrics[type]?.filter { $0.date >= cutoff } ?? []
    }

    /// Get baseline metrics for a type
    func baselineMetrics(for type: HealthMetricType) -> [HealthMetric] {
        baseline[type] ?? []
    }

    /// Average of recent metrics for a type
    func recentAverage(for type: HealthMetricType, days: Int = 7) -> Double? {
        let recent = recentMetrics(for: type, days: days)
        guard recent.isNotEmpty else { return nil }
        return recent.map(\.value).mean
    }

    /// Baseline average for a type
    func baselineAverage(for type: HealthMetricType) -> Double? {
        let b = baselineMetrics(for: type)
        guard b.isNotEmpty else { return nil }
        return b.map(\.value).mean
    }

    /// Percentage change from baseline
    func changeFromBaseline(for type: HealthMetricType) -> Double? {
        guard let recent = recentAverage(for: type),
              let baseline = baselineAverage(for: type),
              baseline != 0 else { return nil }
        return ((recent - baseline) / abs(baseline)) * 100
    }

    /// Previous state for a body state type
    func previousState(for type: BodyStateType) -> BodyState? {
        previousStates.first { $0.type == type }
    }
}

// MARK: - Rule Evaluation Result

struct RuleEvaluationResult {
    let level: StateLevel
    let summary: String
    let contributingFactors: [String]
    let trend: TrendDirection

    static func excelent(_ summary: String, factors: [String] = [], trend: TrendDirection = .stable) -> RuleEvaluationResult {
        RuleEvaluationResult(level: .excellent, summary: summary, contributingFactors: factors, trend: trend)
    }

    static func good(_ summary: String, factors: [String] = [], trend: TrendDirection = .stable) -> RuleEvaluationResult {
        RuleEvaluationResult(level: .good, summary: summary, contributingFactors: factors, trend: trend)
    }

    static func normal(_ summary: String, factors: [String] = [], trend: TrendDirection = .stable) -> RuleEvaluationResult {
        RuleEvaluationResult(level: .normal, summary: summary, contributingFactors: factors, trend: trend)
    }

    static func poor(_ summary: String, factors: [String] = [], trend: TrendDirection = .stable) -> RuleEvaluationResult {
        RuleEvaluationResult(level: .poor, summary: summary, contributingFactors: factors, trend: trend)
    }

    static func critical(_ summary: String, factors: [String] = [], trend: TrendDirection = .stable) -> RuleEvaluationResult {
        RuleEvaluationResult(level: .critical, summary: summary, contributingFactors: factors, trend: trend)
    }
}

// MARK: - Rule Engine

final class RuleEngine: RuleEngineProtocol {
    private var rules: [BodyStateType: [any HealthRule]] = [:]

    init() {
        registerDefaultRules()
    }

    func register(_ rule: any HealthRule) {
        // Rules are grouped by the state type they evaluate
        // We determine which state type based on the rule class
        if rule is RecoveryStateRule {
            rules[.recovery, default: []].append(rule)
        } else if rule is EnergyStateRule {
            rules[.energy, default: []].append(rule)
        } else if rule is StressStateRule {
            rules[.stress, default: []].append(rule)
        } else if rule is ActivityStateRule {
            rules[.activity, default: []].append(rule)
        }
    }

    private func registerDefaultRules() {
        register(RecoveryStateRule())
        register(EnergyStateRule())
        register(StressStateRule())
        register(ActivityStateRule())
    }

    func evaluateAll(context: RuleEvaluationContext) -> [BodyState] {
        var results: [BodyState] = []

        let stateTypes: [BodyStateType] = [.recovery, .energy, .stress, .activity]

        for type in stateTypes {
            if let state = evaluate(type: type, context: context) {
                results.append(state)
            }
        }

        return results
    }

    /// Evaluates body state of a given type.
    ///
    /// Strategy: Aggregates results from all registered rules for this state type,
    /// weighted by rule priority. The highest-priority rule's output dominates,
    /// but lower-priority rules can influence contributing factors.
    func evaluate(type: BodyStateType, context: RuleEvaluationContext) -> BodyState? {
        guard let rulesForType = rules[type], rulesForType.isNotEmpty else {
            return nil
        }

        let sortedRules = rulesForType.sorted { $0.priority > $1.priority }
        var allFactors: [String] = []
        var primaryResult: RuleEvaluationResult?

        for (index, rule) in sortedRules.enumerated() {
            let result = rule.evaluate(context: context)
            if index == 0 {
                primaryResult = result
            }
            allFactors.append(contentsOf: result.contributingFactors)
        }

        guard let primary = primaryResult else { return nil }

        return BodyState(
            type: type,
            level: primary.level,
            summary: primary.summary,
            date: Date(),
            contributingFactors: Array(allFactors.prefix(5)),
            trend: primary.trend
        )
    }
}
