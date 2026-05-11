import SwiftUI

struct ClinicSummaryView: View {
    @State private var viewModel = ClinicSummaryViewModel()
    @State private var showShareSheet = false
    @State private var pdfData: Data?

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.phase {
                case .idle:
                    idleView
                case .loading:
                    generatingView
                case .loaded:
                    if let summary = viewModel.currentSummary {
                        summaryContent(summary)
                    }
                case .empty:
                    emptyState
                case .error:
                    errorView
                }
            }
            .background(HealthColor.background)
            .navigationTitle("就医摘要")
            .toolbar {
                if viewModel.currentSummary != nil, viewModel.phase == .loaded {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button {
                                Task {
                                    if let data = await viewModel.exportPDF() {
                                        pdfData = data
                                        showShareSheet = true
                                    }
                                }
                            } label: {
                                Label("导出 PDF", systemImage: "doc.richtext")
                            }

                            Button {
                                pdfData = nil
                                showShareSheet = true
                            } label: {
                                Label("分享文本", systemImage: "square.and.arrow.up")
                            }
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                let items: [Any] = if let pdf = pdfData, let text = viewModel.currentSummary?.shareText {
                    [pdf, text]
                } else if let text = viewModel.currentSummary?.shareText {
                    [text]
                } else {
                    []
                }
                if !items.isEmpty {
                    ShareSheet(items: items)
                }
            }
            .task {
                await viewModel.generate()
            }
        }
    }

    // MARK: - Idle

    private var idleView: some View {
        VStack(spacing: HealthSpacing.lg) {
            Spacer()
            ProgressView()
            Text("准备中...")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Generating

    private var generatingView: some View {
        VStack(spacing: HealthSpacing.xl) {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("正在生成就医摘要...")
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textSecondary)
            Text("正在读取健康数据和病例记录")
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
            Text("所有分析在本地完成，不联网")
                .font(HealthFont.caption2)
                .foregroundColor(HealthColor.textTertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 100)
    }

    // MARK: - Error

    private var errorView: some View {
        VStack(spacing: HealthSpacing.lg) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundColor(HealthColor.normal)
            Text("生成失败")
                .font(HealthFont.headline)
                .foregroundColor(HealthColor.textPrimary)
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            Button {
                Task { await viewModel.generate() }
            } label: {
                Text("重试")
                    .font(HealthFont.subheadline)
                    .padding(.horizontal, HealthSpacing.xl)
                    .padding(.vertical, HealthSpacing.sm)
                    .background(HealthColor.primary)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
            }
            Spacer()
        }
        .padding()
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: HealthSpacing.lg) {
                Spacer().frame(height: 60)

                Image(systemName: "cross.case")
                    .font(.system(size: 48))
                    .foregroundColor(HealthColor.textTertiary)
                Text("暂无足够数据")
                    .font(HealthFont.headline)
                    .foregroundColor(HealthColor.textSecondary)
                Text("需要健康数据或病例记录来生成就医摘要。\n在「概览」页同步 Apple 健康，或在「病例」页添加记录。")
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, HealthSpacing.xxl)

                // Show whatever minimal info we have
                if let summary = viewModel.currentSummary {
                    minimalSummaryView(summary)
                }

                Button {
                    Task { await viewModel.generate() }
                } label: {
                    Text("重新生成")
                        .font(HealthFont.subheadline)
                        .padding(.horizontal, HealthSpacing.xl)
                        .padding(.vertical, HealthSpacing.sm)
                        .background(HealthColor.primary)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
                }

                Spacer()
            }
            .padding()
        }
    }

    // MARK: - Minimal Summary (when data is sparse)

    private func minimalSummaryView(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            // Profile info
            if summary.profile.name != nil || summary.profile.age != nil {
                VStack(alignment: .leading, spacing: 4) {
                    sectionTitle("基本信息")
                    if let name = summary.profile.name {
                        Text("姓名：\(name)")
                            .font(HealthFont.subheadline)
                    }
                    if let age = summary.profile.age {
                        Text("年龄：\(age)")
                            .font(HealthFont.subheadline)
                    }
                }
                .padding()
                .healthCardStyle()
            }

            // Disclaimer
            disclaimerBanner

            // Bottom disclaimer (summary variant)
            Text("本摘要基于本地数据生成，数据越丰富，摘要越有价值。\n本摘要不构成医疗建议。")
                .font(HealthFont.caption2)
                .foregroundColor(HealthColor.textTertiary)
                .multilineTextAlignment(.center)
                .padding()
        }
    }

    // MARK: - Full Summary Content

    private func summaryContent(_ summary: HealthSummary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HealthSpacing.xl) {
                headerView(summary)
                disclaimerBanner
                bodyStatesSection(summary)
                trendsSection(summary)
                anomalySection(summary)
                recordsSection(summary)
                timelineSection(summary)
                bottomDisclaimer
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.xl)
        }
    }

    // MARK: - Header

    private func headerView(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.md) {
            HStack {
                Image(systemName: "cross.case.fill")
                    .font(.title)
                    .foregroundColor(HealthColor.primary)
                VStack(alignment: .leading) {
                    Text("医生版健康摘要")
                        .font(HealthFont.title2)
                        .foregroundColor(HealthColor.textPrimary)
                    Text("生成于 \(summary.generatedDate.formatted("yyyy-MM-dd HH:mm"))")
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textTertiary)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                let parts: [String] = [
                    summary.profile.name.map { "姓名：\($0)" },
                    summary.profile.age.map { "年龄：\($0)" },
                    summary.profile.biologicalSex.map { $0.rawValue },
                ].compactMap { $0 }

                if parts.isNotEmpty {
                    Text(parts.joined(separator: " | "))
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)
                }

                let subParts: [String] = [
                    summary.profile.bloodType.map { "血型：\($0.rawValue)" },
                    summary.profile.bmi.map { "BMI：\($0.formattedDecimal1)" },
                ].compactMap { $0 }

                if subParts.isNotEmpty {
                    Text(subParts.joined(separator: " | "))
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)
                }

                if summary.profile.medicalHistory.isNotEmpty {
                    Text("既往病史：\(summary.profile.medicalHistory.joined(separator: "、"))")
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textSecondary)
                }
                if summary.profile.allergies.isNotEmpty {
                    Text("过敏史：\(summary.profile.allergies.joined(separator: "、"))")
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.critical)
                }
            }
            .padding()
            .healthCardStyle()
        }
    }

    // MARK: - Disclaimer

    private var disclaimerBanner: some View {
        HStack(spacing: HealthSpacing.sm) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(HealthColor.normal)
            Text("本摘要不构成医疗诊断，仅供辅助就医参考。")
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textSecondary)
        }
        .padding()
        .background(HealthColor.normal.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
    }

    // MARK: - Body States

    private func bodyStatesSection(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("当前身体状态")
            if summary.recentBodyStates.isEmpty {
                Text("暂无身体状态数据")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            } else {
                ForEach(summary.recentBodyStates) { state in
                    HStack {
                        Text(state.type.displayName)
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textSecondary)
                        Spacer()
                        HStack(spacing: 6) {
                            Circle()
                                .fill(bodyStateColor(for: state.level))
                                .frame(width: 8, height: 8)
                            Text(state.level.displayName)
                                .font(HealthFont.subheadline)
                                .fontWeight(.medium)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Trends

    private func trendsSection(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("健康趋势分析")
            if summary.trendAnalyses.isEmpty {
                Text("暂无足够数据生成趋势分析")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            } else {
                ForEach(summary.trendAnalyses) { analysis in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(analysis.metricType.displayName)
                                .font(HealthFont.subheadline)
                                .foregroundColor(HealthColor.textPrimary)
                            Spacer()
                            Text("均值 \(analysis.average.formattedDecimal1)")
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textSecondary)
                            Text(analysis.trend.displayName)
                                .font(HealthFont.caption)
                                .foregroundColor(trendColor(for: analysis.trend))
                        }
                        Text(analysis.summaryText)
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.textTertiary)
                            .lineLimit(2)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Anomaly

    private func anomalySection(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("异常指标")
            Text(summary.anomalySummary)
                .font(HealthFont.body)
                .foregroundColor(HealthColor.textPrimary)
        }
    }

    // MARK: - Records

    private func recordsSection(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("历史病例（近一年）")
            if summary.recentRecords.isEmpty {
                Text("暂无病例记录")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            } else {
                ForEach(summary.recentRecords.prefix(5)) { record in
                    HStack {
                        Text(record.examinationDate.formatted("yyyy-MM-dd"))
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.textTertiary)
                        Text(record.hospitalName ?? "未知")
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textPrimary)
                        Spacer()
                        if let type = record.examinationType {
                            Text(type)
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textSecondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Timeline

    private func timelineSection(_ summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("健康时间线")
            if summary.timeline.isEmpty {
                Text("暂无时间线事件")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            } else {
                ForEach(summary.timeline.prefix(10)) { event in
                    HStack(alignment: .top, spacing: HealthSpacing.sm) {
                        if event.importance.rawValue <= 2 {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundColor(HealthColor.critical)
                        } else {
                            Circle()
                                .fill(HealthColor.divider)
                                .frame(width: 6, height: 6)
                                .padding(.top, 6)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(event.date.formatted("MM-dd"))
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                            Text(event.title)
                                .font(HealthFont.subheadline)
                                .foregroundColor(HealthColor.textPrimary)
                            Text(event.description)
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    private var bottomDisclaimer: some View {
        Text("本摘要由「健康档案」App自动生成，数据来源于Apple健康和用户手动录入的医疗记录。所有分析在本地设备完成。本摘要不构成医疗建议、诊断或治疗推荐。请务必咨询专业医生进行诊断和治疗决策。")
            .font(HealthFont.caption2)
            .foregroundColor(HealthColor.textTertiary)
            .multilineTextAlignment(.center)
            .padding()
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(HealthFont.headline)
            .foregroundColor(HealthColor.textPrimary)
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - HealthSummary Share Extension

extension HealthSummary {
    var shareText: String {
        var text = "=== 就医健康摘要 ===\n"
        text += "生成日期：\(generatedDate.formatted("yyyy-MM-dd HH:mm"))\n\n"

        if let name = profile.name {
            text += "姓名：\(name)\n"
        }
        text += "年龄：\(profile.age?.description ?? "-") | "
        text += "性别：\(profile.biologicalSex?.rawValue ?? "-")\n\n"

        text += "【身体状态】\n"
        if recentBodyStates.isEmpty {
            text += "暂无数据\n"
        } else {
            for state in recentBodyStates {
                text += "\(state.type.displayName)：\(state.level.displayName)\n"
                text += "  \(state.summary)\n"
            }
        }

        text += "\n【异常指标】\n\(anomalySummary)\n"

        text += "\n【趋势分析】\n"
        if trendAnalyses.isEmpty {
            text += "暂无数据\n"
        } else {
            for analysis in trendAnalyses {
                text += "\(analysis.metricType.displayName)：\(analysis.summaryText)\n"
            }
        }

        text += "\n⚠️ 本摘要不构成医疗建议，请咨询专业医生。"
        return text
    }
}
