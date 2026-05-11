import CoreData
import Foundation

// MARK: - CD Medical Record

@objc(CDMedicalRecord)
final class CDMedicalRecord: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var hospitalName: String?
    @NSManaged var examinationDate: Date
    @NSManaged var examinationType: String?
    @NSManaged var doctorConclusion: String?
    @NSManaged var originalImagePaths: [String]?
    @NSManaged var structuredData: Data?
    @NSManaged var notes: String?
    @NSManaged var tags: [String]?
    @NSManaged var familyMemberID: UUID?
    @NSManaged var createdAt: Date
    @NSManaged var updatedAt: Date
    @NSManaged var indicators: NSSet?
    @NSManaged var familyMember: CDFamilyMemberMO?

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        createdAt = Date()
        updatedAt = Date()
    }

    func toDomain() -> MedicalRecord {
        let loadedIndicators = (indicators?.allObjects as? [CDLabIndicatorMO])?.compactMap { $0.toDomain() } ?? []
        return MedicalRecord(
            id: id,
            familyMemberID: familyMemberID,
            hospitalName: hospitalName,
            examinationDate: examinationDate,
            examinationType: examinationType,
            doctorConclusion: doctorConclusion,
            originalImagePaths: originalImagePaths ?? [],
            structuredData: decodeStructuredData(),
            indicators: loadedIndicators,
            notes: notes,
            tags: tags ?? [],
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    func update(from record: MedicalRecord) {
        id = record.id
        familyMemberID = record.familyMemberID
        hospitalName = record.hospitalName
        examinationDate = record.examinationDate
        examinationType = record.examinationType
        doctorConclusion = record.doctorConclusion
        originalImagePaths = record.originalImagePaths
        structuredData = encodeStructuredData(record.structuredData)
        notes = record.notes
        tags = record.tags
        updatedAt = Date()
    }

    private func decodeStructuredData() -> [String: String]? {
        guard let data = structuredData else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    private func encodeStructuredData(_ dict: [String: String]?) -> Data? {
        guard let dict = dict else { return nil }
        return try? JSONEncoder().encode(dict)
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDMedicalRecord> {
        NSFetchRequest<CDMedicalRecord>(entityName: "CDMedicalRecord")
    }
}

// MARK: - CD Health Metric

@objc(CDHealthMetric)
final class CDHealthMetricMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var metricType: String
    @NSManaged var value: Double
    @NSManaged var unit: String
    @NSManaged var date: Date
    @NSManaged var source: String
    @NSManaged var metadata: Data?

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
    }

    func toDomain() -> HealthMetric? {
        guard let type = HealthMetricType(rawValue: metricType),
              let dataSource = DataSource(rawValue: source) else {
            return nil
        }
        return HealthMetric(
            id: id,
            type: type,
            value: value,
            unit: unit,
            date: date,
            source: dataSource,
            metadata: decodedMetadata()
        )
    }

    func update(from metric: HealthMetric) {
        id = metric.id
        metricType = metric.type.rawValue
        value = metric.value
        unit = metric.unit
        date = metric.date
        source = metric.source.rawValue
        metadata = encodeMetadata(metric.metadata)
    }

    private func decodedMetadata() -> [String: String]? {
        guard let data = metadata else { return nil }
        return try? JSONDecoder().decode([String: String].self, from: data)
    }

    private func encodeMetadata(_ dict: [String: String]?) -> Data? {
        guard let dict = dict else { return nil }
        return try? JSONEncoder().encode(dict)
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDHealthMetricMO> {
        NSFetchRequest<CDHealthMetricMO>(entityName: "CDHealthMetric")
    }
}

// MARK: - CD Body State

@objc(CDBodyState)
final class CDBodyStateMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var stateType: String
    @NSManaged var level: Int16
    @NSManaged var summary: String?
    @NSManaged var date: Date
    @NSManaged var contributingFactors: Data?
    @NSManaged var trend: String?

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        date = Date()
    }

    func toDomain() -> BodyState? {
        guard let type = BodyStateType(rawValue: stateType),
              let stateLevel = StateLevel(rawValue: Int(level)),
              let trendDirection = trend.flatMap({ TrendDirection(rawValue: $0) }) else {
            return nil
        }
        let factors: [String] = {
            guard let data = contributingFactors else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }()
        return BodyState(
            id: id,
            type: type,
            level: stateLevel,
            summary: summary ?? "",
            date: date,
            contributingFactors: factors,
            trend: trendDirection
        )
    }

    func update(from state: BodyState) {
        id = state.id
        stateType = state.type.rawValue
        level = Int16(state.level.rawValue)
        summary = state.summary
        date = state.date
        contributingFactors = try? JSONEncoder().encode(state.contributingFactors)
        trend = state.trend.rawValue
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDBodyStateMO> {
        NSFetchRequest<CDBodyStateMO>(entityName: "CDBodyState")
    }
}

// MARK: - CD Lab Indicator

@objc(CDLabIndicator)
final class CDLabIndicatorMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var name: String
    @NSManaged var value: Double
    @NSManaged var unit: String?
    @NSManaged var referenceRange: String?
    @NSManaged var isAbnormal: Bool
    @NSManaged var category: String?
    @NSManaged var recordID: UUID?
    @NSManaged var date: Date

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
    }

    func toDomain() -> LabIndicator {
        LabIndicator(
            id: id,
            name: name,
            value: value,
            unit: unit,
            referenceRange: referenceRange,
            isAbnormal: isAbnormal,
            category: category,
            date: date
        )
    }

    func update(from indicator: LabIndicator, recordID: UUID) {
        id = indicator.id
        name = indicator.name
        value = indicator.value
        unit = indicator.unit
        referenceRange = indicator.referenceRange
        isAbnormal = indicator.isAbnormal
        category = indicator.category
        self.recordID = recordID
        date = indicator.date
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDLabIndicatorMO> {
        NSFetchRequest<CDLabIndicatorMO>(entityName: "CDLabIndicator")
    }
}

