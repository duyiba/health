import SwiftUI

struct EventDetailSheet: View {
    let event: HealthEvent
    var onUpdate: ((HealthEvent) -> Void)?
    @Environment(\.dismiss) private var dismiss

    @State private var familyMembers: [FamilyMember] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 头部
                    HStack {
                        Image(systemName: event.type.iconName)
                            .font(.title2)
                            .foregroundColor(typeColor)
                            .frame(width: 40, height: 40)
                            .background(typeColor.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(HealthFont.title2)
                                .foregroundColor(HealthColor.textPrimary)
                            Text(event.eventDate, style: .date)
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textTertiary)
                        }

                        Spacer()

                        Text(event.type.displayName)
                            .font(HealthFont.caption)
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(typeColor)
                            .clipShape(Capsule())
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    // 原始记录
                    if event.summary != event.title {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("原始记录").font(HealthFont.headline)
                            Text(event.summary)
                                .font(HealthFont.subheadline)
                                .foregroundColor(HealthColor.textSecondary)
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // 归属成员
                    if let memberID = event.familyMemberID, let member = familyMembers.first(where: { $0.id == memberID }) {
                        HStack(spacing: 8) {
                            Image(systemName: "person.fill")
                                .foregroundColor(HealthColor.primary)
                            Text("归属成员")
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textTertiary)
                            Text(member.name)
                                .font(HealthFont.subheadline)
                                .foregroundColor(HealthColor.textPrimary)
                            Text(member.relationship.rawValue)
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                            Spacer()
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // 结构化信息
                    if event.hospital != nil || event.department != nil || event.checkupType != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("检查详情").font(HealthFont.headline)
                            detailRow("医院", value: event.hospital)
                            detailRow("科室", value: event.department)
                            detailRow("检查类型", value: event.checkupType)
                            detailRow("检查结果", value: event.resultSummary)
                            detailRow("医生建议", value: event.doctorAdvice)
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // 用药
                    if let med = event.medication, med.isNotEmpty {
                        cardRow(icon: "pills", title: "用药", value: med)
                    }

                    // 身体感受
                    if let feeling = event.bodyFeeling, feeling.isNotEmpty {
                        cardRow(icon: "face.smiling", title: "身体感受", value: feeling)
                    }

                    // 标签
                    if event.tags.isNotEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("标签").font(HealthFont.headline)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 6) {
                                ForEach(event.tags, id: \.self) { tag in
                                    Text(tag)
                                        .font(HealthFont.caption)
                                        .foregroundColor(HealthColor.primary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(HealthColor.primary.opacity(0.1))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // 附件
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("附件").font(HealthFont.headline)
                            Spacer()
                        }
                        if event.attachmentIDs.isEmpty {
                            HStack {
                                Image(systemName: "photo.on.rectangle")
                                    .foregroundColor(HealthColor.textTertiary)
                                Text("暂无附件")
                                    .font(HealthFont.caption)
                                    .foregroundColor(HealthColor.textTertiary)
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding()
            }
            .background(HealthColor.background)
            .navigationTitle("事件详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                if let members = try? await FamilyMemberRepositoryImpl().fetchAll() {
                    familyMembers = members
                }
            }
        }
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

    private func detailRow(_ title: String, value: String?) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
                .frame(width: 60, alignment: .leading)
            Text(value ?? "未记录")
                .font(HealthFont.subheadline)
                .foregroundColor(value != nil ? HealthColor.textPrimary : HealthColor.textTertiary)
            Spacer()
        }
    }

    private func cardRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(HealthColor.primary)
            Text(title)
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
            Text(value)
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textPrimary)
            Spacer()
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
