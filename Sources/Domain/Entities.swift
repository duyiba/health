import Foundation

// MARK: - Enums

enum HealthMetricType: String, CaseIterable, Codable, Hashable {
    case steps = "steps"
    case heartRate = "heart_rate"
    case restingHeartRate = "resting_heart_rate"
    case sleep = "sleep"
    case bloodOxygen = "blood_oxygen"
    case weight = "weight"
    case activeEnergy = "active_energy"
    case bloodPressureSystolic = "blood_pressure_systolic"
    case bloodPressureDiastolic = "blood_pressure_diastolic"
    case bloodGlucose = "blood_glucose"

    var displayName: String {
        switch self {
        case .steps: return "步数"
        case .heartRate: return "心率"
        case .restingHeartRate: return "静息心率"
        case .sleep: return "睡眠时长"
        case .bloodOxygen: return "血氧"
        case .weight: return "体重"
        case .activeEnergy: return "活动能量"
        case .bloodPressureSystolic: return "收缩压"
        case .bloodPressureDiastolic: return "舒张压"
        case .bloodGlucose: return "血糖"
        }
    }

    var unit: String {
        switch self {
        case .steps: return "步"
        case .heartRate: return "bpm"
        case .restingHeartRate: return "bpm"
        case .sleep: return "小时"
        case .bloodOxygen: return "%"
        case .weight: return "kg"
        case .activeEnergy: return "kcal"
        case .bloodPressureSystolic: return "mmHg"
        case .bloodPressureDiastolic: return "mmHg"
        case .bloodGlucose: return "mmol/L"
        }
    }

    var iconName: String {
        switch self {
        case .steps: return "figure.walk"
        case .heartRate: return "heart"
        case .restingHeartRate: return "heart.text.square"
        case .sleep: return "bed.double"
        case .bloodOxygen: return "lungs"
        case .weight: return "scalemass"
        case .activeEnergy: return "flame"
        case .bloodPressureSystolic, .bloodPressureDiastolic: return "waveform.path.ecg"
        case .bloodGlucose: return "drop"
        }
    }

    var category: HealthMetricCategory {
        switch self {
        case .steps, .activeEnergy: return .activity
        case .heartRate, .restingHeartRate, .bloodPressureSystolic, .bloodPressureDiastolic: return .cardiovascular
        case .sleep: return .sleep
        case .bloodOxygen: return .respiratory
        case .weight: return .body
        case .bloodGlucose: return .metabolic
        }
    }
}

enum HealthMetricCategory: String, CaseIterable {
    case activity = "活动"
    case cardiovascular = "心血管"
    case sleep = "睡眠"
    case respiratory = "呼吸"
    case body = "身体"
    case metabolic = "代谢"
}

enum BodyStateType: String, CaseIterable, Codable {
    case recovery = "recovery"
    case energy = "energy"
    case stress = "stress"
    case activity = "activity"

    var displayName: String {
        switch self {
        case .recovery: return "恢复状态"
        case .energy: return "精力状态"
        case .stress: return "压力状态"
        case .activity: return "活动状态"
        }
    }

    var iconName: String {
        switch self {
        case .recovery: return "arrow.triangle.2.circlepath"
        case .energy: return "bolt"
        case .stress: return "brain.head.profile"
        case .activity: return "figure.run"
        }
    }
}

enum StateLevel: Int, CaseIterable, Codable, Comparable {
    case critical = 1
    case poor = 2
    case normal = 3
    case good = 4
    case excellent = 5

    var displayName: String {
        switch self {
        case .excellent: return "极佳"
        case .good: return "良好"
        case .normal: return "正常"
        case .poor: return "偏低"
        case .critical: return "需关注"
        }
    }

    var emoji: String {
        switch self {
        case .excellent: return "🟢"
        case .good: return "🔵"
        case .normal: return "🟡"
        case .poor: return "🟠"
        case .critical: return "🔴"
        }
    }

