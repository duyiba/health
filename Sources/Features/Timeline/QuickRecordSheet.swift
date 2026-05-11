import SwiftUI

/// 快速记录 Sheet — 像记笔记一样记录身体情况
struct QuickRecordSheet: View {
    var onSave: ((HealthEvent) -> Void)?
    @Environment(\.dismiss) private var dismiss

    @State private var inputText = ""
    @State private var isProcessing = false
    @State private var parsedEvent: HealthNLPParser.ParsedEvent?
    @State private var showResult = false

    // 家庭成员
    @State private var familyMembers: [FamilyMember] = []
    @State private var selectedMemberIndex = 0

    // 第二层补充字段
    @State private var hospital = ""
    @State private var department = ""
    @State private var selectedCheckupType = ""
    @State private var selectedEventType: HealthEventType = .unknown
    @State private var resultSummary = ""
    @State private var medication = ""
    @State private var bodyFeeling = ""
    @State private var doctorAdvice = ""

    private let checkupTypeOptions: [String] = [
        "", "血常规", "尿常规", "肝功能", "肾功能", "血脂", "血糖",
        "心电图", "B超", "CT", "X光", "核磁共振", "体检报告", "门诊病历", "其他"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if showResult, let parsed = parsedEvent {
                    structuredSupplementView(parsed)
                } else {
                    quickInputView
                }
            }
            .background(HealthColor.background)
            .navigationTitle(showResult ? "补充详情" : "快速记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if showResult {
                        Button("返回") { withAnimation { showResult = false } }
                    } else {
                        Button("取消") { dismiss() }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if showResult {
                        Button("保存") { saveEvent() }
                            .fontWeight(.semibold)
                    } else {
                        Button("下一步") { parseInput() }
                            .fontWeight(.semibold)
                            .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty || isProcessing)
                    }
                }
            }
            .task {
                await loadFamilyMembers()
            }
        }
    }

    // MARK: - 加载家庭成员

    private func loadFamilyMembers() async {
        if let members = try? await FamilyMemberRepositoryImpl().fetchAll() {
            familyMembers = members
        }
    }

    private var memberOptions: [String] {
        ["不归属任何成员"] + familyMembers.map { "\($0.relationship.rawValue) - \($0.name)" }
    }

    private var selectedFamilyMemberID: UUID? {
        guard familyMembers.isNotEmpty,
              selectedMemberIndex > 0,
              selectedMemberIndex <= familyMembers.count else { return nil }
        return familyMembers[selectedMemberIndex - 1].id
    }

    // MARK: - 第一层：快速输入

    private var quickInputView: some View {
        VStack(spacing: 16) {
            TextEditor(text: $inputText)
                .font(.body)
                .foregroundColor(HealthColor.textPrimary)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .frame(maxHeight: 200)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .overlay(alignment: .topLeading) {
                    if inputText.isEmpty {
                        Text("描述一下您的身体情况...")
                            .font(.body)
                            .foregroundColor(HealthColor.textTertiary)
                            .padding(.top, 16)
                            .padding(.leading, 20)
                            .allowsHitTesting(false)
                    }
                }

            VStack(alignment: .leading, spacing: 8) {
                Text("试试这样写：")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)

                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        inputText = suggestion
                    } label: {
                        Text("「\(suggestion)」")
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: "lock.shield")
                    .font(.caption2)
                Text("所有分析在本地完成，数据不会上传")
                    .font(HealthFont.caption2)
            }
            .foregroundColor(HealthColor.textTertiary)
            .padding(.bottom, 16)
        }
    }

    // MARK: - 第二层：结构化补充

    private func structuredSupplementView(_ parsed: HealthNLPParser.ParsedEvent) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 解析结果卡片
                parseResultCard(parsed)

                // 智能提示
                if let symptom = parsed.possibleSymptom {
                    suggestionCard(icon: "exclamationmark.triangle", title: "症状", value: symptom)
                }
                if let bodyPart = parsed.possibleBodyPart {
                    suggestionCard(icon: "figure.stand", title: "部位", value: bodyPart)
                }
                if let checkup = parsed.possibleCheckup {
                    suggestionCard(icon: "doc.text.magnifyingglass", title: "检查", value: checkup)
                }

                // 家庭成员选择
                if familyMembers.isNotEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("归属成员")
                            .font(HealthFont.headline)
                            .foregroundColor(HealthColor.textPrimary)

                        Picker("选择成员", selection: $selectedMemberIndex) {
                            ForEach(0..<memberOptions.count, id: \.self) { i in
                                Text(memberOptions[i]).tag(i)
                            }
                        }
                        .pickerStyle(.menu)
                        .padding(10)
                        .background(Color(.systemGray5))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // 事件类型选择
                VStack(alignment: .leading, spacing: 8) {
                    Text("事件类型")
                        .font(HealthFont.headline)
                        .foregroundColor(HealthColor.textPrimary)

                    Picker("选择类型", selection: $selectedEventType) {
                        ForEach(HealthEventType.allCases, id: \.self) { type in
                            HStack {
                                Image(systemName: type.iconName)
                                Text(type.displayName)
                            }.tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(10)
                    .background(Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // 检查类型选择
                VStack(alignment: .leading, spacing: 8) {
                    Text("检查类型")
                        .font(HealthFont.headline)
                        .foregroundColor(HealthColor.textPrimary)

                    Picker("选择检查类型", selection: $selectedCheckupType) {
                        ForEach(checkupTypeOptions, id: \.self) { type in
                            Text(type.isEmpty ? "不选择" : type).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(10)
                    .background(Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // 补充信息字段
                VStack(alignment: .leading, spacing: 12) {
                    Text("补充信息（可选）")
                        .font(HealthFont.headline)
                        .foregroundColor(HealthColor.textPrimary)

                    optionalField("医院", text: $hospital)
                    optionalField("科室", text: $department)
                    optionalField("检查结果", text: $resultSummary)
                    optionalField("用药情况", text: $medication)
                    optionalField("身体感受", text: $bodyFeeling)
                    optionalField("医生建议", text: $doctorAdvice)
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
        }
        .onChange(of: parsedEvent) { _, newParsed in
            guard let p = newParsed else { return }
            selectedEventType = p.type
            if let checkup = p.possibleCheckup, checkupTypeOptions.contains(checkup) {
                selectedCheckupType = checkup
            }
        }
    }

    private func parseResultCard(_ parsed: HealthNLPParser.ParsedEvent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "sparkle.magnifyingglass")
                    .foregroundColor(HealthColor.primary)
                Text("智能识别结果")
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textPrimary)
                Spacer()
                Text(parsed.type.displayName)
                    .font(HealthFont.caption)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(typeColor(parsed.type))
                    .clipShape(Capsule())
            }

            Text(HealthNLPParser.generateStructuredSummary(from: parsed))
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textSecondary)

            if parsed.tags.isNotEmpty {
                HStack(spacing: 4) {
                    ForEach(parsed.tags.prefix(5), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10))
                            .foregroundColor(HealthColor.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(HealthColor.primary.opacity(0.1))
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func suggestionCard(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(HealthColor.primary)
                .frame(width: 32, height: 32)
                .background(HealthColor.primary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(HealthFont.caption).foregroundColor(HealthColor.textTertiary)
                Text(value).font(HealthFont.subheadline).foregroundColor(HealthColor.textPrimary)
            }
            Spacer()
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func optionalField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
            TextField("可选", text: text)
                .font(HealthFont.subheadline)
                .textFieldStyle(.plain)
                .padding(10)
                .background(Color(.systemGray5))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    // MARK: - Actions

    private func parseInput() {
        isProcessing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            parsedEvent = HealthNLPParser.parse(inputText)
            isProcessing = false
            withAnimation { showResult = true }
        }
    }

    private func saveEvent() {
        guard let parsed = parsedEvent else { return }

        var event = HealthEvent.quick(summary: inputText, type: selectedEventType)
        event.tags = parsed.tags
        event.familyMemberID = selectedFamilyMemberID

        if hospital.isNotEmpty { event.hospital = hospital }
        if department.isNotEmpty { event.department = department }
        if selectedCheckupType.isNotEmpty { event.checkupType = selectedCheckupType }
        if resultSummary.isNotEmpty { event.resultSummary = resultSummary }
        if medication.isNotEmpty { event.medication = medication }
        if bodyFeeling.isNotEmpty { event.bodyFeeling = bodyFeeling }
        if doctorAdvice.isNotEmpty { event.doctorAdvice = doctorAdvice }
        event.eventDate = parsed.possibleDate ?? Date()
        event.title = parsed.title

        onSave?(event)
    }

    private func typeColor(_ type: HealthEventType) -> Color {
        switch type {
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

    private let suggestions = [
        "最近总是失眠",
        "今天去医院做了胃镜",
        "开始吃降压药了",
        "最近胸闷，活动后加重",
        "做了年度体检，一切正常",
        "腰疼好几天了，贴了膏药"
    ]
}
