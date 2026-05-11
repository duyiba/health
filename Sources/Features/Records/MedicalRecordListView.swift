import SwiftUI

struct MedicalRecordListView: View {
    @State private var viewModel = MedicalRecordViewModel()
    @State private var showAddSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Family member filter
                familyMemberFilterBar

                // Date filter chips
                dateFilterBar

                // Content
                if viewModel.isLoading {
                    Spacer()
                    ProgressView("加载中...")
                    Spacer()
                } else if viewModel.filteredRecords.isEmpty {
                    emptyState
                } else {
                    recordList
                }
            }
            .background(HealthColor.background)
            .navigationTitle("病例档案")
            .searchable(text: $viewModel.searchText, prompt: "搜索医院、检查类型...")
            .onChange(of: viewModel.searchText) { _, newValue in
                viewModel.applyFilter()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddMedicalRecordView(prefetchedMembers: viewModel.familyMembers) { record in
                    Task { await viewModel.saveRecord(record) }
                }
            }
            .task {
                await viewModel.loadRecords()
            }
        }
    }

    // MARK: - Family Member Filter

    private var familyMemberFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HealthSpacing.sm) {
                // "全部" button
                FamilyFilterChip(
                    name: "全部",
                    isSelected: viewModel.selectedFamilyMemberID == nil
                ) {
                    viewModel.selectFamilyMember(nil)
                }

                ForEach(viewModel.familyMembers) { member in
                    FamilyFilterChip(
                        name: member.relationship == .self_ ? "本人" : member.name,
                        isSelected: viewModel.selectedFamilyMemberID == member.id
                    ) {
                        viewModel.selectFamilyMember(member.id)
                    }
                }
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.sm)
        }
        .background(HealthColor.background)
    }

    // MARK: - Date Filter Bar

    private var dateFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HealthSpacing.sm) {
                ForEach(RecordFilter.allCases, id: \.self) { filter in
                    Button {
                        viewModel.selectedFilter = filter
                        viewModel.applyFilter()
                    } label: {
                        Text(filter.rawValue)
                            .font(HealthFont.caption)
                            .padding(.horizontal, HealthSpacing.md)
                            .padding(.vertical, HealthSpacing.xs)
                            .background(
                                viewModel.selectedFilter == filter
                                ? HealthColor.primary
                                : HealthColor.secondaryBackground
                            )
                            .foregroundColor(
                                viewModel.selectedFilter == filter
                                ? .white
                                : HealthColor.textSecondary
                            )
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.xs)
        }
    }

    // MARK: - Record List

    private var recordList: some View {
        List {
            ForEach(groupedRecords, id: \.date) { group in
                Section {
                    ForEach(group.records) { record in
                        NavigationLink {
                            MedicalRecordDetailView(
                                record: record,
                                familyMemberName: familyName(for: record.familyMemberID)
                            )
                        } label: {
                            MedicalRecordRow(record: record, familyMemberName: familyName(for: record.familyMemberID))
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteRecord(record) }
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text(group.date).font(HealthFont.subheadline)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var groupedRecords: [(date: String, records: [MedicalRecord])] {
        let grouped = Dictionary(grouping: viewModel.filteredRecords) { record in
            record.examinationDate.formatted("yyyy年M月")
        }
        return grouped
            .map { (date: $0.key, records: $0.value.sorted { $0.examinationDate > $1.examinationDate }) }
            .sorted { $0.date > $1.date }
    }

    private func familyName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return viewModel.familyMembers.first(where: { $0.id == id })?.name
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: HealthSpacing.xl) {
            Spacer()
            Image(systemName: "doc.text.below.ecg")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.textTertiary)
            Text(viewModel.selectedFamilyMemberID == nil
                 ? "暂无病例记录"
                 : "\(viewModel.selectedMemberName ?? "")暂无病例")
                .font(HealthFont.title2)
                .foregroundColor(HealthColor.textSecondary)
            Text("拍照上传医疗报告，自动识别关键信息")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
                .multilineTextAlignment(.center)
            Button {
                showAddSheet = true
            } label: {
                HStack {
                    Image(systemName: "camera")
                    Text("拍照上传")
                }
                .font(HealthFont.headline)
                .padding(.horizontal, HealthSpacing.xxl)
                .padding(.vertical, HealthSpacing.md)
                .background(HealthColor.primary)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
            }
            Spacer()
        }
        .padding()
    }
}

// MARK: - Family Filter Chip

struct FamilyFilterChip: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isSelected {
                    Image(systemName: "person.fill")
                        .font(.system(size: 9))
                }
                Text(name)
                    .font(HealthFont.caption)
            }
            .padding(.horizontal, HealthSpacing.md)
            .padding(.vertical, HealthSpacing.xs)
            .background(isSelected ? HealthColor.primary : HealthColor.secondaryBackground)
            .foregroundColor(isSelected ? .white : HealthColor.textSecondary)
            .clipShape(Capsule())
        }
    }
}

// MARK: - Updated Record Row

struct MedicalRecordRow: View {
    let record: MedicalRecord
    var familyMemberName: String?

    var body: some View {
        HStack(spacing: HealthSpacing.md) {
            Image(systemName: record.examinationType?.contains("血") == true ? "drop" : "doc.text")
                .font(.title3)
                .foregroundColor(HealthColor.primary)
                .frame(width: 36, height: 36)
                .background(HealthColor.primary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: HealthRadius.sm))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if let memberName = familyMemberName {
                        Text(memberName)
                            .font(.system(size: 10))
                            .foregroundColor(HealthColor.primary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(HealthColor.primary.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    Text(record.hospitalName ?? "未知医院")
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)
                        .lineLimit(1)
                }

                HStack {
                    Text(record.examinationType ?? "未分类")
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textSecondary)
                    if record.indicators.isNotEmpty {
                        Text("• \(record.indicators.count)项指标")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(record.examinationDate.formatted("MM-dd"))
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)

                let abnormalCount = record.indicators.filter(\.isAbnormal).count
                if abnormalCount > 0 {
                    Text("\(abnormalCount)项异常")
                        .font(.system(size: 10))
                        .foregroundColor(HealthColor.critical)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(HealthColor.critical.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    MedicalRecordListView()
}
