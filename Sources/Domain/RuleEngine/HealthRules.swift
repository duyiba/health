import Foundation

// MARK: - Recovery State Rule

/// Evaluates body recovery state based on sleep, resting heart rate, and activity balance.
///
/// Key signals:
/// - Sleep duration trend (most heavily weighted)
/// - Resting heart rate trend (elevated RHR → poor recovery)
/// - Activity intensity balance
struct RecoveryStateRule: HealthRule {
    let identifier = "recovery_state_rule"
    let name = "恢复状态分析"
    let description = "基于睡眠趋势、静息心率和活动平衡评估身体恢复状态"
    let priority = 100

    func evaluate(context: RuleEvaluationContext) -> RuleEvaluationResult {
        var factors: [String] = []
        var score: Double = 3.0 // Start at normal

        // Factor 1: Sleep duration trend (weight: 40%)
        if let sleepRecent = context.recentAverage(for: .sleep, days: 7),
           let sleepBaseline = context.baselineAverage(for: .sleep) {
            let sleepChange = sleepRecent.percentageChange(from: sleepBaseline)

            if sleepChange < -15 {
                score -= 1.2
                factors.append("近7天睡眠时长显著下降（比基线低 \(abs(sleepChange).formattedDecimal0)%）")
            } else if sleepChange < -5 {
                score -= 0.5
                factors.append("近7天睡眠时长略有下降")
            } else if sleepChange > 5 {
                score += 0.5
                factors.append("睡眠时长保持良好")
            }

            // Check sleep consistency (standard deviation of sleep duration)
            let sleepMetrics = context.recentMetrics(for: .sleep, days: 7)
            if sleepMetrics.count >= 5 {
                let stdDev = sleepMetrics.map(\.value).standardDeviation
                if stdDev > 1.5 { // High variability in sleep
                    score -= 0.5
                    factors.append("睡眠时间不规律")
                }
            }
        } else {
            factors.append("暂无足够睡眠数据")
        }

        // Factor 2: Resting heart rate trend (weight: 35%)
        if let rhrRecent = context.recentAverage(for: .restingHeartRate, days: 7),
           let rhrBaseline = context.baselineAverage(for: .restingHeartRate) {
            let rhrChange = rhrRecent.percentageChange(from: rhrBaseline)

            if rhrChange > 8 {
                score -= 1.0
                factors.append("静息心率明显升高（比基线高 \(rhrChange.formattedDecimal0)%），可能身体正在恢复中")
            } else if rhrChange > 3 {
                score -= 0.4
                factors.append("静息心率略高于基线")
            } else if rhrChange < -3 {
                score += 0.3
                factors.append("静息心率稳定偏低，心血管效率良好")
            }
        }

        // Factor 3: Activity balance (weight: 25%)
        if let activityRecent = context.recentAverage(for: .activeEnergy, days: 7),
           let activityBaseline = context.baselineAverage(for: .activeEnergy) {
            let activityChange = activityRecent.percentageChange(from: activityBaseline)

            // Both too much increase and too much decrease can affect recovery
            if activityChange > 30 {
                score -= 0.4
                factors.append("活动量大幅增加，注意充分恢复")
            } else if activityChange < -40 {
                score -= 0.3
                factors.append("活动量显著减少")
            }
        }

        return buildResult(score: score, factors: factors, context: context, type: .recovery)
    }
}

// MARK: - Energy State Rule

/// Evaluates energy level based on sleep quality, activity patterns, and consistency.
struct EnergyStateRule: HealthRule {
    let identifier = "energy_state_rule"
    let name = "精力状态分析"
    let description = "基于睡眠质量、活动规律和心率变异性评估精力水平"
    let priority = 100

