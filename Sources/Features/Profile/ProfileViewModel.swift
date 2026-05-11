import SwiftUI
import Observation

@Observable
final class ProfileViewModel {
    var name = ""
    var dateOfBirth: Date?
    var biologicalSex: BiologicalSex = .male
    var bloodType: BloodType = .unknown
    var heightString = ""
    var weightString = ""
    var medicalHistory: [String] = []
    var allergies: [String] = []

    var newHistoryItem = ""
    var newAllergyItem = ""

    var isLoading = false
    var isSaving = false
    var errorMessage: String?
    var saveSuccess = false

    private var profileID: UUID?
    private let stack = CoreDataStack.shared

    var height: Double? { Double(heightString) }
    var weight: Double? { Double(weightString) }
    var bmi: Double? {
        guard let h = height, let w = weight, h > 0 else { return nil }
        let hm = h / 100.0
        return (w / (hm * hm)).roundedToDecimal1
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let context = stack.newBackgroundContext()
        do {
            let data = try await context.perform { () -> ProfileData? in
                let request = CDUserProfileMO.fetchRequest()
                request.fetchLimit = 1
                guard let mo = try context.fetch(request).first else { return nil }
                return ProfileData(
                    id: mo.id,
                    name: mo.name,
                    dateOfBirth: mo.dateOfBirth,
                    biologicalSex: mo.biologicalSex,
                    bloodType: mo.bloodType,
                    height: mo.height,
                    weight: mo.weight,
                    medicalHistory: mo.medicalHistory,
                    allergies: mo.allergies
                )
            }

            if let data = data {
                profileID = data.id
                name = data.name ?? ""
                dateOfBirth = data.dateOfBirth
                biologicalSex = data.biologicalSex.flatMap { BiologicalSex(rawValue: $0) } ?? .male
                bloodType = data.bloodType.flatMap { BloodType(rawValue: $0) } ?? .unknown
                if data.height > 0 { heightString = String(data.height) }
                if data.weight > 0 { weightString = String(data.weight) }
                medicalHistory = decodeArray(data.medicalHistory)
                allergies = decodeArray(data.allergies)
            }
        } catch {
            errorMessage = "加载失败：\(error.localizedDescription)"
        }
    }

    func save() async {
        isSaving = true
        saveSuccess = false
        defer { isSaving = false }

        let context = stack.newBackgroundContext()
        let pid = profileID
        let savedName = name
        let savedDOB = dateOfBirth
        let savedSex = biologicalSex
        let savedBT = bloodType
        let savedHeight = Double(heightString) ?? 0
        let savedWeight = Double(weightString) ?? 0
        let savedHistory = encodeArray(medicalHistory)
        let savedAllergies = encodeArray(allergies)

        do {
            let savedID = try await context.perform { () -> UUID in
                let request = CDUserProfileMO.fetchRequest()
                request.fetchLimit = 1
                let mo: CDUserProfileMO
                if let existing = try context.fetch(request).first {
                    mo = existing
                } else {
                    mo = CDUserProfileMO(context: context)
                }
                mo.id = pid ?? UUID()
                mo.name = savedName.isEmpty ? nil : savedName
                mo.dateOfBirth = savedDOB
                mo.biologicalSex = savedSex.rawValue
                mo.bloodType = savedBT.rawValue
                mo.height = savedHeight
                mo.weight = savedWeight
                mo.medicalHistory = savedHistory
                mo.allergies = savedAllergies
                mo.updatedAt = Date()
                try context.save()
                return mo.id
            }

            profileID = savedID
            saveSuccess = true
            errorMessage = nil
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }

    func addHistory(_ item: String) {
        let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !medicalHistory.contains(trimmed) else { return }
        medicalHistory.append(trimmed)
    }

    func removeHistory(at index: Int) {
        guard medicalHistory.indices.contains(index) else { return }
        medicalHistory.remove(at: index)
    }

    func addAllergy(_ item: String) {
        let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !allergies.contains(trimmed) else { return }
        allergies.append(trimmed)
    }

    func removeAllergy(at index: Int) {
        guard allergies.indices.contains(index) else { return }
        allergies.remove(at: index)
    }

    private func decodeArray(_ data: Data?) -> [String] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private func encodeArray(_ array: [String]) -> Data? {
        try? JSONEncoder().encode(array)
    }
}

// MARK: - Helper Types

private struct ProfileData {
    let id: UUID
    let name: String?
    let dateOfBirth: Date?
    let biologicalSex: String?
    let bloodType: String?
    let height: Double
    let weight: Double
    let medicalHistory: Data?
    let allergies: Data?
}