    static func < (lhs: StateLevel, rhs: StateLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

enum TrendDirection: String, CaseIterable, Codable {
    case improving = "improving"
    case stable = "stable"
    case declining = "declining"

    var displayName: String {
        switch self {
        case .improving: return "改善中"
        case .stable: return "稳定"
        case .declining: return "下降中"
        }
    }

    var symbolName: String {
        switch self {
        case .improving: return "arrow.up.right"
        case .stable: return "arrow.right"
        case .declining: return "arrow.down.right"
        }
    }
}

enum DataSource: String, Codable {
    case healthKit = "health_kit"
    case manual = "manual"
    case ocr = "ocr"
    case imported = "imported"

    var displayName: String {
        switch self {
        case .healthKit: return "Apple 健康"
        case .manual: return "手动录入"
        case .ocr: return "OCR 识别"
        case .imported: return "导入"
        }
    }
}

// MARK: - Domain Entities

struct HealthMetric: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    let type: HealthMetricType
    let value: Double
    let unit: String
    let date: Date
    let source: DataSource
    let metadata: [String: String]?

    init(
        id: UUID = UUID(),
        type: HealthMetricType,
        value: Double,
        unit: String? = nil,
        date: Date,
        source: DataSource = .healthKit,
        metadata: [String: String]? = nil
    ) {
        self.id = id
        self.type = type
        self.value = value
        self.unit = unit ?? type.unit
        self.date = date
        self.source = source
        self.metadata = metadata
    }
}

struct MedicalRecord: Identifiable, Codable, Equatable {
    let id: UUID
    var familyMemberID: UUID?
    var hospitalName: String?
    var examinationDate: Date
    var examinationType: String?
    var doctorConclusion: String?
    var originalImagePaths: [String]
    var structuredData: [String: String]?
    var indicators: [LabIndicator]
    var notes: String?
    var tags: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        familyMemberID: UUID? = nil,
        hospitalName: String? = nil,
        examinationDate: Date = Date(),
        examinationType: String? = nil,
        doctorConclusion: String? = nil,
        originalImagePaths: [String] = [],
        structuredData: [String: String]? = nil,
        indicators: [LabIndicator] = [],
        notes: String? = nil,
        tags: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.familyMemberID = familyMemberID
        self.hospitalName = hospitalName
        self.examinationDate = examinationDate
        self.examinationType = examinationType
        self.doctorConclusion = doctorConclusion
        self.originalImagePaths = originalImagePaths
        self.structuredData = structuredData
        self.indicators = indicators
        self.notes = notes
        self.tags = tags
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct LabIndicator: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var value: Double
    var unit: String?
    var referenceRange: String?
    var isAbnormal: Bool
    var category: String?
    var date: Date

    init(
        id: UUID = UUID(),
        name: String,
        value: Double,
        unit: String? = nil,
        referenceRange: String? = nil,
        isAbnormal: Bool = false,
        category: String? = nil,
        date: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.value = value
        self.unit = unit
        self.referenceRange = referenceRange
        self.isAbnormal = isAbnormal
        self.category = category
        self.date = date
    }

    var formattedValue: String {
        if let unit = unit {
            return "\(value.formattedDecimal1) \(unit)"
        }
        return value.formattedDecimal1
    }
}

struct BodyState: Identifiable, Codable, Equatable {
    let id: UUID
    let type: BodyStateType
    let level: StateLevel
    let summary: String
    let date: Date
    let contributingFactors: [String]
    let trend: TrendDirection

    init(
        id: UUID = UUID(),
        type: BodyStateType,
        level: StateLevel,
        summary: String,
        date: Date = Date(),
        contributingFactors: [String] = [],
        trend: TrendDirection = .stable
    ) {
        self.id = id
        self.type = type
        self.level = level
        self.summary = summary
        self.date = date
        self.contributingFactors = contributingFactors
        self.trend = trend
    }
}

struct SymptomLog: Identifiable, Codable, Equatable {
    let id: UUID
    var content: String
    var severityLevel: Int // 1-5
    var date: Date
    var tags: [String]

