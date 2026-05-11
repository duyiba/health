import SwiftUI
import Charts

struct AnalysisView: View {
    @State private var viewModel = AnalysisViewModel()
    @State private var selectedPeriod: AnalysisPeriod = .month
    @State private var selectedMetric: HealthMetricType = .sleep

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: HealthSpacing.xl) {
                    // Period selector
                    periodSelector

                    // Metric selector
                    metricSelector

                    // Current analysis
                    if let analysis = viewModel.currentAnalysis {
                        analysisContent(analysis)
                    } else if viewModel.isLoading {
                        ProgressView("分析中...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                    } else {
                        emptyState
                    }
                }
                .padding(.horizontal, HealthSpacing.lg)
                .padding(.vertical, HealthSpacing.lg)
            }
            .background(HealthColor.background)
            .navigationTitle("趋势分析")
            .onChange(of: selectedMetric) { _, _ in
                Task { await viewModel.analyze(metric: selectedMetric, period: selectedPeriod) }
            }
            .onChange(of: selectedPeriod) { _, _ in
                Task { await viewModel.analyze(metric: selectedMetric, period: selectedPeriod) }
            }
            .task {
                await viewModel.analyze(metric: selectedMetric, period: selectedPeriod)
            }
        }
    }

    // MARK: - Period Selector

    private var periodSelector: some View {
        HStack(spacing: HealthSpacing.sm) {
            ForEach(AnalysisPeriod.allCases, id: \.self) { period in
                Button {
                    selectedPeriod = period
                } label: {
                    Text(period.rawValue)
                        .font(HealthFont.subheadline)
                        .padding(.horizontal, HealthSpacing.md)
                        .padding(.vertical, HealthSpacing.xs)
                        .background(selectedPeriod == period ? HealthColor.primary : HealthColor.secondaryBackground)
                        .foregroundColor(selectedPeriod == period ? .white : HealthColor.textSecondary)
                        .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - Metric Selector

    private var metricSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HealthSpacing.sm) {
                ForEach(HealthMetricType.allCases, id: \.self) { type in
                    Button {
                        selectedMetric = type
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: type.iconName)
                                .font(.caption)
                            Text(type.displayName)
                                .font(HealthFont.caption)
                        }
                        .padding(.horizontal, HealthSpacing.sm)
                        .padding(.vertical, HealthSpacing.xs)
                        .background(selectedMetric == type ? HealthColor.primary.opacity(0.15) : HealthColor.secondaryBackground)
                        .foregroundColor(selectedMetric == type ? HealthColor.primary : HealthColor.textSecondary)
                        .overlay(
                            RoundedRectangle(cornerRadius: HealthRadius.sm)
                                .stroke(
                                    selectedMetric == type ? HealthColor.primary : Color.clear,
                                    lineWidth: 1
                                )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))
                    }
                }
            }
        }
    }

    // MARK: - Analysis Content

    private func analysisContent(_ analysis: TrendAnalysis) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.xl) {
            // Stats summary
            statsSummary(analysis)

            // Chart
            trendChart(analysis)

            // Natural language summary
            summaryCard(analysis)

            // Anomalies
            if analysis.anomalies.isNotEmpty {
                anomaliesSection(analysis)
            }
        }
    }

    // MARK: - Stats

    private func statsSummary(_ analysis: TrendAnalysis) -> some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: HealthSpacing.md) {
            StatItem(label: "平均值", value: "\(analysis.average.formattedDecimal1)", unit: analysis.metricType.unit)
            StatItem(label: "中位数", value: "\(analysis.median.formattedDecimal1)", unit: analysis.metricType.unit)
            StatItem(label: "趋势", value: analysis.trend.displayName, unit: "")

            StatItem(label: "最低", value: "\(analysis.min.formattedDecimal1)", unit: analysis.metricType.unit)
            StatItem(label: "最高", value: "\(analysis.max.formattedDecimal1)", unit: analysis.metricType.unit)
            StatItem(label: "波动", value: "\(analysis.standardDeviation.formattedDecimal1)", unit: "")
        }
    }

    // MARK: - Chart

    private func trendChart(_ analysis: TrendAnalysis) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            Text("数据趋势")
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textPrimary)

            Chart {
                ForEach(analysis.dataPoints) { point in
                    LineMark(
                        x: .value("日期", point.date),
                        y: .value(analysis.metricType.displayName, point.value)
                    )
                    .foregroundStyle(HealthColor.primary)

                    AreaMark(
                        x: .value("日期", point.date),
                        y: .value(analysis.metricType.displayName, point.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [HealthColor.primary.opacity(0.2), HealthColor.primary.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                // Anomaly points
                ForEach(analysis.anomalies) { anomaly in
                    PointMark(
                        x: .value("日期", anomaly.date),
                        y: .value(analysis.metricType.displayName, anomaly.value)
                    )
                    .foregroundStyle(HealthColor.critical)
                    .symbolSize(30)
                }

                // Average line
                RuleMark(y: .value("均值", analysis.average))
                    .foregroundStyle(HealthColor.textTertiary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .frame(height: 200)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: max(1, analysis.dataPoints.count / 4))) { _ in
                    AxisValueLabel(format: .dateTime.month().day())
                }
            }
        }
        .padding()
        .healthCardStyle()
    }

    // MARK: - Summary

    private func summaryCard(_ analysis: TrendAnalysis) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            HStack {
                Image(systemName: "text.alignleft")
                    .foregroundColor(HealthColor.primary)
                Text("分析总结")
                    .font(HealthFont.headline)
                    .foregroundColor(HealthColor.textPrimary)
            }

            Text(analysis.summaryText)
                .font(HealthFont.body)
                .foregroundColor(HealthColor.textSecondary)
                .lineSpacing(4)

            Text("此分析基于本地健康数据，不构成医疗建议。")
                .font(HealthFont.caption2)
                .foregroundColor(HealthColor.textTertiary)
                .padding(.top, 4)
        }
        .padding()
        .healthCardStyle()
    }

    // MARK: - Anomalies

    private func anomaliesSection(_ analysis: TrendAnalysis) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            HStack {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundColor(HealthColor.normal)
                Text("异常数据点")
                    .font(HealthFont.headline)
                    .foregroundColor(HealthColor.textPrimary)
            }

            ForEach(analysis.anomalies) { anomaly in
                HStack {
                    Circle()
                        .fill(
                            anomaly.severity == .significant ? HealthColor.critical :
                            anomaly.severity == .moderate ? HealthColor.poor : HealthColor.normal
                        )
                        .frame(width: 8, height: 8)

                    Text(anomaly.date.formatted("MM-dd HH:mm"))
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textSecondary)

                    Spacer()

                    Text("\(anomaly.value.formattedDecimal1)")
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)

                    Text("(偏离均值 \(anomaly.deviationFromMean.formattedDecimal1))")
                        .font(HealthFont.caption2)
                        .foregroundColor(HealthColor.textTertiary)
                }
            }
        }
        .padding()
        .healthCardStyle()
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: HealthSpacing.lg) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 48))
                .foregroundColor(HealthColor.textTertiary)
            Text("暂无数")
            Text("暂无足够数据")
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textSecondary)
            Text("同步健康数据后查看趋势分析")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

// MARK: - Stat Item

struct StatItem: View {
    let label: String
    let value: String
    let unit: String

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(HealthFont.caption2)
                .foregroundColor(HealthColor.textTertiary)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value)
                    .font(HealthFont.metricValue)
                    .foregroundColor(HealthColor.textPrimary)
                if unit.isNotEmpty {
                    Text(unit)
                        .font(HealthFont.caption2)
                        .foregroundColor(HealthColor.textTertiary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, HealthSpacing.sm)
        .background(HealthColor.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))
    }
}

#Preview {
    AnalysisView()
}
