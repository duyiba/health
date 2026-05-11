import SwiftUI
import Observation

@Observable
final class ClinicSummaryViewModel {
    var currentSummary: HealthSummary?
    var isGenerating = false
    var errorMessage: String?
    var phase: GenerationPhase = .idle

    enum GenerationPhase {
        case idle, loading, loaded, empty, error
    }

    func generate() async {
        isGenerating = true
        phase = .loading
        errorMessage = nil
        defer { isGenerating = false }

        do {
            let summary = try await buildSummary()
            currentSummary = summary
            phase = summaryHasContent(summary) ? .loaded : .empty
        } catch {
            errorMessage = error.localizedDescription
            phase = .error
        }
    }

    func exportPDF() async -> Data? {
        guard let summary = currentSummary else { return nil }
        do {
            return try await PDFExporter.shared.export(summary: summary)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    // MARK: - Private

    private func buildSummary() async throws -> HealthSummary {
        let container = DependencyContainer.shared
        let profile = await container.userProfile
        let ruleEngine = container.ruleEngine

        let useCase = GenerateHealthSummaryUseCase(
            metricRepository: container.metricRepository,
            recordRepository: container.medicalRecordRepository,
            bodyStateRepository: container.bodyStateRepository,
            ruleEngine: ruleEngine,
            userProfile: profile
        )

        return try await useCase.execute()
    }

    private func summaryHasContent(_ summary: HealthSummary) -> Bool {
        summary.recentBodyStates.isNotEmpty ||
        summary.trendAnalyses.isNotEmpty ||
        summary.recentRecords.isNotEmpty ||
        summary.timeline.isNotEmpty
    }
}
