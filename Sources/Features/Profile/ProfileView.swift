import SwiftUI

struct ProfileView: View {
    @State private var viewModel = ProfileViewModel()
    @State private var showSaveToast = false
    @State private var saveToastTask: Task<Void, Never>?

    var body: some View {
        ZStack(alignment: .bottom) {
            Form {
                // MARK: - Basic Info
                Section {
                    HStack {
                        Text("姓名")
                        Spacer()
                        TextField("请输入姓名", text: $viewModel.name)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(HealthColor.textSecondary)
                    }

                    DatePicker("出生日期", selection: Binding(
                        get: { viewModel.dateOfBirth ?? Calendar.current.date(byAdding: .year, value: -30, to: Date())! },
                        set: { viewModel.dateOfBirth = $0 }
                    ), displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "zh_CN"))

                    Picker("性别", selection: $viewModel.biologicalSex) {
                        ForEach(BiologicalSex.allCases, id: \.self) { sex in
                            Text(sex.rawValue).tag(sex)
                        }
                    }

                    Picker("血型", selection: $viewModel.bloodType) {
                        ForEach(BloodType.allCases, id: \.self) { bt in
                            Text(bt.rawValue).tag(bt)
                        }
                    }
                } header: {
                    Text("基本信息")
                }

                // MARK: - Body Measurements
                Section {
                    HStack {
                        Text("身高")
                        Spacer()
                        TextField("0", text: $viewModel.heightString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(HealthColor.textSecondary)
                        Text("cm")
                            .foregroundColor(HealthColor.textTertiary)
                    }

                    HStack {
                        Text("体重")
                        Spacer()
                        TextField("0", text: $viewModel.weightString)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(HealthColor.textSecondary)
                        Text("kg")
                            .foregroundColor(HealthColor.textTertiary)
                    }

                    if let bmi = viewModel.bmi {
                        HStack {
                            Text("BMI")
                            Spacer()
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(bmiColor(bmi))
                                    .frame(width: 8, height: 8)
                                Text(String(format: "%.1f", bmi))
                                    .foregroundColor(bmiColor(bmi))
                                    .fontWeight(.medium)
                                Text(bmiLabel(bmi))
                                    .font(HealthFont.caption)
                                    .foregroundColor(HealthColor.textTertiary)
                            }
                        }
                    }
                } header: {
                    Text("身体指标")
                } footer: {
                    Text("BMI 和身体指标将用于健康趋势基线分析")
                }

                // MARK: - Medical History
                Section {
                    if viewModel.medicalHistory.isEmpty {
                        Text("暂无记录")
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textTertiary)
                    } else {
                        ForEach(Array(viewModel.medicalHistory.enumerated()), id: \.offset) { index, item in
                            HStack {
                                Text(item)
                                    .font(HealthFont.subheadline)
                                Spacer()
                                Button {
                                    withAnimation { viewModel.removeHistory(at: index) }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(.red.opacity(0.6))
                                }
                            }
                        }
                    }

                    HStack {
                        TextField("如：高血压、糖尿病", text: $viewModel.newHistoryItem)
                            .font(HealthFont.subheadline)
                            .submitLabel(.done)
                        Button {
                            withAnimation {
                                viewModel.addHistory(viewModel.newHistoryItem)
                                viewModel.newHistoryItem = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(HealthColor.primary)
                        }
                        .disabled(viewModel.newHistoryItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("既往病史")
                }

                // MARK: - Allergies
                Section {
                    if viewModel.allergies.isEmpty {
                        Text("暂无记录")
                            .font(HealthFont.subheadline)
                            .foregroundColor(HealthColor.textTertiary)
                    } else {
                        ForEach(Array(viewModel.allergies.enumerated()), id: \.offset) { index, item in
                            HStack {
                                Text(item)
                                    .font(HealthFont.subheadline)
                                    .foregroundColor(HealthColor.critical)
                                Spacer()
                                Button {
                                    withAnimation { viewModel.removeAllergy(at: index) }
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(.red.opacity(0.6))
                                }
                            }
                        }
                    }

                    HStack {
                        TextField("如：青霉素、花粉", text: $viewModel.newAllergyItem)
                            .font(HealthFont.subheadline)
                            .submitLabel(.done)
                        Button {
                            withAnimation {
                                viewModel.addAllergy(viewModel.newAllergyItem)
                                viewModel.newAllergyItem = ""
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundColor(HealthColor.primary)
                        }
                        .disabled(viewModel.newAllergyItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } header: {
                    Text("过敏史")
                } footer: {
                    Text("就医摘要中将高亮展示过敏信息，帮助医生快速了解")
                }

                // Spacer so save toast doesn't cover last row
                Section {} footer: {
                    Color.clear.frame(height: 60)
                }
            }
            .navigationTitle("个人资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await handleSave() }
                    } label: {
                        if viewModel.isSaving {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .scaleEffect(0.8)
                                Text("保存中")
                                    .font(HealthFont.caption)
                            }
                        } else {
                            Text("保存")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(viewModel.isSaving)
                }
            }
            .alert("保存失败", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("好的") {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .task {
                await viewModel.load()
            }

            // MARK: - Save Toast
            if showSaveToast {
                toastBanner
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .background(HealthColor.background)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: showSaveToast)
    }

    // MARK: - Toast

    private var toastBanner: some View {
        HStack(spacing: HealthSpacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(.white)
            Text("个人资料已保存")
                .font(HealthFont.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
        }
        .padding(.horizontal, HealthSpacing.xl)
        .padding(.vertical, HealthSpacing.md)
        .background(HealthColor.excellent)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        .padding(.bottom, 40)
    }

    // MARK: - Actions

    private func handleSave() async {
        let generator = UINotificationFeedbackGenerator()
        await viewModel.save()

        if viewModel.errorMessage == nil {
            generator.notificationOccurred(.success)
            showSaveToast = true
            saveToastTask?.cancel()
            saveToastTask = Task {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation {
                    showSaveToast = false
                }
            }
        } else {
            generator.notificationOccurred(.error)
        }
    }

    // MARK: - Helpers

    private func bmiColor(_ bmi: Double) -> Color {
        switch bmi {
        case ..<18.5: return HealthColor.normal
        case 18.5..<24: return HealthColor.excellent
        case 24..<28: return HealthColor.poor
        default: return HealthColor.critical
        }
    }

    private func bmiLabel(_ bmi: Double) -> String {
        switch bmi {
        case ..<18.5: return "偏瘦"
        case 18.5..<24: return "正常"
        case 24..<28: return "偏重"
        default: return "肥胖"
        }
    }
}

#Preview {
    NavigationStack {
        ProfileView()
    }
}
