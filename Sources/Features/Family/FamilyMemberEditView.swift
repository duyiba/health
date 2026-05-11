import SwiftUI
import PhotosUI

struct FamilyMemberEditView: View {
    let member: FamilyMember?
    let onSave: (FamilyMember) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var relationship: FamilyRelationship = .other
    @State private var dateOfBirth: Date?
    @State private var gender: BiologicalSex = .male
    @State private var idCardNumber = ""
    @State private var socialSecurityNumber = ""
    @State private var phoneNumber = ""
    @State private var bloodType: BloodType = .unknown
    @State private var notes = ""
    @State private var medicalHistory: [String] = []
    @State private var allergies: [String] = []
    @State private var newHistoryItem = ""
    @State private var newAllergyItem = ""

    @State private var frontPhotoItem: PhotosPickerItem?
    @State private var backPhotoItem: PhotosPickerItem?
    @State private var frontPhotoData: Data?
    @State private var backPhotoData: Data?
    @State private var frontPhotoPath: String?
    @State private var backPhotoPath: String?

    @State private var showDeleteConfirm = false
    var onDelete: (() -> Void)?

    private let fileManager = FileManager.default

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Basic Info
                Section {
                    HStack {
                        Text("姓名")
                        Spacer()
                        TextField("必填", text: $name)
                            .multilineTextAlignment(.trailing)
                    }

                    Picker("关系", selection: $relationship) {
                        ForEach(FamilyRelationship.allCases, id: \.self) { r in
                            Text(r.displayName).tag(r)
                        }
                    }

                    DatePicker("出生日期", selection: Binding(
                        get: { dateOfBirth ?? Date() },
                        set: { dateOfBirth = $0 }
                    ), displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "zh_CN"))

                    Picker("性别", selection: $gender) {
                        ForEach(BiologicalSex.allCases, id: \.self) { s in
                            Text(s.rawValue).tag(s)
                        }
                    }

