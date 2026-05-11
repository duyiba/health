import SwiftUI

@main
struct HealthArchiveApp: App {
    @StateObject private var securityManager = SecurityManager.shared
    @State private var showLockScreen = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showLockScreen {
                    LockScreenView {
                        Task {
                            let success = await securityManager.authenticate()
                            if success {
                                showLockScreen = false
                            }
                        }
                    }
                } else {
                    AppTabView()
                }
            }
            .onAppear {
                handleAppLaunch()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                // Lock when going to background
                if securityManager.isBiometricsEnabled {
                    securityManager.lock()
                    showLockScreen = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                // Require auth when coming to foreground
                if securityManager.isBiometricsEnabled && !securityManager.isUnlocked {
                    showLockScreen = true
                }
            }
        }
    }

    private func handleAppLaunch() {
        // Request HealthKit authorization on first launch
        Task {
            let _ = try? await HealthKitManager.shared.requestAuthorization()
        }

        // Perform initial sync if needed
        Task {
            let syncService = DependencyContainer.shared.syncService
            if syncService.shouldSync {
                try? await syncService.syncAll()
            }
        }
    }
}

// MARK: - Lock Screen

struct LockScreenView: View {
    let onAuthenticate: () -> Void

    var body: some View {
        VStack(spacing: HealthSpacing.xxl) {
            Spacer()

            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundColor(HealthColor.primary)

            Text("健康档案")
                .font(HealthFont.largeTitle)
                .foregroundColor(HealthColor.textPrimary)

            Text("需要\(SecurityManager.shared.biometricTypeName)解锁")
                .font(HealthFont.subheadline)
                .foregroundColor(HealthColor.textSecondary)

            Button {
                onAuthenticate()
            } label: {
                HStack {
                    Image(systemName: SecurityManager.shared.biometricType == .faceID ? "faceid" : "touchid")
                        .font(.title2)
                    Text("解锁")
                        .font(HealthFont.headline)
                }
                .padding(.horizontal, 48)
                .padding(.vertical, 14)
                .background(HealthColor.primary)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: HealthRadius.md))
            }
            .padding(.top, HealthSpacing.lg)

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(HealthColor.background)
    }
}

// MARK: - App Tab View

struct AppTabView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("概览", systemImage: "heart.text.square")
                }

            AnalysisView()
                .tabItem {
                    Label("趋势", systemImage: "chart.line.uptrend.xyaxis")
                }

            MedicalRecordListView()
                .tabItem {
                    Label("病例", systemImage: "doc.text.below.ecg")
                }

            FamilyListView()
                .tabItem {
                    Label("家庭", systemImage: "person.2.circle")
                }

            ClinicSummaryView()
                .tabItem {
                    Label("就医", systemImage: "cross.case")
                }

            TimelineView()
                .tabItem {
                    Label("时间线", systemImage: "clock.arrow.circlepath")
                }

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gear")
                }
        }
        .tint(HealthColor.primary)
    }
}
