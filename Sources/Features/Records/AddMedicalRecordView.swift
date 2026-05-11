import SwiftUI
import VisionKit
import PhotosUI

struct AddMedicalRecordView: View {
    var prefetchedMembers: [FamilyMember] = []
    var onSave: ((MedicalRecord) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var familyMembers: [FamilyMember] = []
    @State private var selectedMemberIndex = 0
    @State private var showDocumentScanner = false
    @State private var showPhotoPicker = false
    @State private var showManualEntry = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var recognizedRecord: MedicalRecord?

    var body: some View {
        NavigationStack {
            VStack(spacing: HealthSpacing.xl) {
                if isLoading {
                    Spacer()
                    ProgressView("正在识别报告...")
                        .padding()
                    Text("请稍候，正在本地处理")
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textTertiary)
                    Spacer()
                } else if let record = recognizedRecord {
                    recognizedContentView(record)
                } else {
                    inputMethodView
                }
            }
            .padding()
            .background(HealthColor.background)
            .navigationTitle("添加病例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }

                if recognizedRecord != nil {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("保存") {
                            if let record = recognizedRecord {
                                onSave?(record)
                                dismiss()
                            }
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
            .fullScreenCover(isPresented: $showDocumentScanner) {
                DocumentScannerView { images in
                    if let firstImage = images.first,
                       let imageData = firstImage.jpegData(compressionQuality: 0.8) {
                        Task { await processImage(imageData) }
                    }
                }
            }
            .onChange(of: selectedPhoto) { _, newValue in
                guard let item = newValue else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await processImage(data)
                    }
                }
            }
        }
    }

    // MARK: - Input Method Selection

    private var inputMethodView: some View {
        VStack(spacing: HealthSpacing.xxl) {
            Spacer()

            Image(systemName: "doc.text.below.ecg")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.primary)

            Text("选择导入方式")
                .font(HealthFont.title2)
                .foregroundColor(HealthColor.textPrimary)

            VStack(spacing: HealthSpacing.md) {
                importButton(
                    title: "拍照扫描",
                    subtitle: "使用相机拍摄医疗报告，自动识别",
                    icon: "camera.fill",
                    color: HealthColor.primary
                ) {
                    showDocumentScanner = true
                }

                importButton(
                    title: "从相册导入",
                    subtitle: "从相册选择已有报告图片",
                    icon: "photo.on.rectangle",
                    color: .purple
                ) {
                    showPhotoPicker = true
                }

                importButton(
                    title: "手动录入",
                    subtitle: "手动输入检查结果和指标",
                    icon: "square.and.pencil",
                    color: .orange
                ) {
                    showManualEntry = true
                }
            }

            Spacer()

            // Privacy notice
            HStack(spacing: 4) {
                Image(systemName: "lock.shield")
                    .font(.caption2)
                Text("所有识别在本地完成，数据不会上传")
                    .font(HealthFont.caption2)
            }
            .foregroundColor(HealthColor.textTertiary)
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhoto, matching: .images)
        .sheet(isPresented: $showManualEntry) {
            ManualEntryView(familyMembers: familyMembers) { record in
                recognizedRecord = record
                showManualEntry = false
            }
        }
        .task {
            await loadFamilyMembers()
        }
    }

    private func loadFamilyMembers() async {
        if prefetchedMembers.isNotEmpty {
            familyMembers = prefetchedMembers
        }
        if let members = try? await FamilyMemberRepositoryImpl().fetchAll() {
            familyMembers = members
        }
    }

    // Family member computed helpers
    private var selectedFamilyMemberID: UUID? {
        guard familyMembers.isNotEmpty,
              selectedMemberIndex > 0,
              selectedMemberIndex <= familyMembers.count else { return nil }
        return familyMembers[selectedMemberIndex - 1].id
    }

    private var memberOptions: [String] {
        ["不归属任何成员"] + familyMembers.map { "\($0.relationship.rawValue) - \($0.name)" }
    }

    // MARK: - Recognized Content

