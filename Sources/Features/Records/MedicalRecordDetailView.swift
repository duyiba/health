import SwiftUI

struct MedicalRecordDetailView: View {
    let record: MedicalRecord
    var familyMemberName: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HealthSpacing.xl) {
                // Header
                headerSection

                Divider()

                // Basic info
                basicInfoSection

                // Lab indicators
                if record.indicators.isNotEmpty {
                    Divider()
                    indicatorsSection
                }

                // Doctor conclusion
                if let conclusion = record.doctorConclusion, conclusion.isNotEmpty {
                    Divider()
                    conclusionSection(conclusion)
                }

                // Notes
                if let notes = record.notes, notes.isNotEmpty {
                    Divider()
                    notesSection(notes)
                }

                // Tags
                if record.tags.isNotEmpty {
                    Divider()
                    tagsSection
                }
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.xl)
        }
        .background(HealthColor.background)
        .navigationTitle("记录详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.xs) {
            if let name = familyMemberName {
                HStack(spacing: 4) {
                    Image(systemName: "person.fill")
                        .font(.caption2)
                    Text(name)
                        .font(HealthFont.caption)
                }
                .foregroundColor(HealthColor.primary)
                .padding(.horizontal, HealthSpacing.sm)
                .padding(.vertical, 2)
                .background(HealthColor.primary.opacity(0.1))
                .clipShape(Capsule())
            }

            Text(record.hospitalName ?? "未知医院")
                .font(HealthFont.title2)
                .foregroundColor(HealthColor.textPrimary)

            HStack(spacing: HealthSpacing.md) {
                Label(record.examinationDate.formatted("yyyy年M月d日"), systemImage: "calendar")
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textSecondary)

                if let type = record.examinationType {
                    Label(type, systemImage: "doc.text")
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textSecondary)
                }
            }
            .padding(.top, 2)
        }
    }

    // MARK: - Basic Info

    private var basicInfoSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("基本信息")

            if let structuredData = record.structuredData {
                ForEach(Array(structuredData.keys.sorted()), id: \.self) { key in
                    HStack {
                        Text(key)
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textSecondary)
                        Spacer()
                        Text(structuredData[key] ?? "")
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textPrimary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Indicators

    private var indicatorsSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("检查指标 (\(record.indicators.count)项)")

            ForEach(record.indicators) { indicator in
                HStack(spacing: HealthSpacing.md) {
                    Circle()
                        .fill(indicator.isAbnormal ? HealthColor.critical : HealthColor.excellent)
                        .frame(width: 6, height: 6)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(indicator.name)
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textPrimary)
                        if let range = indicator.referenceRange {
                            Text("参考范围: \(range)")
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(indicator.formattedValue)
                            .font(HealthFont.headline)
                            .foregroundColor(indicator.isAbnormal ? HealthColor.critical : HealthColor.textPrimary)

                        if indicator.isAbnormal {
                            Text("异常")
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.critical)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(HealthColor.critical.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Conclusion

    private func conclusionSection(_ conclusion: String) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("医生结论")
            Text(conclusion)
                .font(HealthFont.body)
                .foregroundColor(HealthColor.textPrimary)
                .lineSpacing(4)
        }
    }

    // MARK: - Notes

    private func notesSection(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("笔记")
            Text(notes)
                .font(HealthFont.body)
                .foregroundColor(HealthColor.textSecondary)
        }
    }

    // MARK: - Tags

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: HealthSpacing.sm) {
            sectionTitle("标签")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: HealthSpacing.sm)]) {
                ForEach(record.tags, id: \.self) { tag in
                    Text(tag)
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.primary)
                        .padding(.horizontal, HealthSpacing.sm)
                        .padding(.vertical, 4)
                        .background(HealthColor.primary.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(HealthFont.headline)
            .foregroundColor(HealthColor.textPrimary)
    }
}

#Preview {
    NavigationStack {
        MedicalRecordDetailView(record: MedicalRecord(
            hospitalName: "北京协和医院",
            examinationDate: Date(),
            examinationType: "血常规",
            doctorConclusion: "各项指标基本正常，建议保持健康生活方式。定期复查。",
            indicators: [
                LabIndicator(name: "白细胞", value: 6.5, unit: "10^9/L", referenceRange: "3.5-9.5", isAbnormal: false, category: "血常规"),
                LabIndicator(name: "血红蛋白", value: 155, unit: "g/L", referenceRange: "130-175", isAbnormal: false, category: "血常规"),
                LabIndicator(name: "血小板", value: 180, unit: "10^9/L", referenceRange: "125-350", isAbnormal: false, category: "血常规")
            ],
            tags: ["血常规", "常规体检"]
        ))
    }
}