    func evaluate(context: RuleEvaluationContext) -> RuleEvaluationResult {
        var factors: [String] = []
        var score: Double = 3.0

        // Factor 1: Sleep adequacy (weight: 40%)
        if let sleepRecent = context.recentAverage(for: .sleep, days: 7) {
            if sleepRecent >= 7.5 {
                score += 0.6
                factors.append("睡眠时长充足")
            } else if sleepRecent >= 6.5 {
                // Close to recommended - neutral
            } else if sleepRecent >= 5.5 {
                score -= 0.6
                factors.append("睡眠时长不足（\(sleepRecent.formattedDecimal1)小时），可能影响日间精力")
            } else {
                score -= 1.2
                factors.append("睡眠严重不足（\(sleepRecent.formattedDecimal1)小时）")
            }
        }

        // Factor 2: Activity consistency (weight: 30%)
        let steps = context.recentMetrics(for: .steps, days: 7)
        if steps.count >= 5 {
            let stepsByDay = Dictionary(grouping: steps) { $0.date.startOfDay }
            let activeDays = stepsByDay.filter { day, daySteps in
                daySteps.map(\.value).reduce(0, +) >= 5000
            }.count

            if activeDays >= 6 {
                score += 0.4
                factors.append("保持了规律的活动习惯")
            } else if activeDays <= 2 {
                score -= 0.5
                factors.append("活动天数较少，适度运动有助提升精力")
            }
        }

        // Factor 3: Morning heart rate (weight: 30%)
        if let hrRecent = context.recentAverage(for: .heartRate, days: 7),
           let hrBaseline = context.baselineAverage(for: .heartRate) {
            let hrChange = hrRecent.percentageChange(from: hrBaseline)

            if hrChange > 10 {
                score -= 0.5
                factors.append("心率持续偏高")
            }
        }

        return buildResult(score: score, factors: factors, context: context, type: .energy)
    }
}

// MARK: - Stress State Rule

/// Evaluates stress level based on resting heart rate, heart rate variability (via resting HR proxy),
/// sleep disruption, and activity patterns.
struct StressStateRule: HealthRule {
    let identifier = "stress_state_rule"
    let name = "压力状态分析"
    let description = "基于静息心率、睡眠和活动模式评估身体压力水平"
    let priority = 100

    func evaluate(context: RuleEvaluationContext) -> RuleEvaluationResult {
        var factors: [String] = []
        var score: Double = 3.0

        // Factor 1: Resting heart rate elevation (weight: 40%)
        // Elevated RHR is strongly correlated with physiological stress
        if let rhrRecent = context.recentAverage(for: .restingHeartRate, days: 7),
           let rhrBaseline = context.baselineAverage(for: .restingHeartRate) {
            let rhrChange = rhrRecent.percentageChange(from: rhrBaseline)

            if rhrChange > 10 {
                score -= 1.0
                factors.append("静息心率显著升高，身体可能处于应激状态")
            } else if rhrChange > 5 {
                score -= 0.5
                factors.append("静息心率偏高，可能存在压力或恢复不足")
            } else if rhrChange < -5 {
                score += 0.3
                factors.append("静息心率稳定偏低，压力水平较低")
            }
        }

        // Factor 2: Sleep disruption pattern (weight: 35%)
        let sleepMetrics = context.recentMetrics(for: .sleep, days: 7)
        if sleepMetrics.count >= 5 {
            let values = sleepMetrics.map(\.value)
            let stdDev = values.standardDeviation
            let avg = values.mean

            // High sleep variability often indicates stress
            if stdDev > 2.0 {
                score -= 0.7
                factors.append("睡眠时间波动大，可能存在压力或作息紊乱")
            } else if stdDev > 1.0 {
                score -= 0.3
            }

            if avg < 6.0 {
                score -= 0.4
                factors.append("持续睡眠不足，影响压力调节能力")
            }
        }

        // Factor 3: Resting heart rate trend over recent days (weight: 25%)
        let rhrMetrics = context.recentMetrics(for: .restingHeartRate, days: 7)
        if rhrMetrics.count >= 4 {
            let trend = rhrMetrics.trendDescription
            if trend == .improving {
                score -= 0.5
                factors.append("静息心率呈上升趋势，可能压力正在累积")
            } else if trend == .declining {
                score += 0.3
                factors.append("静息心率呈下降趋势，压力可能在缓解")
            }
        }

        return buildResult(score: score, factors: factors, context: context, type: .stress)
    }
}

// MARK: - Activity State Rule

/// Evaluates activity level based on steps, active energy, and activity consistency.
struct ActivityStateRule: HealthRule {
    let identifier = "activity_state_rule"
    let name = "活动状态分析"
    let description = "基于步数、活动能量和运动规律评估活动水平"
    let priority = 100