    private func recognizedContentView(_ record: MedicalRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HealthSpacing.lg) {
                // Family member picker
                if familyMembers.isNotEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("归属成员").font(HealthFont.headline)
                        Picker("归属", selection: $selectedMemberIndex) {
                            ForEach(0..<memberOptions.count, id: \.self) { i in
                                Text(memberOptions[i]).tag(i)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                // Success banner
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(HealthColor.excellent)
                    Text("识别完成")
                        .font(HealthFont.headline)
                        .foregroundColor(HealthColor.excellent)
                    Spacer()
                }
                .padding()
                .background(HealthColor.excellent.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))

                // Hospital
                infoField("医院", value: record.hospitalName ?? "未识别")

                // Date
                infoField("检查日期", value: record.examinationDate.formatted("yyyy年M月d日"))

                // Type
                infoField("检查类型", value: record.examinationType ?? "未识别")

                // Indicators
                if record.indicators.isNotEmpty {
                    VStack(alignment: .leading, spacing: HealthSpacing.sm) {
                        Text("识别指标 (\(record.indicators.count)项)")
                            .font(HealthFont.headline)
                            .foregroundColor(HealthColor.textPrimary)

                        ForEach(record.indicators) { indicator in
                            HStack {
                                Text(indicator.name)
                                    .font(HealthFont.subheadline)
                                Spacer()
                                Text(indicator.formattedValue)
                                    .font(HealthFont.subheadline)
                                    .foregroundColor(indicator.isAbnormal ? HealthColor.critical : HealthColor.textPrimary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                // Conclusion
                if let conclusion = record.doctorConclusion {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("结论")
                            .font(HealthFont.headline)
                            .foregroundColor(HealthColor.textPrimary)
                        Text(conclusion)
                            .font(HealthFont.body)
                            .foregroundColor(HealthColor.textSecondary)
                    }
                }

                // Note: user can edit
                Text("保存后可编辑和补充信息")
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textTertiary)
            }
        }
    }

    // MARK: - Helpers

    private func importButton(
        title: String,
        subtitle: String,
        icon: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: HealthSpacing.md) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(color)
                    .frame(width: 44, height: 44)
                    .background(color.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(HealthFont.subheadline)
                        .foregroundColor(HealthColor.textPrimary)
                    Text(subtitle)
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textTertiary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(HealthColor.textTertiary)
            }
            .padding()
            .background(HealthColor.secondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: HealthRadius.lg))
        }
    }

    private func infoField(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(HealthFont.caption)
                .foregroundColor(HealthColor.textTertiary)
            Text(value)
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textPrimary)
        }
    }

    // MARK: - Processing

    private func processImage(_ imageData: Data) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let ocrResult = try await OCRService.shared.recognizeText(from: imageData)
            let parsed = OCRResultParser.parse(ocrResult)

            recognizedRecord = MedicalRecord(
                familyMemberID: selectedFamilyMemberID,
                hospitalName: parsed.hospitalName,
                examinationDate: parsed.examinationDate ?? Date(),
                examinationType: parsed.examinationType,
                doctorConclusion: parsed.conclusion,
                indicators: parsed.indicators,
                tags: parsed.tags
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Document Scanner

struct DocumentScannerView: UIViewControllerRepresentable {
    let onScan: ([UIImage]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan)
    }

    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onScan: ([UIImage]) -> Void

        init(onScan: @escaping ([UIImage]) -> Void) {
            self.onScan = onScan
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var images: [UIImage] = []
            for i in 0..<scan.pageCount {
                images.append(scan.imageOfPage(at: i))
            }
            onScan(images)
            controller.dismiss(animated: true)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            controller.dismiss(animated: true)
        }
    }
}

// MARK: - Exam Presets

struct ExamPreset {
    let name: String
    let unit: String
    let referenceRange: String
}

struct ExamPresets {
    static let all: [String: [ExamPreset]] = [
        "血常规": [
            ExamPreset(name: "白细胞 WBC", unit: "10^9/L", referenceRange: "3.5-9.5"),
            ExamPreset(name: "红细胞 RBC", unit: "10^12/L", referenceRange: "4.3-5.8"),
            ExamPreset(name: "血红蛋白 HGB", unit: "g/L", referenceRange: "130-175"),
            ExamPreset(name: "血小板 PLT", unit: "10^9/L", referenceRange: "125-350"),
            ExamPreset(name: "中性粒细胞 NEUT", unit: "%", referenceRange: "40-75"),
        ],
        "尿常规": [
            ExamPreset(name: "pH值", unit: "", referenceRange: "4.5-8.0"),
            ExamPreset(name: "尿蛋白 PRO", unit: "", referenceRange: "阴性"),
            ExamPreset(name: "尿糖 GLU", unit: "mmol/L", referenceRange: "0-0.8"),
            ExamPreset(name: "尿胆原 UBG", unit: "μmol/L", referenceRange: "3.2-16"),
        ],
        "肝功能": [
            ExamPreset(name: "谷丙转氨酶 ALT", unit: "U/L", referenceRange: "9-50"),
            ExamPreset(name: "谷草转氨酶 AST", unit: "U/L", referenceRange: "15-40"),
            ExamPreset(name: "总蛋白 TP", unit: "g/L", referenceRange: "65-85"),
            ExamPreset(name: "白蛋白 ALB", unit: "g/L", referenceRange: "40-55"),
            ExamPreset(name: "总胆红素 TBIL", unit: "μmol/L", referenceRange: "3.4-17.1"),
        ],
        "肾功能": [
            ExamPreset(name: "肌酐 Cr", unit: "μmol/L", referenceRange: "62-115"),
            ExamPreset(name: "尿素氮 BUN", unit: "mmol/L", referenceRange: "2.9-8.2"),
            ExamPreset(name: "尿酸 UA", unit: "μmol/L", referenceRange: "208-428"),
        ],
        "血脂": [
            ExamPreset(name: "总胆固醇 TC", unit: "mmol/L", referenceRange: "3.1-5.7"),
            ExamPreset(name: "甘油三酯 TG", unit: "mmol/L", referenceRange: "0.4-1.7"),
            ExamPreset(name: "高密度脂蛋白 HDL-C", unit: "mmol/L", referenceRange: "1.0-1.9"),
            ExamPreset(name: "低密度脂蛋白 LDL-C", unit: "mmol/L", referenceRange: "0-3.4"),
        ],
        "血糖": [
            ExamPreset(name: "空腹血糖 FBG", unit: "mmol/L", referenceRange: "3.9-6.1"),
            ExamPreset(name: "餐后2h血糖 PBG", unit: "mmol/L", referenceRange: "3.9-7.8"),
            ExamPreset(name: "糖化血红蛋白 HbA1c", unit: "%", referenceRange: "4.0-6.0"),
        ],
    ]