    init(
        id: UUID = UUID(),
        content: String,
        severityLevel: Int = 3,
        date: Date = Date(),
        tags: [String] = []
    ) {
        self.id = id
        self.content = content
        self.severityLevel = severityLevel
        self.date = date
        self.tags = tags
    }
}

struct UserProfile: Codable, Equatable {
    let id: UUID
    var name: String?
    var dateOfBirth: Date?
    var biologicalSex: BiologicalSex?
    var bloodType: BloodType?
    var height: Double? // cm
    var weight: Double? // kg
    var medicalHistory: [String]
    var allergies: [String]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String? = nil,
        dateOfBirth: Date? = nil,
        biologicalSex: BiologicalSex? = nil,
        bloodType: BloodType? = nil,
        height: Double? = nil,
        weight: Double? = nil,
        medicalHistory: [String] = [],
        allergies: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.dateOfBirth = dateOfBirth
        self.biologicalSex = biologicalSex
        self.bloodType = bloodType
        self.height = height
        self.weight = weight
        self.medicalHistory = medicalHistory
        self.allergies = allergies
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var age: Int? {
        guard let dob = dateOfBirth else { return nil }
        return Calendar.current.dateComponents([.year], from: dob, to: Date()).year
    }

    var bmi: Double? {
        guard let height = height, let weight = weight, height > 0 else { return nil }
        let heightInMeters = height / 100.0
        return (weight / (heightInMeters * heightInMeters)).roundedToDecimal1
    }
}

enum BiologicalSex: String, Codable, CaseIterable {
    case male = "男性"
    case female = "女性"
    case other = "其他"
}

enum BloodType: String, Codable, CaseIterable {
    case aPositive = "A+"
    case aNegative = "A-"
    case bPositive = "B+"
    case bNegative = "B-"
    case abPositive = "AB+"
    case abNegative = "AB-"
    case oPositive = "O+"
    case oNegative = "O-"
    case unknown = "未知"
}

// MARK: - Family Member

struct FamilyMember: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var relationship: FamilyRelationship
    var dateOfBirth: Date?
    var gender: BiologicalSex?
    var idCardNumber: String?
    var socialSecurityNumber: String?
    var phoneNumber: String?
    var notes: String?
    var medicalHistory: [String]
    var allergies: [String]
    var bloodType: BloodType?
    var idCardFrontPhotoPath: String?
    var idCardBackPhotoPath: String?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        relationship: FamilyRelationship = .other,
        dateOfBirth: Date? = nil,
        gender: BiologicalSex? = nil,
        idCardNumber: String? = nil,
        socialSecurityNumber: String? = nil,
        phoneNumber: String? = nil,
        notes: String? = nil,
        medicalHistory: [String] = [],
        allergies: [String] = [],
        bloodType: BloodType? = nil,
        idCardFrontPhotoPath: String? = nil,
        idCardBackPhotoPath: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.relationship = relationship
        self.dateOfBirth = dateOfBirth
        self.gender = gender
        self.idCardNumber = idCardNumber
        self.socialSecurityNumber = socialSecurityNumber
        self.phoneNumber = phoneNumber
        self.notes = notes
        self.medicalHistory = medicalHistory
        self.allergies = allergies
        self.bloodType = bloodType
        self.idCardFrontPhotoPath = idCardFrontPhotoPath
        self.idCardBackPhotoPath = idCardBackPhotoPath
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var age: Int? {
        guard let dob = dateOfBirth else { return nil }
        return Calendar.current.dateComponents([.year], from: dob, to: Date()).year
    }

    var maskedIDCard: String? {
        guard let number = idCardNumber, number.count >= 8 else { return idCardNumber }
        let prefix = String(number.prefix(3))
        let suffix = String(number.suffix(4))
        return "\(prefix)****\(suffix)"
    }
}

enum FamilyRelationship: String, CaseIterable, Codable {
    case self_ = "本人"
    case spouse = "配偶"
    case father = "父亲"
    case mother = "母亲"
    case son = "儿子"
    case daughter = "女儿"
    case grandfather = "祖父"
    case grandmother = "祖母"
    case brother = "兄弟"
    case sister = "姐妹"
    case other = "其他"

    var displayName: String { rawValue }
}

// MARK: - Analysis Results

