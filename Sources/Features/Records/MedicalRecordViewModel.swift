import SwiftUI
import Observation

@Observable
final class MedicalRecordViewModel {
    var records: [MedicalRecord] = []
    var filteredRecords: [MedicalRecord] = []
    var familyMembers: [FamilyMember] = []
    var selectedFamilyMemberID: UUID?
    var searchText = ""
    var selectedFilter: RecordFilter = .all
    var isLoading = false
    var errorMessage: String?

    private let repository: any MedicalRecordRepository
    private let familyRepository: any FamilyMemberRepository
    private let ocrService: OCRServiceProtocol

    init(
        repository: any MedicalRecordRepository = MedicalRecordRepositoryImpl(),
        familyRepository: any FamilyMemberRepository = FamilyMemberRepositoryImpl(),
        ocrService: OCRServiceProtocol = OCRService.shared
    ) {
        self.repository = repository
        self.familyRepository = familyRepository
        self.ocrService = ocrService
    }

    var selectedMemberName: String? {
        guard let id = selectedFamilyMemberID else { return nil }
        return familyMembers.first(where: { $0.id == id })?.name
    }

    func loadRecords() async {
        isLoading = true
        defer { isLoading = false }

        async let recordsTask = repository.fetchAll()
        async let familyTask = (try? familyRepository.fetchAll()) ?? []

        do {
            records = try await recordsTask
            familyMembers = await familyTask
            applyFilter()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importFromImage(_ imageData: Data, familyMemberID: UUID?) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let useCase = ImportMedicalRecordUseCase(
                recordRepository: repository,
                ocrService: ocrService
            )
            var record = try await useCase.execute(from: imageData)
            record.familyMemberID = familyMemberID
            try await repository.save(record)
            records.insert(record, at: 0)
            applyFilter()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveRecord(_ record: MedicalRecord) async {
        do {
            try await repository.save(record)
            records.insert(record, at: 0)
            applyFilter()
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }

    func deleteRecord(_ record: MedicalRecord) async {
        do {
            try await repository.delete(record)
            records.removeAll { $0.id == record.id }
            applyFilter()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func selectFamilyMember(_ id: UUID?) {
        selectedFamilyMemberID = id
        applyFilter()
    }

    func applyFilter() {
        var result = records

        // Family member filter
        if let memberID = selectedFamilyMemberID {
            result = result.filter { $0.familyMemberID == memberID }
        }

        // Text search
        if searchText.isNotEmpty {
            result = result.filter { record in
                record.hospitalName?.localizedCaseInsensitiveContains(searchText) == true ||
                record.examinationType?.localizedCaseInsensitiveContains(searchText) == true ||
                record.doctorConclusion?.localizedCaseInsensitiveContains(searchText) == true
            }
        }

        // Date filter
        switch selectedFilter {
        case .all: break
        case .lastMonth:
            let cutoff = Date().daysAgo(30)
            result = result.filter { $0.examinationDate >= cutoff }
        case .lastThreeMonths:
            let cutoff = Date().daysAgo(90)
            result = result.filter { $0.examinationDate >= cutoff }
        case .lastYear:
            let cutoff = Date().daysAgo(365)
            result = result.filter { $0.examinationDate >= cutoff }
        }

        filteredRecords = result
    }
}

enum RecordFilter: String, CaseIterable {
    case all = "全部"
    case lastMonth = "近一个月"
    case lastThreeMonths = "近三个月"
    case lastYear = "近一年"
}