    static let examTypes: [String] = [
        "血常规", "尿常规", "肝功能", "肾功能", "血脂", "血糖",
        "心电图", "B超", "CT", "X光", "核磁共振", "体检报告", "门诊病历", "其他"
    ]

    static func presetIndicators(for type: String) -> [EditableIndicator] {
        guard let presets = all[type] else { return [] }
        return presets.map { p in
            EditableIndicator(name: p.name, unit: p.unit, referenceRange: p.referenceRange)
        }
    }
}

// MARK: - Manual Entry View

struct ManualEntryView: View {
    var familyMembers: [FamilyMember] = []
    var onSave: ((MedicalRecord) -> Void)?

    @Environment(\.dismiss) private var dismiss

    @State private var hospitalName = ""
    @State private var examinationDate = Date()
    @State private var examinationType = ""
    @State private var doctorConclusion = ""
    @State private var notes = ""
    @State private var tags: [String] = []
    @State private var newTag = ""

    // Family member selection
    @State private var selectedMemberIndex = 0
    @State private var loadedMembers: [FamilyMember] = []

    // Lab indicators
    @State private var indicators: [EditableIndicator] = []

    private var memberOptions: [String] {
        ["不归属任何成员"] + loadedMembers.map { "\($0.relationship.rawValue) - \($0.name)" }
    }

    private var selectedFamilyMemberID: UUID? {
        guard loadedMembers.isNotEmpty,
              selectedMemberIndex > 0,
              selectedMemberIndex <= loadedMembers.count else { return nil }
        return loadedMembers[selectedMemberIndex - 1].id
    }

