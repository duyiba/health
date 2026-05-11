import SwiftUI

struct BodyStateCard: View {
    let state: BodyState

    var body: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            // Header
            HStack {
                Image(systemName: state.type.iconName)
                    .font(.subheadline)
                    .foregroundColor(bodyStateColor(for: state.level))

                Text(state.type.displayName)
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textSecondary)

                Spacer()

                TrendBadge(trend: state.trend)
            }

            // State level indicator
            HStack(alignment: .bottom, spacing: 4) {
                Text(state.level.displayName)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(bodyStateColor(for: state.level))

                Spacer()

                // Level dots
                HStack(spacing: 3) {
                    ForEach(1...5, id: \.self) { index in
                        Circle()
                            .fill(index <= state.level.rawValue
                                  ? bodyStateColor(for: state.level)
                                  : HealthColor.divider)
                            .frame(width: 6, height: 6)
                    }
                }
            }

            // Summary text
            Text(state.summary)
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textSecondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(HealthSpacing.md)
        .frame(height: 160)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HealthColor.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: HealthRadius.lg)
                .stroke(bodyStateColor(for: state.level).opacity(0.3), lineWidth: 1)
        )
    }
}

struct TrendBadge: View {
    let trend: TrendDirection

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: trend.symbolName)
                .font(.system(size: 10))
            Text(trend.displayName)
                .font(.system(size: 10))
        }
        .foregroundColor(trendColor(for: trend))
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(trendColor(for: trend).opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

#Preview {
    HStack {
        BodyStateCard(state: BodyState(
            type: .recovery,
            level: .good,
            summary: "您的恢复状态良好。睡眠时长保持充足，静息心率稳定。",
            contributingFactors: ["睡眠时长充足", "静息心率稳定"],
            trend: .stable
        ))
        BodyStateCard(state: BodyState(
            type: .stress,
            level: .poor,
            summary: "您的压力状态偏低。静息心率略高于基线，睡眠时间波动较大。",
            contributingFactors: ["静息心率偏高", "睡眠不规律"],
            trend: .declining
        ))
    }
    .padding()
}
