import SwiftUI
import Observation

@Observable
final class FamilyViewModel {
    var members: [FamilyMember] = []
    var isLoading = false
    var errorMessage: String?
    var showDeleteAlert = false
    var memberToDelete: FamilyMember?

    private let repository: any FamilyMemberRepository

    init(repository: any FamilyMemberRepository = FamilyMemberRepositoryImpl()) {
        self.repository = repository
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            members = try await repository.fetchAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func save(_ member: FamilyMember) async {
        do {
            try await repository.save(member)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ member: FamilyMember) async {
        do {
            try await repository.delete(member)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