                    Picker("血型", selection: $bloodType) {
                        ForEach(BloodType.allCases, id: \.self) { bt in
                            Text(bt.rawValue).tag(bt)
                        }
                    }
                } header: {
                    Text("基本信息")
                }

                // MARK: - ID & Contact
                Section {
                    HStack {
                        Text("身份证号")
                        Spacer()
                        TextField("选填", text: $idCardNumber)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("社保卡号")
                        Spacer()
                        TextField("选填", text: $socialSecurityNumber)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("手机号")
                        Spacer()
                        TextField("选填", text: $phoneNumber)
                            .keyboardType(.phonePad)
                            .multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("证件信息")
                } footer: {
                    Text("身份证、社保卡和联系方式，方便就医时快速填写")
                }

                // MARK: - Medical History
                Section {
                    if medicalHistory.isEmpty {
                        Text("请添加既往病史，方便就医时医生了解")
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.textTertiary)
                    } else {
                        ForEach(Array(medicalHistory.enumerated()), id: \.offset) { index, item in
                            HStack {
                                Text(item).font(HealthFont.subheadline)
                                Spacer()
                                Button { medicalHistory.remove(at: index) } label: {
                                    Image(systemName: "minus.circle.fill").foregroundColor(.red.opacity(0.6))
                                }
                            }
                        }
                    }
                    HStack {
                        TextField("如：高血压、糖尿病", text: $newHistoryItem)
                            .font(HealthFont.subheadline)
                        Button {
                            let t = newHistoryItem.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !t.isEmpty, !medicalHistory.contains(t) {
                                withAnimation { medicalHistory.append(t) }
                                newHistoryItem = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill").foregroundColor(HealthColor.primary)
                        }
                        .disabled(newHistoryItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("既往病史\(medicalHistory.isNotEmpty ? " (\(medicalHistory.count))" : "")")
                } footer: {
                    Text("如高血压、糖尿病、手术史等，就医摘要中将体现")
                }

                // MARK: - Allergies
                Section {
                    if allergies.isEmpty {
                        Text("请添加药物或食物过敏史")
                            .font(HealthFont.caption)
                            .foregroundColor(HealthColor.textTertiary)
                    } else {
                        ForEach(Array(allergies.enumerated()), id: \.offset) { index, item in
                            HStack {
                                Text(item).font(HealthFont.subheadline).foregroundColor(HealthColor.critical)
                                Spacer()
                                Button { allergies.remove(at: index) } label: {
                                    Image(systemName: "minus.circle.fill").foregroundColor(.red.opacity(0.6))
                                }
                            }
                        }
                    }
                    HStack {
                        TextField("如：青霉素、花粉", text: $newAllergyItem)
                            .font(HealthFont.subheadline)
                        Button {
                            let t = newAllergyItem.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !t.isEmpty, !allergies.contains(t) {
                                withAnimation { allergies.append(t) }
                                newAllergyItem = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill").foregroundColor(HealthColor.primary)
                        }
                        .disabled(newAllergyItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("过敏史\(allergies.isNotEmpty ? " (\(allergies.count))" : "")")
                } footer: {
                    Text("就医摘要中将高亮展示，帮助医生预防用药风险")
                }

                // MARK: - ID Card Photos
                Section {
                    HStack(spacing: HealthSpacing.lg) {
                        VStack(spacing: HealthSpacing.xs) {
                            PhotosPicker(selection: $frontPhotoItem, matching: .images) {
                                idCardPhotoView(data: frontPhotoData, label: "人像面")
                            }
                            Text("人像面")
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                        }

                        VStack(spacing: HealthSpacing.xs) {
                            PhotosPicker(selection: $backPhotoItem, matching: .images) {
                                idCardPhotoView(data: backPhotoData, label: "国徽面")
                            }
                            Text("国徽面")
                                .font(HealthFont.caption2)
                                .foregroundColor(HealthColor.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, HealthSpacing.sm)
                } header: {
                    Text("身份证照片")
                } footer: {
                    Text("照片仅保存在本地，不会上传")
                }
                .onChange(of: frontPhotoItem) { _, newItem in
                    Task { await loadPhoto(newItem, isFront: true) }
                }
                .onChange(of: backPhotoItem) { _, newItem in
                    Task { await loadPhoto(newItem, isFront: false) }
                }

                // MARK: - Notes
                Section {
                    TextEditor(text: $notes)
                        .frame(minHeight: 60)
                } header: {
                    Text("备注")
                }
            }
            .navigationTitle(member == nil ? "添加成员" : "编辑成员")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        saveMember()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if member != nil {
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("删除该成员")
                            }
                            .font(HealthFont.subheadline)
                            .foregroundColor(.red)
                        }
                    }
                }
            }
            .alert("删除成员", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    onDelete?()
                    dismiss()
                }
            } message: {
                Text("确定要删除「\(name)」吗？\n相关的病例记录将保留但不再关联此成员。")
            }
            .onAppear {
                createPhotoDirectoryIfNeeded()
                if let member {
                    loadExisting(member)
                }
            }
        }
    }

    // MARK: - Photo View

    private func idCardPhotoView(data: Data?, label: String) -> some View {
        Group {
            if let data, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 130, height: 85)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(HealthColor.divider, lineWidth: 1)
                    )
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(HealthColor.secondaryBackground)
                    .frame(width: 130, height: 85)
                    .overlay(
                        VStack(spacing: 4) {
                            Image(systemName: "doc.text.viewfinder")
                                .font(.title3)
                                .foregroundColor(HealthColor.textTertiary)
                            Text(label)
                                .font(.system(size: 11))
                                .foregroundColor(HealthColor.textTertiary)
                        }
                    )
            }
        }
    }

    // MARK: - Actions

    private func loadExisting(_ member: FamilyMember) {
        name = member.name
        relationship = member.relationship
        dateOfBirth = member.dateOfBirth
        gender = member.gender ?? .male
        idCardNumber = member.idCardNumber ?? ""
        socialSecurityNumber = member.socialSecurityNumber ?? ""
        phoneNumber = member.phoneNumber ?? ""
        bloodType = member.bloodType ?? .unknown
        notes = member.notes ?? ""
        medicalHistory = member.medicalHistory
        allergies = member.allergies
        frontPhotoPath = member.idCardFrontPhotoPath
        backPhotoPath = member.idCardBackPhotoPath

        // Load existing photos
        if let path = member.idCardFrontPhotoPath,
           let data = try? Data(contentsOf: photoURL(for: path)) {
            frontPhotoData = data
        }
        if let path = member.idCardBackPhotoPath,
           let data = try? Data(contentsOf: photoURL(for: path)) {
            backPhotoData = data
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?, isFront: Bool) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
        let filename = "idcard_\(UUID().uuidString).jpg"
        let url = photoURL(for: filename)

        // Ensure directory exists
        createPhotoDirectoryIfNeeded()

        do {
            try data.write(to: url, options: .atomic)
            if isFront {
                frontPhotoData = data
                frontPhotoPath = filename
            } else {
                backPhotoData = data
                backPhotoPath = filename
            }
        } catch {
            print("Failed to save ID photo: \(error.localizedDescription)")
        }
    }

    private func createPhotoDirectoryIfNeeded() {
        let dir = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("family_photos")
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    private func photoURL(for filename: String) -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("family_photos/\(filename)")
    }

    private func saveMember() {
        let saved = FamilyMember(
            id: member?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            relationship: relationship,
            dateOfBirth: dateOfBirth,
            gender: gender,
            idCardNumber: idCardNumber.isEmpty ? nil : idCardNumber,
            socialSecurityNumber: socialSecurityNumber.isEmpty ? nil : socialSecurityNumber,
            phoneNumber: phoneNumber.isEmpty ? nil : phoneNumber,
            notes: notes.isEmpty ? nil : notes,
            medicalHistory: medicalHistory,
            allergies: allergies,
            bloodType: bloodType == .unknown ? nil : bloodType,
            idCardFrontPhotoPath: frontPhotoPath,
            idCardBackPhotoPath: backPhotoPath,
            createdAt: member?.createdAt ?? Date(),
            updatedAt: Date()
        )
        onSave(saved)
    }
}

#Preview {
    FamilyMemberEditView(member: nil) { _ in }
}