    func evaluate(context: RuleEvaluationContext) -> RuleEvaluationResult {
        var factors: [String] = []
        var score: Double = 3.0

        // Factor 1: Steps compared to baseline (weight: 35%)
        if let stepsRecent = context.recentAverage(for: .steps, days: 7),
           let stepsBaseline = context.baselineAverage(for: .steps) {
            let stepsChange = stepsRecent.percentageChange(from: stepsBaseline)

            if stepsChange < -30 {
                score -= 1.0
                factors.append("活动量大幅下降（比个人基线低 \(abs(stepsChange).formattedDecimal0)%）")
            } else if stepsChange < -15 {
                score -= 0.5
                factors.append("活动量有所下降")
            } else if stepsChange > 15 {
                score += 0.5
                factors.append("活动量增加，保持活跃")
            }
        }

        // Factor 2: Steps absolute level (weight: 35%)
        if let stepsAvg = context.recentAverage(for: .steps, days: 7) {
            if stepsAvg >= 10000 {
                score += 0.8
                factors.append("日均步数达到推荐水平")
            } else if stepsAvg >= 7500 {
                score += 0.3
                factors.append("活动量接近推荐水平")
            } else if stepsAvg >= 5000 {
                // Normal - neutral
            } else if stepsAvg >= 3000 {
                score -= 0.4
                factors.append("活动量偏低，建议适当增加日常步行")
            } else {
                score -= 0.8
                factors.append("活动量严重不足，长时间静坐可能影响健康")
            }
        }

        // Factor 3: Activity consistency (weight: 30%)
        let steps = context.recentMetrics(for: .steps, days: 7)
        if steps.count >= 5 {
            let stepsByDay = Dictionary(grouping: steps) { $0.date.startOfDay }
            let dailySteps = stepsByDay.map { $0.value.map(\.value).reduce(0, +) }

            if dailySteps.count >= 5 {
                let stdDev = dailySteps.standardDeviation
                let avg = dailySteps.mean

                if avg > 0 && (stdDev / avg) > 0.8 {
                    score -= 0.3
                    factors.append("活动量波动较大，保持规律运动更有益")
                }
            }
        }

        // Factor 4: Recent trend (weight: bonus/penalty)
        let recentSteps = context.recentMetrics(for: .steps, days: 7)
        if recentSteps.count >= 5 {
            let trend = recentSteps.trendDescription
            if trend == .declining {
                score -= 0.3
                factors.append("活动量呈持续下降趋势")
            }
        }

        return buildResult(score: score, factors: factors, context: context, type: .activity)
    }
}

// MARK: - Result Builder Helper

private extension HealthRule {
    /// Maps a numeric score to StateLevel and determines trend
    func buildResult(
        score: Double,
        factors: [String],
        context: RuleEvaluationContext,
        type: BodyStateType
    ) -> RuleEvaluationResult {
        let clampedScore = max(1.0, min(5.0, score))
        let level: StateLevel

        switch clampedScore {
        case 4.5...5.0: level = .excellent
        case 3.5..<4.5: level = .good
        case 2.5..<3.5: level = .normal
        case 1.5..<2.5: level = .poor
        default: level = .critical
        }

        // Determine trend by comparing with previous state
        let trend: TrendDirection
        if let previous = context.previousState(for: type) {
            if level.rawValue > previous.level.rawValue {
                trend = .improving
            } else if level.rawValue < previous.level.rawValue {
                trend = .declining
            } else {
                trend = .stable
            }
        } else {
            trend = .stable
        }

        // Build natural language summary
        let summary = buildSummary(level: level, type: type, factors: factors, trend: trend)

        return RuleEvaluationResult(
            level: level,
            summary: summary,
            contributingFactors: factors.isNotEmpty ? factors : ["数据正常，未检测到明显变化"],
            trend: trend
        )
    }

    func buildSummary(level: StateLevel, type: BodyStateType, factors: [String], trend: TrendDirection) -> String {
        let trendText: String
        switch trend {
        case .improving: trendText = "趋势：正在改善。"
        case .stable: trendText = "趋势：保持稳定。"
        case .declining: trendText = "趋势：有所下降。"
        }

        let prefix: String
        switch level {
        case .excellent:
            prefix = "您的\(type.displayName)极佳。"
        case .good:
            prefix = "您的\(type.displayName)良好。"
        case .normal:
            prefix = "您的\(type.displayName)处于正常范围。"
        case .poor:
            prefix = "您的\(type.displayName)偏低。"
        case .critical:
            prefix = "您的\(type.displayName)需要关注。"
        }

        let keyFactor = factors.first.map { "主要发现：\($0)" } ?? "未检测到明显异常。"
        return "\(prefix) \(keyFactor) \(trendText)"
    }
}
