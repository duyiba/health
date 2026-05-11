import SwiftUI

struct TimelineView: View {
    @State private var viewModel = TimelineViewModel()
    @State private var showQuickRecord = false
    @State private var selectedEvent: HealthEvent?

    var body: some View {
        VStack(spacing: 0) {
            // 家庭成员切换
            familyMemberBar

            // 快速记录入口
            quickRecordBar

            // 事件篩選
            typeFilterBar

            // 內容
            if viewModel.isLoading {
                Spacer()
                ProgressView("加载中...")
                Spacer()
            } else if viewModel.events.isEmpty {
                emptyState
            } else {
                eventList
            }
        }
        .background(HealthColor.background)
        .navigationTitle("健康时间线")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showQuickRecord = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showQuickRecord) {
            QuickRecordSheet { event in
                Task { await viewModel.saveEvent(event) }
                showQuickRecord = false
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $selectedEvent) { event in
            EventDetailSheet(event: event) { updated in
                Task { await viewModel.updateEvent(updated) }
            }
            .presentationDetents([.large])
        }
        .task {
            await viewModel.loadEvents()
        }
    }

    // MARK: - Family Member Bar

    private var familyMemberBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HealthSpacing.sm) {
                FamilyFilterChip(
                    name: "全部",
                    isSelected: viewModel.selectedFamilyID == nil
                ) {
                    viewModel.selectFamily(nil)
                }

                ForEach(viewModel.familyMembers) { member in
                    FamilyFilterChip(
                        name: member.relationship == .self_ ? "我" : member.name,
                        isSelected: viewModel.selectedFamilyID == member.id
                    ) {
                        viewModel.selectFamily(member.id)
                    }
                }
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.sm)
        }
        .background(HealthColor.background)
    }

    // MARK: - Quick Record Bar

    private var quickRecordBar: some View {
        Button {
            showQuickRecord = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "pencil.tip")
                    .font(.title3)
                    .foregroundColor(HealthColor.primary)
                    .frame(width: 28, height: 28)
                    .background(HealthColor.primary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                Text("描述一下您的身体情况...")
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textTertiary)

                Spacer()

                Image(systemName: "mic.fill")
                    .foregroundColor(HealthColor.primary)
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, 12)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, HealthSpacing.sm)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Type Filter Bar

    private var typeFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: HealthSpacing.sm) {
                filterChip(name: "全部", icon: "line.3.horizontal.decrease", isSelected: viewModel.selectedType == nil) {
                    viewModel.selectType(nil)
                }

                ForEach(HealthEventType.allCases, id: \.self) { type in
                    filterChip(name: type.displayName, icon: type.iconName, isSelected: viewModel.selectedType == type) {
                        viewModel.selectType(type)
                    }
                }
            }
            .padding(.horizontal, HealthSpacing.lg)
            .padding(.vertical, 4)
        }
    }

    private func filterChip(name: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.caption2)
                Text(name).font(HealthFont.caption)
            }
            .foregroundColor(isSelected ? .white : HealthColor.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isSelected ? HealthColor.primary : Color(.systemGray6))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Event List

    private var eventList: some View {
        List {
            ForEach(viewModel.groupedEvents, id: \.date) { group in
                Section {
                    ForEach(group.events) { event in
                        TimelineEventRow(event: event)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedEvent = event }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    Task { await viewModel.deleteEvent(event) }
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    HStack {
                        Text(group.date)
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textPrimary)
                        Spacer()
                        Text("\(group.events.count)条")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "heart.text.square")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.textTertiary)

            Text("开始记录您的健康故事")
                .font(HealthFont.title2)
                .foregroundColor(HealthColor.textSecondary)

            Text("就像记日记一样描述您的身体情况和感受系统会自动整理归类")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
                .multilineTextAlignment(.center)

            Button {
                showQuickRecord = true
            } label: {
                HStack {
                    Image(systemName: "plus")
                    Text("记录第一条")
                }
                .font(HealthFont.headline)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
                .background(HealthColor.primary)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            Spacer()
        }
        .padding()
    }
}

// MARK: - Event Row

struct TimelineEventRow: View {
    let event: HealthEvent

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // 图标
            Image(systemName: event.type.iconName)
                .font(.caption)
                .foregroundColor(typeColor)
                .frame(width: 28, height: 28)
                .background(typeColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textPrimary)
                    .lineLimit(2)

                if event.summary != event.title {
                    Text(event.summary)
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textSecondary)
                        .lineLimit(2)
                }

                if event.tags.isNotEmpty {
                    HStack(spacing: 4) {
                        ForEach(event.tags.prefix(3), id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 9))
                                .foregroundColor(typeColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(typeColor.opacity(0.08))
                                .clipShape(Capsule())
                        }
                        if event.tags.count > 3 {
                            Text("+\(event.tags.count - 3)")
                                .font(.system(size: 9))
                                .foregroundColor(HealthColor.textTertiary)
                        }
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(event.eventDate.formatted("HH:mm"))
                    .font(HealthFont.caption2)
                    .foregroundColor(HealthColor.textTertiary)
                if event.attachmentIDs.isNotEmpty {
                    Image(systemName: "paperclip")
                        .font(.system(size: 10))
                        .foregroundColor(HealthColor.textTertiary)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var typeColor: Color {
        switch event.type {
        case .symptom: return .orange
        case .checkup: return .blue
        case .medication: return .purple
        case .visit: return .green
        case .feeling: return .pink
        case .surgery: return .red
        case .vaccination: return .mint
        case .daily: return .gray
        case .nutrition: return .yellow
        case .mental: return .indigo
        case .unknown: return .gray
        }
    }
}

