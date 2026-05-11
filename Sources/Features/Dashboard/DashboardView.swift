import SwiftUI

struct DashboardView: View {
    @State private var viewModel = DashboardViewModel()
    @State private var showSymptomLog = false
    @State private var selectedTab: AppTab = .dashboard

    enum AppTab: Hashable {
        case dashboard, trends, records, clinic, settings
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: HealthSpacing.xl) {
                    // Today's Body States
                    bodyStateSection

                    // Recent Changes
                    if viewModel.hasSignificantChanges {
                        changesSection
                    }

                    // Health Trends Summary
                    trendsSection

                    // Quick Actions
                    quickActionsSection
                }
                .padding(.horizontal, HealthSpacing.lg)
                .padding(.vertical, HealthSpacing.lg)
            }
            .background(HealthColor.background)
            .navigationTitle("健康档案")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if viewModel.isSyncing {
                        ProgressView()
                    } else {
                        Button {
                            Task { await viewModel.refresh() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    if let lastSync = viewModel.lastSyncDate {
                        Text("更新于 \(lastSync.relativeDescription)")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
            .task {
                await viewModel.loadInitialData()
            }
        }
    }

    // MARK: - Body State Section

    private var bodyStateSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            sectionHeader("今日身体状态", icon: "heart.text.square")

            if viewModel.bodyStates.isEmpty {
                emptyStateView(
                    title: "暂无身体状态数据",
                    message: "连接 Apple 健康以开始分析",
                    action: { Task { await viewModel.syncHealthData() } }
                )
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: HealthSpacing.md) {
                    ForEach(viewModel.bodyStates) { state in
                        BodyStateCard(state: state)
                    }
                }
            }
        }
    }

    // MARK: - Changes Section

    private var changesSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            sectionHeader("最近变化", icon: "waveform.path.ecg")

            ForEach(viewModel.significantChanges) { change in
                HStack(spacing: HealthSpacing.sm) {
                    Image(systemName: change.iconName)
                        .foregroundColor(change.level == .critical ? HealthColor.critical : HealthColor.normal)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(change.title)
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textPrimary)
                        Text(change.description)
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.textSecondary)
                    }

                    Spacer()
                }
                .padding(HealthSpacing.sm)
                .background(HealthColor.tertiaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))
            }
        }
    }

    // MARK: - Trends Section

    private var trendsSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            sectionHeader("健康趋势", icon: "chart.line.uptrend.xyaxis")

            if viewModel.trendSummaries.isEmpty {
                Text("收集更多数据后将显示趋势分析")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            } else {
                ForEach(viewModel.trendSummaries.prefix(4)) { summary in
                    TrendSummaryRow(summary: summary)
                }
            }
        }
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            sectionHeader("快捷操作", icon: "square.grid.2x2")

            HStack(spacing: HealthSpacing.md) {
                QuickActionButton(
                    title: "添加病例",
                    icon: "doc.text.below.ecg",
                    color: HealthColor.primary
                ) {
                    selectedTab = .records
                }

                QuickActionButton(
                    title: "就医摘要",
                    icon: "cross.case",
                    color: .purple
                ) {
                    selectedTab = .clinic
                }

                QuickActionButton(
                    title: "健康数据",
                    icon: "heart",
                    color: .pink
                ) {
                    selectedTab = .dashboard
                }

                QuickActionButton(
                    title: "记录感受",
                    icon: "pencil.and.outline",
                    color: .orange
                ) {
                    showSymptomLog = true
                }
            }
        }
        .sheet(isPresented: $showSymptomLog) {
            SymptomLogSheet { content, severity in
                await viewModel.logSymptom(content: content, severity: severity)
                showSymptomLog = false
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, icon: String) -> some View {
        HStack(spacing: HealthSpacing.sm) {
            Image(systemName: icon)
                .foregroundColor(HealthColor.primary)
            Text(title)
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textPrimary)
        }
    }

    private func emptyStateView(title: String, message: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: HealthSpacing.md) {
            Image(systemName: "heart.text.square")
                .font(.system(size: 48))
                .foregroundColor(HealthColor.textTertiary)
            Text(title)
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textSecondary)
            Text(message)
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
                .multilineTextAlignment(.center)
            Button(action: action) {
                Text("同步健康数据")
                    .font(HealthFont.subheadline)
                    .padding(.horizontal, HealthSpacing.xl)
                    .padding(.vertical, HealthSpacing.sm)
                    .background(HealthColor.primary)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, HealthSpacing.xxxl)
    }
}

// MARK: - Trend Summary Row

struct TrendSummaryRow: View {
    let summary: TrendSummaryItem

    var body: some View {
        HStack(spacing: HealthSpacing.md) {
            Image(systemName: summary.iconName)
                .foregroundColor(HealthColor.primary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(summary.metricName)
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textPrimary)

                Text(summary.summaryText)
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textSecondary)
                    .lineLimit(2)
            }

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: summary.trend.symbolName)
                    .font(.caption)
                Text(summary.trend.displayName)
                    .font(HealthFont.caption2)
            }
            .foregroundColor(trendColor(for: summary.trend))
            .padding(.horizontal, HealthSpacing.sm)
            .padding(.vertical, 2)
            .background(trendColor(for: summary.trend).opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))
        }
    }
}

// MARK: - Quick Action Button

struct QuickActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: HealthSpacing.sm) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(color)
                    .frame(width: 44, height: 44)
                    .background(color.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))

                Text(title)
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, HealthSpacing.sm)
            .healthCardStyle()
        }
    }
}

// MARK: - Symptom Log Sheet

struct SymptomLogSheet: View {
    let onSave: (String, Int) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var content = ""
    @State private var severity: Double = 3
    @State private var isSaving = false

    private let severityLabels = ["", "轻微", "轻度", "中度", "较重", "严重"]

    var body: some View {
        NavigationStack {
            Form {
                Section("身体感受") {
                    TextEditor(text: $content)
                        .frame(minHeight: 100)
                        .overlay(alignment: .topLeading) {
                            if content.isEmpty {
                                Text("描述你此刻的身体感受...")
                                    .foregroundColor(HealthColor.textTertiary)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                }

                Section("严重程度") {
                    VStack(spacing: HealthSpacing.sm) {
                        HStack {
                            Text(severityLabels[Int(severity)])
                                .font(HealthFont.headline)
                                .foregroundColor(severityColor)
                            Spacer()
                        }

                        Slider(value: $severity, in: 1...5, step: 1)
                            .tint(severityColor)
                    }
                }

                Section {
                    Button {
                        Task {
                            isSaving = true
                            await onSave(content, Int(severity))
                            isSaving = false
                            dismiss()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving {
                                ProgressView()
                            } else {
                                Text("保存记录")
                            }
                            Spacer()
                        }
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("记录感受")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private var severityColor: Color {
        switch Int(severity) {
        case 1, 2: return HealthColor.excellent
        case 3: return HealthColor.normal
        case 4, 5: return HealthColor.critical
        default: return HealthColor.textSecondary
        }
    }
}

// MARK: - Preview

#Preview {
    DashboardView()
}
