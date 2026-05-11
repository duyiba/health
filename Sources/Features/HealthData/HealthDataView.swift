import SwiftUI

struct HealthDataView: View {
    @State private var viewModel = HealthDataViewModel()

    var body: some View {
        NavigationStack {
            List {
                // Authorization status
                Section("健康数据访问") {
                    HStack {
                        Text("Apple 健康")
                        Spacer()
                        authStatusBadge
                    }

                    if viewModel.needsAuthorization {
                        Button("授权访问健康数据") {
                            Task { await viewModel.requestAuthorization() }
                        }
                        .foregroundColor(HealthColor.primary)
                    }

                    if viewModel.isSyncing {
                        HStack {
                            ProgressView()
                            Text("同步中...")
                                .font(HealthFont.subheadline)
                                .foregroundColor(HealthColor.textSecondary)
                        }
                    }
                }

                // Metric categories
                ForEach(HealthMetricCategory.allCases, id: \.self) { category in
                    Section(category.rawValue) {
                        ForEach(metricsInCategory(category), id: \.self) { type in
                            MetricRow(
                                type: type,
                                latestValue: viewModel.latestValue(for: type),
                                isAvailable: viewModel.isMetricAvailable(type)
                            )
                        }
                    }
                }

                // Sync info
                Section("同步") {
                    HStack {
                        Text("上次同步")
                        Spacer()
                        Text(viewModel.lastSyncDate?.relativeDescription ?? "从未")
                            .foregroundColor(HealthColor.textTertiary)
                    }

                    Button {
                        Task { await viewModel.refresh() }
                    } label: {
                        HStack {
                            Image(systemName: "arrow.clockwise")
                            Text("立即同步")
                        }
                    }
                    .disabled(viewModel.isSyncing)
                }
            }
            .navigationTitle("健康数据")
            .task {
                await viewModel.checkAuthorization()
            }
        }
    }

    private var authStatusBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(viewModel.isAuthorized ? HealthColor.excellent : HealthColor.textTertiary)
                .frame(width: 6, height: 6)
            Text(viewModel.isAuthorized ? "已授权" : "未授权")
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
        }
    }

    private func metricsInCategory(_ category: HealthMetricCategory) -> [HealthMetricType] {
        HealthMetricType.allCases.filter { $0.category == category }
    }
}

struct MetricRow: View {
    let type: HealthMetricType
    let latestValue: String
    let isAvailable: Bool

    var body: some View {
        HStack(spacing: HealthSpacing.md) {
            Image(systemName: type.iconName)
                .foregroundColor(isAvailable ? HealthColor.primary : HealthColor.textTertiary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(type.displayName)
                    .font(HealthFont.subheadline)
                Text(type.unit)
                    .font(HealthFont.caption2)
                    .foregroundColor(HealthColor.textTertiary)
            }

            Spacer()

            if isAvailable {
                Text(latestValue)
                    .font(HealthFont.headline)
                    .foregroundColor(HealthColor.textPrimary)
            } else {
                Text("无数据")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            }
        }
    }
}

#Preview {
    HealthDataView()
}
