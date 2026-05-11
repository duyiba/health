import CoreData
import Foundation

// MARK: - Health Metric Repository

final class HealthMetricRepositoryImpl: HealthMetricRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [HealthMetric] {
        let request = CDHealthMetricMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthMetricMO.date, ascending: false)]
        return try await backgroundContext.perform {
            let results = try self.backgroundContext.fetch(request)
            return results.compactMap { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> HealthMetric? {
        let request = CDHealthMetricMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func fetch(by type: HealthMetricType, from start: Date, to end: Date) async throws -> [HealthMetric] {
        let request = CDHealthMetricMO.fetchRequest()
        request.predicate = NSPredicate(
            format: "metricType == %@ AND date >= %@ AND date <= %@",
            type.rawValue, start as NSDate, end as NSDate
        )
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthMetricMO.date, ascending: true)]
        return try await backgroundContext.perform {
            let results = try self.backgroundContext.fetch(request)
            return results.compactMap { $0.toDomain() }
        }
    }

    func fetchLatest(by type: HealthMetricType) async throws -> HealthMetric? {
        let request = CDHealthMetricMO.fetchRequest()
        request.predicate = NSPredicate(format: "metricType == %@", type.rawValue)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthMetricMO.date, ascending: false)]
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func fetchBaseline(by type: HealthMetricType, days: Int) async throws -> [HealthMetric] {
        let end = Date()
        let start = end.daysAgo(days)
        return try await fetch(by: type, from: start, to: end)
    }

    func save(_ entity: HealthMetric) async throws {
        try await backgroundContext.perform {
            let request = CDHealthMetricMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDHealthMetricMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDHealthMetricMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func batchSave(_ metrics: [HealthMetric]) async throws {
        try await backgroundContext.perform {
            for metric in metrics {
                let request = CDHealthMetricMO.fetchRequest()
                request.predicate = NSPredicate(format: "id == %@", metric.id as CVarArg)
                request.fetchLimit = 1

                let mo: CDHealthMetricMO
                if let existing = try self.backgroundContext.fetch(request).first {
                    mo = existing
                } else {
                    mo = CDHealthMetricMO(context: self.backgroundContext)
                }
                mo.update(from: metric)
            }
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: HealthMetric) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDHealthMetricMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }

    /// Delete all metrics of a specific type within a date range (used for re-sync)
    func deleteMetrics(of type: HealthMetricType, from start: Date, to end: Date) async throws {
        try await backgroundContext.perform {
            let request = CDHealthMetricMO.fetchRequest()
            request.predicate = NSPredicate(
                format: "metricType == %@ AND date >= %@ AND date <= %@",
                type.rawValue, start as NSDate, end as NSDate
            )
            let results = try self.backgroundContext.fetch(request)
            for mo in results {
                self.backgroundContext.delete(mo)
            }
            try self.backgroundContext.save()
        }
    }
}

// MARK: - Medical Record Repository

final class MedicalRecordRepositoryImpl: MedicalRecordRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [MedicalRecord] {
        let request = CDMedicalRecord.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicalRecord.examinationDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> MedicalRecord? {
        let request = CDMedicalRecord.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func fetchRecords(from start: Date, to end: Date) async throws -> [MedicalRecord] {
        let request = CDMedicalRecord.fetchRequest()
        request.predicate = NSPredicate(
            format: "examinationDate >= %@ AND examinationDate <= %@",
            start as NSDate, end as NSDate
        )
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicalRecord.examinationDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetchTimeline() async throws -> [MedicalRecord] {
        let request = CDMedicalRecord.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicalRecord.examinationDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func search(by hospital: String) async throws -> [MedicalRecord] {
        let request = CDMedicalRecord.fetchRequest()
        request.predicate = NSPredicate(format: "hospitalName CONTAINS[cd] %@", hospital)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicalRecord.examinationDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func save(_ entity: MedicalRecord) async throws {
        try await backgroundContext.perform {
            let request = CDMedicalRecord.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDMedicalRecord
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDMedicalRecord(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: MedicalRecord) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDMedicalRecord.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }

    func addLabIndicator(_ indicator: LabIndicator, to recordID: UUID) async throws {
        try await backgroundContext.perform {
            // Find the parent record
            let recordRequest = CDMedicalRecord.fetchRequest()
            recordRequest.predicate = NSPredicate(format: "id == %@", recordID as CVarArg)
            recordRequest.fetchLimit = 1
            guard let record = try self.backgroundContext.fetch(recordRequest).first else {
                throw RepositoryError.recordNotFound
            }

            // Create or update the indicator
            let indicatorRequest = CDLabIndicatorMO.fetchRequest()
            indicatorRequest.predicate = NSPredicate(format: "id == %@", indicator.id as CVarArg)
            indicatorRequest.fetchLimit = 1

            let mo: CDLabIndicatorMO
            if let existing = try self.backgroundContext.fetch(indicatorRequest).first {
                mo = existing
            } else {
                mo = CDLabIndicatorMO(context: self.backgroundContext)
            }
            mo.update(from: indicator, recordID: recordID)

            // Establish relationship
            let currentIndicators = record.indicators?.mutableCopy() as? NSMutableSet ?? NSMutableSet()
            currentIndicators.add(mo)
            record.indicators = currentIndicators

            try self.backgroundContext.save()
        }
    }
}

// MARK: - Family Member Repository

final class FamilyMemberRepositoryImpl: FamilyMemberRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [FamilyMember] {
        let request = CDFamilyMemberMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDFamilyMemberMO.createdAt, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> FamilyMember? {
        let request = CDFamilyMemberMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func save(_ entity: FamilyMember) async throws {
        try await backgroundContext.perform {
            let request = CDFamilyMemberMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDFamilyMemberMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDFamilyMemberMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: FamilyMember) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDFamilyMemberMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }
}

// MARK: - Body State Repository

final class BodyStateRepositoryImpl: BodyStateRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [BodyState] {
        let request = CDBodyStateMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDBodyStateMO.date, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> BodyState? {
        let request = CDBodyStateMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func fetchLatest() async throws -> [BodyState] {
        let request = CDBodyStateMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDBodyStateMO.date, ascending: false)]
        request.fetchLimit = 4
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func fetchHistory(for type: BodyStateType, days: Int) async throws -> [BodyState] {
        let start = Date().daysAgo(days)
        let request = CDBodyStateMO.fetchRequest()
        request.predicate = NSPredicate(
            format: "stateType == %@ AND date >= %@",
            type.rawValue, start as NSDate
        )
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDBodyStateMO.date, ascending: true)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func fetchByDate(_ date: Date) async throws -> [BodyState] {
        let startOfDay = date.startOfDay
        let endOfDay = date.endOfDay
        let request = CDBodyStateMO.fetchRequest()
        request.predicate = NSPredicate(
            format: "date >= %@ AND date <= %@",
            startOfDay as NSDate, endOfDay as NSDate
        )
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func save(_ entity: BodyState) async throws {
        try await backgroundContext.perform {
            let request = CDBodyStateMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDBodyStateMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDBodyStateMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: BodyState) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDBodyStateMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }
}


// MARK: - Health Event Repository

final class HealthEventRepositoryImpl: HealthEventRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [HealthEvent] {
        let request = CDHealthEventMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthEventMO.eventDate, ascending: false)]
        return try await backgroundContext.perform {
            let results = try self.backgroundContext.fetch(request)
            return results.compactMap { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> HealthEvent? {
        let request = CDHealthEventMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func save(_ entity: HealthEvent) async throws {
        try await backgroundContext.perform {
            let request = CDHealthEventMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDHealthEventMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDHealthEventMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: HealthEvent) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDHealthEventMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }

    func fetchTimeline(from start: Date, to end: Date, familyMemberID: UUID?) async throws -> [HealthEvent] {
        let request = CDHealthEventMO.fetchRequest()
        var predicates = [NSPredicate(format: "eventDate >= %@ AND eventDate <= %@", start as NSDate, end as NSDate)]
        if let id = familyMemberID {
            predicates.append(NSPredicate(format: "familyMemberID == %@", id as CVarArg))
        }
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthEventMO.eventDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func fetch(by type: HealthEventType, familyMemberID: UUID?) async throws -> [HealthEvent] {
        let request = CDHealthEventMO.fetchRequest()
        var predicates = [NSPredicate(format: "eventType == %@", type.rawValue)]
        if let id = familyMemberID {
            predicates.append(NSPredicate(format: "familyMemberID == %@", id as CVarArg))
        }
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthEventMO.eventDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }

    func search(_ query: String, familyMemberID: UUID?) async throws -> [HealthEvent] {
        let request = CDHealthEventMO.fetchRequest()
        var predicates = [
            NSPredicate(format: "summary CONTAINS[cd] %@ OR eventTitle CONTAINS[cd] %@", query, query)
        ]
        if let id = familyMemberID {
            predicates.append(NSPredicate(format: "familyMemberID == %@", id as CVarArg))
        }
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDHealthEventMO.eventDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).compactMap { $0.toDomain() }
        }
    }
}

// MARK: - Attachment Repository (uses FileManager for files, CoreData for metadata)

final class AttachmentRepositoryImpl: AttachmentRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext
    private let fileManager: FileManager

    private var attachmentsDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("Attachments", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
        self.fileManager = FileManager.default
    }

    func fetchAll() async throws -> [Attachment] {
        let request = CDAttachmentMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDAttachmentMO.createdAt, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> Attachment? {
        let request = CDAttachmentMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func fetch(by ids: [UUID]) async throws -> [Attachment] {
        let request = CDAttachmentMO.fetchRequest()
        request.predicate = NSPredicate(format: "id IN %@", ids as CVarArg)
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func save(_ entity: Attachment) async throws {
        try await backgroundContext.perform {
            let request = CDAttachmentMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDAttachmentMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDAttachmentMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: Attachment) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        // Delete file first, then CoreData record
        guard let attachment = try await fetch(by: id) else { return }

        try? fileManager.removeItem(atPath: attachment.filePath)
        if let thumb = attachment.thumbnailPath {
            try? fileManager.removeItem(atPath: thumb)
        }

        try await backgroundContext.perform {
            let request = CDAttachmentMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }

    /// Save image data to disk and create Attachment record
    func saveImage(data: Data, fileName: String? = nil) async throws -> Attachment {
        let name = fileName ?? "IMG_\(UUID().uuidString.prefix(8)).jpg"
        let fileURL = attachmentsDirectory.appendingPathComponent(name)
        try data.write(to: fileURL)

        let attachment = Attachment(
            attachmentType: .image,
            fileName: name,
            filePath: fileURL.path
        )
        try await save(attachment)
        return attachment
    }
}

// MARK: - Medication Record Repository

final class MedicationRecordRepositoryImpl: MedicationRecordRepository {
    private let stack: CoreDataStack
    private let backgroundContext: NSManagedObjectContext

    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        self.backgroundContext = stack.newBackgroundContext()
    }

    func fetchAll() async throws -> [MedicationRecord] {
        let request = CDMedicationRecordMO.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicationRecordMO.startDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetch(by id: UUID) async throws -> MedicationRecord? {
        let request = CDMedicationRecordMO.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        request.fetchLimit = 1
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).first?.toDomain()
        }
    }

    func save(_ entity: MedicationRecord) async throws {
        try await backgroundContext.perform {
            let request = CDMedicationRecordMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", entity.id as CVarArg)
            request.fetchLimit = 1

            let mo: CDMedicationRecordMO
            if let existing = try self.backgroundContext.fetch(request).first {
                mo = existing
            } else {
                mo = CDMedicationRecordMO(context: self.backgroundContext)
            }
            mo.update(from: entity)
            try self.backgroundContext.save()
        }
    }

    func delete(_ entity: MedicationRecord) async throws {
        try await delete(by: entity.id)
    }

    func delete(by id: UUID) async throws {
        try await backgroundContext.perform {
            let request = CDMedicationRecordMO.fetchRequest()
            request.predicate = NSPredicate(format: "id == %@", id as CVarArg)
            request.fetchLimit = 1
            if let mo = try self.backgroundContext.fetch(request).first {
                self.backgroundContext.delete(mo)
                try self.backgroundContext.save()
            }
        }
    }

    func fetchActive(for familyMemberID: UUID?) async throws -> [MedicationRecord] {
        let request = CDMedicationRecordMO.fetchRequest()
        let now = Date()
        var predicates = [
            NSPredicate(format: "(startDate <= %@ OR startDate == nil)", now as NSDate),
            NSPredicate(format: "(endDate >= %@ OR endDate == nil)", now as NSDate)
        ]
        if let id = familyMemberID {
            predicates.append(NSPredicate(format: "familyMemberID == %@", id as CVarArg))
        }
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicationRecordMO.startDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }

    func fetchByDate(_ date: Date) async throws -> [MedicationRecord] {
        let request = CDMedicationRecordMO.fetchRequest()
        request.predicate = NSPredicate(
            format: "(startDate <= %@ OR startDate == nil) AND (endDate >= %@ OR endDate == nil)",
            date as NSDate, date as NSDate
        )
        request.sortDescriptors = [NSSortDescriptor(keyPath: \CDMedicationRecordMO.startDate, ascending: false)]
        return try await backgroundContext.perform {
            try self.backgroundContext.fetch(request).map { $0.toDomain() }
        }
    }
}
