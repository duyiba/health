import SwiftUI
import LocalAuthentication

struct SettingsView: View {
    @State private var isBiometricsEnabled = SecurityManager.shared.isBiometricsEnabled
    @State private var isiCloudSyncEnabled = CoreDataStack.shared.isiCloudSyncEnabled
    @State private var showExportSheet = false

    var body: some View {
        NavigationStack {
            List {
                // Profile
                Section("个人资料") {
                    NavigationLink {
                        ProfileView()
                    } label: {
                        HStack {
                            Image(systemName: "person.circle")
                                .foregroundColor(HealthColor.primary)
                            Text("基本信息与健康档案")
                            Spacer()
                        }
                    }
                }

                // Privacy & Security
                Section("隐私与安全") {
                    Toggle(isOn: $isBiometricsEnabled) {
                        HStack {
                            Image(systemName: "faceid")
                                .foregroundColor(HealthColor.primary)
                            Text(SecurityManager.shared.biometricTypeName + " 解锁")
                        }
                    }
                    .onChange(of: isBiometricsEnabled) { _, newValue in
                        SecurityManager.shared.isBiometricsEnabled = newValue
                    }

                    NavigationLink {
                        privacyDetailView
                    } label: {
                        HStack {
                            Image(systemName: "hand.raised")
                                .foregroundColor(HealthColor.primary)
                            Text("数据隐私说明")
                        }
                    }
                }

                // Data Management
                Section("数据管理") {
                    Toggle(isOn: $isiCloudSyncEnabled) {
                        HStack {
                            Image(systemName: "icloud")
                                .foregroundColor(HealthColor.primary)
                            Text("iCloud 私有同步")
                        }
                    }
                    .onChange(of: isiCloudSyncEnabled) { _, newValue in
                        CoreDataStack.shared.isiCloudSyncEnabled = newValue
                    }

                    Button {
                        showExportSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                                .foregroundColor(HealthColor.primary)
                            Text("导出所有数据")
                            Spacer()
                        }
                    }

                    Button(role: .destructive) {
                        // Delete all data
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("清除所有数据")
                        }
                    }
                }

                // HealthKit
                Section("Apple 健康") {
                    NavigationLink {
                        Text("健康数据授权管理")
                    } label: {
                        HStack {
                            Image(systemName: "heart")
                                .foregroundColor(.pink)
                            Text("健康数据授权")
                        }
                    }
                }

                // About
                Section("关于") {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text("1.0.0 (Build 1)")
                            .foregroundColor(HealthColor.textTertiary)
                    }

                    NavigationLink {
                        aboutDetailView
                    } label: {
                        Text("关于健康档案")
                    }
                }

                // Legal
                Section("法律声明") {
                    Text("本App不提供医疗诊断或治疗建议。所有分析结果仅供参考，不替代专业医疗意见。使用本App前请阅读并同意用户协议和隐私政策。")
                        .font(HealthFont.caption)
                        .foregroundColor(HealthColor.textTertiary)
                }
            }
            .navigationTitle("设置")
        }
    }

    // MARK: - Privacy Detail

    private var privacyDetailView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HealthSpacing.lg) {
                Text("数据隐私承诺")
                    .font(HealthFont.title2)
                    .foregroundColor(HealthColor.textPrimary)

                privacyItem(
                    icon: "iphone",
                    title: "本地优先",
                    description: "所有健康数据默认仅存储在您的设备上。App开发者无法访问您的任何健康数据。"
                )

                privacyItem(
                    icon: "lock.shield",
                    title: "端到端加密",
                    description: "如启用iCloud同步，数据通过CloudKit端到端加密传输，Apple也无法读取。"
                )

                privacyItem(
                    icon: "xmark.circle",
                    title: "无第三方分享",
                    description: "我们不会将您的数据分享给任何第三方，包括分析服务、广告商或数据经纪商。"
                )

                privacyItem(
                    icon: "hand.raised",
                    title: "您控制数据",
                    description: "您可以随时导出或删除所有数据。删除操作不可撤销，数据将从设备中彻底清除。"
                )
            }
            .padding()
        }
        .background(HealthColor.background)
        .navigationTitle("数据隐私")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func privacyItem(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: HealthSpacing.md) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(HealthColor.primary)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(HealthFont.subheadline)
                    .foregroundColor(HealthColor.textPrimary)
                Text(description)
                    .font(HealthFont.caption)
                    .foregroundColor(HealthColor.textSecondary)
            }
        }
    }

    // MARK: - About Detail

    private var aboutDetailView: some View {
        VStack(spacing: HealthSpacing.lg) {
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.primary)

            Text("健康档案")
                .font(HealthFont.largeTitle)
                .foregroundColor(HealthColor.textPrimary)

            Text("个人健康数据管理与分析")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textSecondary)

            VStack(alignment: .leading, spacing: HealthSpacing.sm) {
                Text("功能")
                    .font(HealthFont.headline)
                    .foregroundColor(HealthColor.textPrimary)

                featureItem("病历电子化管理与OCR识别")
                featureItem("Apple健康数据整合与趋势分析")
                featureItem("本地规则引擎：身体状态评估")
                featureItem("就医辅助：医生版健康摘要")
                featureItem("Siri快捷指令支持")
            }
            .padding()
            .healthCardStyle()

            Spacer()
        }
        .padding()
        .background(HealthColor.background)
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func featureItem(_ text: String) -> some View {
        HStack(spacing: HealthSpacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption)
                .foregroundColor(HealthColor.excellent)
            Text(text)
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textSecondary)
        }
    }
}

#Preview {
    SettingsView()
}
