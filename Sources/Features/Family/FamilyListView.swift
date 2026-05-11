import SwiftUI
import PhotosUI

struct FamilyListView: View {
    @State private var viewModel = FamilyViewModel()
    @State private var showAddSheet = false
    @State private var editingMember: FamilyMember?

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    ProgressView("加载中...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.members.isEmpty {
                    emptyState
                } else {
                    memberList
                }
            }
            .background(HealthColor.background)
            .navigationTitle("家庭成员")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        editingMember = nil
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                FamilyMemberEditView(
                    member: editingMember,
                    onSave: { saved in
                        Task { await viewModel.save(saved) }
                        showAddSheet = false
                    },
                    onDelete: {
                        if let member = editingMember {
                            Task { await viewModel.delete(member) }
                            showAddSheet = false
                        }
                    }
                )
            }
            .task {
                await viewModel.load()
            }
        }
    }

    // MARK: - Member List

    private var memberList: some View {
        List {
            ForEach(viewModel.members) { member in
                Button {
                    editingMember = member
                    showAddSheet = true
                } label: {
                    FamilyMemberRow(member: member)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        viewModel.memberToDelete = member
                        viewModel.showDeleteAlert = true
                    } label: {
                        Label("删除", systemImage: "trash")
                    }
                }
            }
            .onDelete { indexSet in
                if let index = indexSet.first {
                    viewModel.memberToDelete = viewModel.members[index]
                    viewModel.showDeleteAlert = true
                }
            }
        }
        .listStyle(.insetGrouped)
        .alert("删除成员", isPresented: $viewModel.showDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                if let member = viewModel.memberToDelete {
                    Task { await viewModel.delete(member) }
                }
            }
        } message: {
            if let member = viewModel.memberToDelete {
                Text("确定要删除「\(member.name)」吗？\n该操作不可撤销。")
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: HealthSpacing.xl) {
            Spacer()

            Image(systemName: "person.2.circle")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.textTertiary)

            Text("暂无家庭成员")
                .font(HealthFont.title2)
                .foregroundColor(HealthColor.textSecondary)

            Text("添加家庭成员信息，\n包括身份证、社保卡、病史等")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textTertiary)
                .multilineTextAlignment(.center)

            Button {
                editingMember = nil
                showAddSheet = true
            } label: {
                HStack {
                    Image(systemName: "person.badge.plus")
                    Text("添加家庭成员")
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

// MARK: - Member Row

struct FamilyMemberRow: View {
    let member: FamilyMember

    var body: some View {
        HStack(spacing: HealthSpacing.md) {
            // Avatar
            ZStack {
                Circle()
                    .fill(relationshipColor.opacity(0.15))
                    .frame(width: 44, height: 44)
                Text(member.relationship.rawValue.prefix(1).description)
                    .font(HealthFont.headline)
                    .foregroundColor(relationshipColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(member.name)
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)
                    Text(member.relationship.rawValue)
                        .font(HealthFont.caption2)
                        .foregroundColor(HealthColor.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(HealthColor.secondaryBackground)
                        .clipShape(Capsule())
                }

                HStack(spacing: HealthSpacing.sm) {
                    if let age = member.age {
                        Label("\(age)岁", systemImage: "calendar")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                    if let gender = member.gender {
                        Label(gender.rawValue, systemImage: "person")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                    if member.idCardNumber != nil {
                        Label("身份证", systemImage: "creditcard")
                            .font(HealthFont.caption2)
                            .foregroundColor(HealthColor.textTertiary)
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(HealthColor.textTertiary)
        }
        .padding(.vertical, 4)
    }

    private var relationshipColor: Color {
        switch member.relationship {
        case .self_: return HealthColor.primary
        case .spouse: return .pink
        case .father, .mother: return .orange
        case .son, .daughter: return .blue
        case .grandfather, .grandmother: return .purple
        default: return .gray
        }
    }
}

// MARK: - Preview

#Preview {
    FamilyListView()
}