    var body: some View {
        NavigationStack {
            Form {
                // Family member
                if loadedMembers.isNotEmpty {
                    Section("归属成员") {
                        Picker("选择家庭成员", selection: $selectedMemberIndex) {
                            ForEach(0..<memberOptions.count, id: \.self) { i in
                                Text(memberOptions[i]).tag(i)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                // Basic info
                Section("基本信息") {
                    TextField("医院名称（如：北京协和医院）", text: $hospitalName)

                    DatePicker("检查日期", selection: $examinationDate, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "zh_CN"))

                    Picker("检查类型", selection: $examinationType) {
                        Text("请选择检查类型").tag("")
                        ForEach(ExamPresets.examTypes, id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: examinationType) { _, newType in
                        if !newType.isEmpty, ExamPresets.all[newType] != nil {
                            indicators = ExamPresets.presetIndicators(for: newType)
                        }
                    }
                }

                // Lab indicators
                Section {
                    if indicators.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "list.bullet.clipboard")
                                .font(.title2)
                                .foregroundColor(HealthColor.textTertiary)
                            Text("选择检查类型后自动填入常见指标")
                                .font(HealthFont.caption)
                                .foregroundColor(HealthColor.textTertiary)
                            Text("也可手动添加自定义指标")
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    } else {
                        ForEach($indicators) { $indicator in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline) {
                                    // Indicator name (read-only if from preset)
                                    Text(indicator.name)
                                        .font(HealthFont.subheadline)
                                        .foregroundColor(HealthColor.textPrimary)

                                    Spacer()

                                    // Value input
                                    TextField("数值", text: $indicator.valueString)
                                        .keyboardType(.decimalPad)
                                        .multilineTextAlignment(.trailing)
                                        .frame(width: 80)
                                        .font(HealthFont.subheadline.monospacedDigit())

                                    // Unit (read-only from preset)
                                    if !indicator.unit.isEmpty {
                                        Text(indicator.unit)
                                            .font(HealthFont.caption)
                                            .foregroundColor(HealthColor.textSecondary)
                                            .frame(width: 60, alignment: .leading)
                                    }
                                }

                                HStack {
                                    Text(indicator.referenceRange.isEmpty
                                         ? "参考范围：--"
                                         : "参考范围：\(indicator.referenceRange)")
                                        .font(HealthFont.caption2)
                                        .foregroundColor(HealthColor.textTertiary)

                                    Spacer()

                                    // Auto-check if value is in range
                                    if let val = Double(indicator.valueString),
                                       !indicator.referenceRange.isEmpty {
                                        let abnormal = checkIfAbnormal(val, range: indicator.referenceRange)
                                        Circle()
                                            .fill(abnormal ? HealthColor.critical : HealthColor.excellent)
                                            .frame(width: 8, height: 8)
                                    }

                                    Button {
                                        if let idx = indicators.firstIndex(where: { $0.id == indicator.id }) {
                                            indicators.remove(at: idx)
                                        }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(HealthColor.textTertiary)
                                    }
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }

                    Button {
                        indicators.append(EditableIndicator())
                    } label: {
                        Label("添加自定义指标", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("检查指标\(indicators.isNotEmpty ? " (\(indicators.count))" : "")")
                }

                // Conclusion
                Section("医生结论") {
                    TextEditor(text: $doctorConclusion)
                        .frame(minHeight: 80)
                        .overlay(alignment: .topLeading) {
                            if doctorConclusion.isEmpty {
                                Text("如有医生诊断结论，请在此录入...")
                                    .foregroundColor(HealthColor.textTertiary)
                                    .padding(.top, 8)
                                    .padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                }

                // Tags
                Section {
                    if tags.isNotEmpty {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                HStack(spacing: 4) {
                                    Text(tag).font(HealthFont.caption)
                                    Button { tags.removeAll { $0 == tag } } label: {
                                        Image(systemName: "xmark.circle.fill").font(.caption2)
                                    }
                                }
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(HealthColor.primary.opacity(0.1))
                                .clipShape(Capsule())
                            }
                        }
                    }
                    HStack {
                        TextField("添加标签", text: $newTag)
                        Button("添加") {
                            let t = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !t.isEmpty, !tags.contains(t) { tags.append(t); newTag = "" }
                        }
                        .disabled(newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: { Text("标签") }

                // Notes
                Section("备注") {
                    TextEditor(text: $notes).frame(minHeight: 60)
                }
            }
            .navigationTitle("手动录入")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("确认添加") { saveEntry() }.fontWeight(.semibold)
                }
            }
            .task {
                await loadMembers()
            }
        }
    }

    private func loadMembers() async {
        if familyMembers.isNotEmpty {
            loadedMembers = familyMembers
        }
        if let members = try? await FamilyMemberRepositoryImpl().fetchAll() {
            loadedMembers = members
        }
    }

    private func saveEntry() {
        let labIndicators = indicators.compactMap { indicator -> LabIndicator? in
            guard !indicator.name.isEmpty, let value = Double(indicator.valueString) else { return nil }
            let isAbnormal = checkIfAbnormal(value, range: indicator.referenceRange)
            return LabIndicator(
                name: indicator.name,
                value: value,
                unit: indicator.unit.isEmpty ? nil : indicator.unit,
                referenceRange: indicator.referenceRange.isEmpty ? nil : indicator.referenceRange,
                isAbnormal: isAbnormal,
                date: examinationDate
            )
        }

        var allTags = tags
        if !examinationType.isEmpty, !allTags.contains(examinationType) {
            allTags.insert(examinationType, at: 0)
        }

        let record = MedicalRecord(
            familyMemberID: selectedFamilyMemberID,
            hospitalName: hospitalName.isEmpty ? nil : hospitalName,
            examinationDate: examinationDate,
            examinationType: examinationType.isEmpty ? nil : examinationType,
            doctorConclusion: doctorConclusion.isEmpty ? nil : doctorConclusion,
            indicators: labIndicators,
            notes: notes.isEmpty ? nil : notes,
            tags: allTags
        )
        onSave?(record)
        dismiss()
    }

    private func checkIfAbnormal(_ value: Double, range: String) -> Bool {
        let parts = range.components(separatedBy: CharacterSet(charactersIn: "-~"))
        guard parts.count == 2,
              let lower = Double(parts[0].trimmingCharacters(in: .whitespaces)),
              let upper = Double(parts[1].trimmingCharacters(in: .whitespaces)) else {
            return false
        }
        return value < lower || value > upper
    }
}

struct EditableIndicator: Identifiable {
    let id = UUID()
    var name = ""
    var valueString = ""
    var unit = ""
    var referenceRange = ""
}

#Preview {
    AddMedicalRecordView()
}