struct TrendAnalysis: Identifiable, Codable {
    let id: UUID
    let metricType: HealthMetricType
    let period: AnalysisPeriod
    let startDate: Date
    let endDate: Date
    let average: Double
    let median: Double
    let min: Double
    let max: Double
    let standardDeviation: Double
    let slope: Double?
    let trend: TrendDirection
    let anomalies: [AnomalyPoint]
    let summaryText: String
    let dataPoints: [HealthMetric]

    init(
        id: UUID = UUID(),
        metricType: HealthMetricType,
        period: AnalysisPeriod,
        startDate: Date,
        endDate: Date,
        average: Double,
        median: Double,
        min: Double,
        max: Double,
        standardDeviation: Double,
        slope: Double?,
        trend: TrendDirection,
        anomalies: [AnomalyPoint],
        summaryText: String,
        dataPoints: [HealthMetric]
    ) {
        self.id = id
        self.metricType = metricType
        self.period = period
        self.startDate = startDate
        self.endDate = endDate
        self.average = average
        self.median = median
        self.min = min
        self.max = max
        self.standardDeviation = standardDeviation
        self.slope = slope
        self.trend = trend
        self.anomalies = anomalies
        self.summaryText = summaryText
        self.dataPoints = dataPoints
    }
}

struct AnomalyPoint: Identifiable, Codable {
    let id: UUID
    let date: Date
    let value: Double
    let deviationFromMean: Double
    let severity: AnomalySeverity

    init(
        id: UUID = UUID(),
        date: Date,
        value: Double,
        deviationFromMean: Double,
        severity: AnomalySeverity
    ) {
        self.id = id
        self.date = date
        self.value = value
        self.deviationFromMean = deviationFromMean
        self.severity = severity
    }
}

enum AnomalySeverity: String, Codable {
    case mild = "轻度"
    case moderate = "中度"
    case significant = "显著"
}

enum AnalysisPeriod: String, Codable, CaseIterable {
    case day = "日"
    case week = "周"
    case month = "月"
    case quarter = "季度"
    case year = "年"

    var days: Int {
        switch self {
        case .day: return 1
        case .week: return 7
        case .month: return 30
        case .quarter: return 90
        case .year: return 365
        }
    }
}

// MARK: - Health Summary (for clinic visits)

struct HealthSummary: Identifiable, Codable {
    let id: UUID
    let generatedDate: Date
    let profile: UserProfile
    let recentBodyStates: [BodyState]
    let trendAnalyses: [TrendAnalysis]
    let recentRecords: [MedicalRecord]
    let anomalySummary: String
    let timeline: [HealthTimelineEvent]
    let disclaimerText: String

    init(
        id: UUID = UUID(),
        generatedDate: Date = Date(),
        profile: UserProfile,
        recentBodyStates: [BodyState],
        trendAnalyses: [TrendAnalysis],
        recentRecords: [MedicalRecord],
        anomalySummary: String,
        timeline: [HealthTimelineEvent],
        disclaimerText: String = "本摘要由健康档案 App 自动生成，不构成医疗建议。请务必咨询专业医生进行诊断和治疗决策。"
    ) {
        self.id = id
        self.generatedDate = generatedDate
        self.profile = profile
        self.recentBodyStates = recentBodyStates
        self.trendAnalyses = trendAnalyses
        self.recentRecords = recentRecords
        self.anomalySummary = anomalySummary
        self.timeline = timeline
        self.disclaimerText = disclaimerText
    }
}

struct HealthTimelineEvent: Identifiable, Codable {
    let id: UUID
    let date: Date
    let title: String
    let description: String
    let category: TimelineEventCategory
    let importance: StateLevel

    init(
        id: UUID = UUID(),
        date: Date,
        title: String,
        description: String,
        category: TimelineEventCategory,
        importance: StateLevel = .normal
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.description = description
        self.category = category
        self.importance = importance
    }
}

enum TimelineEventCategory: String, Codable {
    case medicalRecord = "病例"
    case bodyState = "身体状态"
    case healthMetric = "健康指标"
    case symptomLog = "症状记录"
    case anomaly = "异常检测"
}

// MARK: - Health Event (手工录入健康事件)

