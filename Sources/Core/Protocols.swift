import Foundation

enum RepositoryError: LocalizedError {
    case recordNotFound
    case saveFailed(Error)
    case deleteFailed(Error)

    var errorDescription: String? {
        switch self {
        case .recordNotFound: return "记录未找到"
        case .saveFailed(let error): return "保存失败：\(error.localizedDescription)"
        case .deleteFailed(let error): return "删除失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - Repository Protocols

/// Generic repository protocol for CRUD operations
protocol Repository<Entity> {
    associatedtype Entity
    func fetchAll() async throws -> [Entity]
    func fetch(by id: UUID) async throws -> Entity?
    func save(_ entity: Entity) async throws
    func delete(_ entity: Entity) async throws
    func delete(by id: UUID) async throws
}

/// Specialized repository for time-series health data
protocol HealthMetricRepository: Repository where Entity == HealthMetric {
    func fetch(by type: HealthMetricType, from start: Date, to end: Date) async throws -> [HealthMetric]
    func fetchLatest(by type: HealthMetricType) async throws -> HealthMetric?
    func fetchBaseline(by type: HealthMetricType, days: Int) async throws -> [HealthMetric]
    func batchSave(_ metrics: [HealthMetric]) async throws
}

/// Repository for medical records
protocol MedicalRecordRepository: Repository where Entity == MedicalRecord {
    func fetchRecords(from start: Date, to end: Date) async throws -> [MedicalRecord]
    func fetchTimeline() async throws -> [MedicalRecord]
    func search(by hospital: String) async throws -> [MedicalRecord]
    func addLabIndicator(_ indicator: LabIndicator, to recordID: UUID) async throws
}

/// Repository for body state analysis results
protocol BodyStateRepository: Repository where Entity == BodyState {
    func fetchLatest() async throws -> [BodyState]
    func fetchHistory(for type: BodyStateType, days: Int) async throws -> [BodyState]
    func fetchByDate(_ date: Date) async throws -> [BodyState]
}

/// Repository for symptom logs
protocol SymptomLogRepository: Repository where Entity == SymptomLog {
    func fetchRecent(days: Int) async throws -> [SymptomLog]
}

/// Repository for family members
protocol FamilyMemberRepository: Repository where Entity == FamilyMember {
    func fetchAll() async throws -> [FamilyMember]
    func fetch(by id: UUID) async throws -> FamilyMember?
    func save(_ entity: FamilyMember) async throws
    func delete(_ entity: FamilyMember) async throws
    func delete(by id: UUID) async throws
}

// MARK: - Use Case Protocols

protocol UseCase<Input, Output> {
    associatedtype Input
    associatedtype Output
    func execute(_ input: Input) async throws -> Output
}

// MARK: - HealthKit Protocol

protocol HealthKitProvider {
    func requestAuthorization() async throws -> Bool
    func fetchMetrics(
        types: [HealthMetricType],
        from start: Date,
        to end: Date
    ) async throws -> [HealthMetric]
    func enableBackgroundDelivery(for types: [HealthMetricType]) async throws
    var authorizationStatus: HealthKitAuthStatus { get async }
}

enum HealthKitAuthStatus {
    case notDetermined
    case authorized(partial: Bool)
    case denied
}

// MARK: - OCR Service Protocol

protocol OCRServiceProtocol {
    func recognizeText(from imageData: Data) async throws -> OCRResult
    func recognizeTextFromPDF(_ pdfData: Data) async throws -> [OCRResult]
}

struct OCRResult {
    let rawText: String
    let confidence: Float
    let lines: [OCRLine]
}

struct OCRLine {
    let text: String
    let confidence: Float
    let boundingBox: CGRect
}

// MARK: - PDF Export Protocol

protocol PDFExportProtocol {
    func export(summary: HealthSummary) async throws -> Data
    func export(records: [MedicalRecord]) async throws -> Data
}

// MARK: - Rule Engine Protocol

protocol HealthRule {
    var identifier: String { get }
    var name: String { get }
    var description: String { get }
    var priority: Int { get }
    func evaluate(context: RuleEvaluationContext) -> RuleEvaluationResult
}

protocol RuleEngineProtocol {
    func register(_ rule: any HealthRule)
    func evaluateAll(context: RuleEvaluationContext) -> [BodyState]
    func evaluate(type: BodyStateType, context: RuleEvaluationContext) -> BodyState?
}


// MARK: - Health Event Repository Protocol

protocol HealthEventRepository: Repository where Entity == HealthEvent {
    func fetchTimeline(from start: Date, to end: Date, familyMemberID: UUID?) async throws -> [HealthEvent]
    func fetch(by type: HealthEventType, familyMemberID: UUID?) async throws -> [HealthEvent]
    func search(_ query: String, familyMemberID: UUID?) async throws -> [HealthEvent]
}

/// Repository for attachments
protocol AttachmentRepository: Repository where Entity == Attachment {
    func fetch(by ids: [UUID]) async throws -> [Attachment]
}

/// Repository for medication records
protocol MedicationRecordRepository: Repository where Entity == MedicationRecord {
    func fetchActive(for familyMemberID: UUID?) async throws -> [MedicationRecord]
    func fetchByDate(_ date: Date) async throws -> [MedicationRecord]
}
