import Foundation

/// Manual Dependency Injection container.
/// In a larger app, this would be replaced with a proper DI framework,
/// but for this privacy-first app, manual DI avoids 3rd party dependencies.
final class DependencyContainer: ObservableObject {
    static let shared = DependencyContainer()

    // MARK: - Core

    let coreDataStack: CoreDataStack
    let securityManager: SecurityManager

    // MARK: - Data Providers

    let healthKitProvider: any HealthKitProvider
    let ocrService: OCRServiceProtocol
    let pdfExporter: PDFExportProtocol

    // MARK: - Repositories

    let metricRepository: any HealthMetricRepository
    let medicalRecordRepository: any MedicalRecordRepository
    let bodyStateRepository: any BodyStateRepository

    // MARK: - Services

    let ruleEngine: RuleEngineProtocol
    let syncService: HealthKitSyncService

    // MARK: - New: Timelines & Events

    let eventRepository: any HealthEventRepository
    let attachmentRepository: any AttachmentRepository
    let medicationRecordRepository: any MedicationRecordRepository

    // MARK: - User State

    var userProfile: UserProfile {
        get async {
            // Load from CoreData or return default
            let context = coreDataStack.newBackgroundContext()
            return await context.perform {
                let request = CDUserProfileMO.fetchRequest()
                request.fetchLimit = 1
                if let mo = try? context.fetch(request).first {
                    return mo.toDomain()
                }
                return UserProfile()
            }
        }
    }

    private init() {
        // 1. Core infrastructure
        self.coreDataStack = CoreDataStack.shared
        self.securityManager = SecurityManager.shared

        // 2. Data providers
        self.healthKitProvider = HealthKitManager.shared
        self.ocrService = OCRService.shared
        self.pdfExporter = PDFExporter.shared

        // 3. Repositories
        self.metricRepository = HealthMetricRepositoryImpl(stack: coreDataStack)
        self.medicalRecordRepository = MedicalRecordRepositoryImpl(stack: coreDataStack)
        self.bodyStateRepository = BodyStateRepositoryImpl(stack: coreDataStack)

        // 3.5. Event repositories
        self.eventRepository = HealthEventRepositoryImpl(stack: coreDataStack)
        self.attachmentRepository = AttachmentRepositoryImpl(stack: coreDataStack)
        self.medicationRecordRepository = MedicationRecordRepositoryImpl(stack: coreDataStack)

        // 4. Rule engine
        self.ruleEngine = RuleEngine()

        // 5. Services
        self.syncService = HealthKitSyncService(
            healthKit: healthKitProvider,
            metricRepository: metricRepository,
            ruleEngine: ruleEngine,
            bodyStateRepository: bodyStateRepository
        )
    }

    // MARK: - Use Case Factories

    func makeAnalyzeHealthDataUseCase() async -> AnalyzeHealthDataUseCase {
        let profile = await userProfile
        return AnalyzeHealthDataUseCase(
            ruleEngine: ruleEngine,
            metricRepository: metricRepository,
            bodyStateRepository: bodyStateRepository,
            userProfile: profile
        )
    }

    func makeGenerateHealthSummaryUseCase() async -> GenerateHealthSummaryUseCase {
        let profile = await userProfile
        return GenerateHealthSummaryUseCase(
            metricRepository: metricRepository,
            recordRepository: medicalRecordRepository,
            bodyStateRepository: bodyStateRepository,
            ruleEngine: ruleEngine,
            userProfile: profile
        )
    }

    func makeImportMedicalRecordUseCase() -> ImportMedicalRecordUseCase {
        ImportMedicalRecordUseCase(
            recordRepository: medicalRecordRepository,
            ocrService: ocrService
        )
    }
}