enum HealthEventType: String, CaseIterable, Codable {
    case symptom
    case checkup
    case medication
    case visit
    case feeling
    case surgery
    case vaccination
    case daily
    case nutrition
    case mental
    case unknown

    var displayName: String {
        switch self {
        case .symptom: return "症状"
        case .checkup: return "检查"
        case .medication: return "用药"
        case .visit: return "就诊"
        case .feeling: return "感受"
        case .surgery: return "手术"
        case .vaccination: return "疫苗"
        case .daily: return "日常"
        case .nutrition: return "饮食"
        case .mental: return "心理"
        case .unknown: return "记录"
        }
    }

    var iconName: String {
        switch self {
        case .symptom: return "exclamationmark.triangle"
        case .checkup: return "doc.text.magnifyingglass"
        case .medication: return "pills"
        case .visit: return "cross.case"
        case .feeling: return "face.smiling"
        case .surgery: return "scalpel"
        case .vaccination: return "syringe"
        case .daily: return "note.text"
        case .nutrition: return "carrot"
        case .mental: return "brain.head.profile"
        case .unknown: return "doc.text"
        }
    }
}

struct HealthEvent: Identifiable, Codable, Equatable {
    let id: UUID
    var type: HealthEventType
    var title: String
    var summary: String
    var eventDate: Date
    var tags: [String]
    var familyMemberID: UUID?

    // 第二层：全部可选
    var hospital: String?
    var department: String?
    var checkupType: String?
    var resultSummary: String?
    var medication: String?
    var bodyFeeling: String?
    var doctorAdvice: String?

    var attachmentIDs: [UUID]
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        type: HealthEventType = .unknown,
        title: String = "",
        summary: String = "",
        eventDate: Date = Date(),
        tags: [String] = [],
        familyMemberID: UUID? = nil,
        hospital: String? = nil,
        department: String? = nil,
        checkupType: String? = nil,
        resultSummary: String? = nil,
        medication: String? = nil,
        bodyFeeling: String? = nil,
        doctorAdvice: String? = nil,
        attachmentIDs: [UUID] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.summary = summary
        self.eventDate = eventDate
        self.tags = tags
        self.familyMemberID = familyMemberID
        self.hospital = hospital
        self.department = department
        self.checkupType = checkupType
        self.resultSummary = resultSummary
        self.medication = medication
        self.bodyFeeling = bodyFeeling
        self.doctorAdvice = doctorAdvice
        self.attachmentIDs = attachmentIDs
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    static func quick(
        summary: String,
        type: HealthEventType = .unknown,
        familyMemberID: UUID? = nil,
        date: Date = Date()
    ) -> HealthEvent {
        HealthEvent(
            type: type,
            title: type.displayName,
            summary: summary,
            eventDate: date,
            familyMemberID: familyMemberID
        )
    }
}

struct Attachment: Identifiable, Codable, Equatable {
    let id: UUID
    var attachmentType: AttachmentType
    var fileName: String
    var filePath: String
    var thumbnailPath: String?
    var ocrText: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        attachmentType: AttachmentType,
        fileName: String,
        filePath: String,
        thumbnailPath: String? = nil,
        ocrText: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.attachmentType = attachmentType
        self.fileName = fileName
        self.filePath = filePath
        self.thumbnailPath = thumbnailPath
        self.ocrText = ocrText
        self.createdAt = createdAt
    }
}

enum AttachmentType: String, Codable {
    case image
    case pdf
    case document
}

struct MedicationRecord: Identifiable, Codable, Equatable {
    let id: UUID
    var medicationName: String
    var dosage: String?
    var frequency: String?
    var startDate: Date?
    var endDate: Date?
    var notes: String?
    var familyMemberID: UUID?

    init(
        id: UUID = UUID(),
        medicationName: String,
        dosage: String? = nil,
        frequency: String? = nil,
        startDate: Date? = nil,
        endDate: Date? = nil,
        notes: String? = nil,
        familyMemberID: UUID? = nil
    ) {
        self.id = id
        self.medicationName = medicationName
        self.dosage = dosage
        self.frequency = frequency
        self.startDate = startDate
        self.endDate = endDate
        self.notes = notes
        self.familyMemberID = familyMemberID
    }
}