// MARK: - CD User Profile

@objc(CDUserProfile)
final class CDUserProfileMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var name: String?
    @NSManaged var dateOfBirth: Date?
    @NSManaged var biologicalSex: String?
    @NSManaged var bloodType: String?
    @NSManaged var height: Double
    @NSManaged var weight: Double
    @NSManaged var medicalHistory: Data?
    @NSManaged var allergies: Data?
    @NSManaged var createdAt: Date
    @NSManaged var updatedAt: Date

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        createdAt = Date()
        updatedAt = Date()
    }

    func toDomain() -> UserProfile {
        UserProfile(
            id: id,
            name: name,
            dateOfBirth: dateOfBirth,
            biologicalSex: biologicalSex.flatMap { BiologicalSex(rawValue: $0) },
            bloodType: bloodType.flatMap { BloodType(rawValue: $0) },
            height: height > 0 ? height : nil,
            weight: weight > 0 ? weight : nil,
            medicalHistory: decodeStringArray(from: medicalHistory),
            allergies: decodeStringArray(from: allergies),
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    func update(from profile: UserProfile) {
        id = profile.id
        name = profile.name
        dateOfBirth = profile.dateOfBirth
        biologicalSex = profile.biologicalSex?.rawValue
        bloodType = profile.bloodType?.rawValue
        height = profile.height ?? 0
        weight = profile.weight ?? 0
        medicalHistory = encodeStringArray(profile.medicalHistory)
        allergies = encodeStringArray(profile.allergies)
        updatedAt = Date()
    }

    private func decodeStringArray(from data: Data?) -> [String] {
        guard let data = data else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private func encodeStringArray(_ array: [String]) -> Data? {
        try? JSONEncoder().encode(array)
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDUserProfileMO> {
        NSFetchRequest<CDUserProfileMO>(entityName: "CDUserProfile")
    }
}

// MARK: - CD Symptom Log

@objc(CDSymptomLog)
final class CDSymptomLogMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var content: String
    @NSManaged var severityLevel: Int16
    @NSManaged var date: Date
    @NSManaged var tags: [String]?

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        date = Date()
    }

    func toDomain() -> SymptomLog {
        SymptomLog(
            id: id,
            content: content,
            severityLevel: Int(severityLevel),
            date: date,
            tags: tags ?? []
        )
    }

    func update(from log: SymptomLog) {
        id = log.id
        content = log.content
        severityLevel = Int16(log.severityLevel)
        date = log.date
        tags = log.tags
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDSymptomLogMO> {
        NSFetchRequest<CDSymptomLogMO>(entityName: "CDSymptomLog")
    }
}

// MARK: - CD Family Member

@objc(CDFamilyMember)
final class CDFamilyMemberMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var name: String
    @NSManaged var relationship: String
    @NSManaged var dateOfBirth: Date?
    @NSManaged var gender: String?
    @NSManaged var idCardNumber: String?
    @NSManaged var socialSecurityNumber: String?
    @NSManaged var phoneNumber: String?
    @NSManaged var notes: String?
    @NSManaged var medicalHistory: Data?
    @NSManaged var allergies: Data?
    @NSManaged var bloodType: String?
    @NSManaged var idCardFrontPhotoPath: String?
    @NSManaged var idCardBackPhotoPath: String?
    @NSManaged var createdAt: Date
    @NSManaged var updatedAt: Date

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        createdAt = Date()
        updatedAt = Date()
    }

    func toDomain() -> FamilyMember {
        FamilyMember(
            id: id,
            name: name,
            relationship: FamilyRelationship(rawValue: relationship) ?? .other,
            dateOfBirth: dateOfBirth,
            gender: gender.flatMap { BiologicalSex(rawValue: $0) },
            idCardNumber: idCardNumber,
            socialSecurityNumber: socialSecurityNumber,
            phoneNumber: phoneNumber,
            notes: notes,
            medicalHistory: decodeStringArray(from: medicalHistory),
            allergies: decodeStringArray(from: allergies),
            bloodType: bloodType.flatMap { BloodType(rawValue: $0) },
            idCardFrontPhotoPath: idCardFrontPhotoPath,
            idCardBackPhotoPath: idCardBackPhotoPath,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    func update(from member: FamilyMember) {
        id = member.id
        name = member.name
        relationship = member.relationship.rawValue
        dateOfBirth = member.dateOfBirth
        gender = member.gender?.rawValue
        idCardNumber = member.idCardNumber
        socialSecurityNumber = member.socialSecurityNumber
        phoneNumber = member.phoneNumber
        notes = member.notes
        medicalHistory = encodeStringArray(member.medicalHistory)
        allergies = encodeStringArray(member.allergies)
        bloodType = member.bloodType?.rawValue
        idCardFrontPhotoPath = member.idCardFrontPhotoPath
        idCardBackPhotoPath = member.idCardBackPhotoPath
        updatedAt = Date()
    }

    private func decodeStringArray(from data: Data?) -> [String] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private func encodeStringArray(_ array: [String]) -> Data? {
        try? JSONEncoder().encode(array)
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDFamilyMemberMO> {
        NSFetchRequest<CDFamilyMemberMO>(entityName: "CDFamilyMember")
    }
}

// MARK: - CD Health Event

@objc(CDHealthEvent)
final class CDHealthEventMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var eventType: String
    @NSManaged var eventTitle: String
    @NSManaged var summary: String
    @NSManaged var eventDate: Date
    @NSManaged var tags: [String]?
    @NSManaged var familyMemberID: UUID?

    // 第二层字段（全部可选）
    @NSManaged var hospital: String?
    @NSManaged var department: String?
    @NSManaged var checkupType: String?
    @NSManaged var resultSummary: String?
    @NSManaged var medication: String?
    @NSManaged var bodyFeeling: String?
    @NSManaged var doctorAdvice: String?

    @NSManaged var attachmentIDs: [String]?
    @NSManaged var createdAt: Date
    @NSManaged var updatedAt: Date

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        createdAt = Date()
        updatedAt = Date()
    }

    func toDomain() -> HealthEvent? {
        HealthEvent(
            id: id,
            type: HealthEventType(rawValue: eventType) ?? .unknown,
            title: eventTitle,
            summary: summary,
            eventDate: eventDate,
            tags: tags ?? [],
            familyMemberID: familyMemberID,
            hospital: hospital,
            department: department,
            checkupType: checkupType,
            resultSummary: resultSummary,
            medication: medication,
            bodyFeeling: bodyFeeling,
            doctorAdvice: doctorAdvice,
            attachmentIDs: (attachmentIDs ?? []).compactMap { UUID(uuidString: $0) },
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    func update(from event: HealthEvent) {
        id = event.id
        eventType = event.type.rawValue
        eventTitle = event.title
        summary = event.summary
        eventDate = event.eventDate
        tags = event.tags
        familyMemberID = event.familyMemberID
        hospital = event.hospital
        department = event.department
        checkupType = event.checkupType
        resultSummary = event.resultSummary
        medication = event.medication
        bodyFeeling = event.bodyFeeling
        doctorAdvice = event.doctorAdvice
        attachmentIDs = event.attachmentIDs.map(\.uuidString)
        updatedAt = Date()
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDHealthEventMO> {
        NSFetchRequest<CDHealthEventMO>(entityName: "CDHealthEvent")
    }
}

// MARK: - CD Attachment

@objc(CDAttachment)
final class CDAttachmentMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var attachmentType: String
    @NSManaged var fileName: String
    @NSManaged var filePath: String
    @NSManaged var thumbnailPath: String?
    @NSManaged var ocrText: String?
    @NSManaged var createdAt: Date

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
        createdAt = Date()
    }

    func toDomain() -> Attachment {
        Attachment(
            id: id,
            attachmentType: AttachmentType(rawValue: attachmentType) ?? .image,
            fileName: fileName,
            filePath: filePath,
            thumbnailPath: thumbnailPath,
            ocrText: ocrText,
            createdAt: createdAt
        )
    }

    func update(from attachment: Attachment) {
        id = attachment.id
        attachmentType = attachment.attachmentType.rawValue
        fileName = attachment.fileName
        filePath = attachment.filePath
        thumbnailPath = attachment.thumbnailPath
        ocrText = attachment.ocrText
        createdAt = attachment.createdAt
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDAttachmentMO> {
        NSFetchRequest<CDAttachmentMO>(entityName: "CDAttachment")
    }
}

// MARK: - CD Medication Record

@objc(CDMedicationRecord)
final class CDMedicationRecordMO: NSManagedObject, Identifiable {
    @NSManaged var id: UUID
    @NSManaged var medicationName: String
    @NSManaged var dosage: String?
    @NSManaged var frequency: String?
    @NSManaged var startDate: Date?
    @NSManaged var endDate: Date?
    @NSManaged var notes: String?
    @NSManaged var familyMemberID: UUID?

    override func awakeFromInsert() {
        super.awakeFromInsert()
        id = UUID()
    }

    func toDomain() -> MedicationRecord {
        MedicationRecord(
            id: id,
            medicationName: medicationName,
            dosage: dosage,
            frequency: frequency,
            startDate: startDate,
            endDate: endDate,
            notes: notes,
            familyMemberID: familyMemberID
        )
    }

    func update(from record: MedicationRecord) {
        id = record.id
        medicationName = record.medicationName
        dosage = record.dosage
        frequency = record.frequency
        startDate = record.startDate
        endDate = record.endDate
        notes = record.notes
        familyMemberID = record.familyMemberID
    }

    @nonobjc class func fetchRequest() -> NSFetchRequest<CDMedicationRecordMO> {
        NSFetchRequest<CDMedicationRecordMO>(entityName: "CDMedicationRecord")
    }
}
