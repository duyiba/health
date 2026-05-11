import Foundation
import Observation

@Observable
final class TimelineViewModel {
    var events: [HealthEvent] = []
    var familyMembers: [FamilyMember] = []
    var selectedFamilyID: UUID?
    var selectedType: HealthEventType?
    var isLoading = false

    private let eventRepository: any HealthEventRepository
    private let familyRepository: any FamilyMemberRepository

    init(
        eventRepository: any HealthEventRepository = HealthEventRepositoryImpl(),
        familyRepository: any FamilyMemberRepository = FamilyMemberRepositoryImpl()
    ) {
        self.eventRepository = eventRepository
        self.familyRepository = familyRepository
    }

    var groupedEvents: [(date: String, events: [HealthEvent])] {
        let calendar = Calendar.current
        let filtered = filteredEvents
        let grouped = Dictionary(grouping: filtered) { event in
            if calendar.isDateInToday(event.eventDate) {
                return "今天"
            } else if calendar.isDateInYesterday(event.eventDate) {
                return "昨天"
            } else if calendar.isDate(event.eventDate, equalTo: Date(), toGranularity: .weekOfYear) {
                return "本周"
            } else {
                return event.eventDate.formatted("yyyy年M月")
            }
        }
        return grouped
            .map { (date: $0.key, events: $0.value.sorted { $0.eventDate > $1.eventDate }) }
            .sorted { lhs, rhs in
                let order = ["今天": 3, "昨天": 2, "本周": 1]
                return (order[lhs.date] ?? 0) > (order[rhs.date] ?? 0)
            }
    }

    private var filteredEvents: [HealthEvent] {
        var result = events
        if let id = selectedFamilyID {
            result = result.filter { $0.familyMemberID == id }
        }
        if let type = selectedType {
            result = result.filter { $0.type == type }
        }
        return result.sorted { $0.eventDate > $1.eventDate }
    }

    func loadEvents() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let allEvents = try await eventRepository.fetchAll()
            events = allEvents.sorted { $0.eventDate > $1.eventDate }
            familyMembers = try await familyRepository.fetchAll()
        } catch {}
    }

    func saveEvent(_ event: HealthEvent) async {
        do {
            try await eventRepository.save(event)
            await loadEvents()
        } catch {}
    }

    func updateEvent(_ event: HealthEvent) async {
        do {
            try await eventRepository.save(event)
            await loadEvents()
        } catch {}
    }

    func deleteEvent(_ event: HealthEvent) async {
        do {
            try await eventRepository.delete(event)
            await loadEvents()
        } catch {}
    }

    func selectFamily(_ id: UUID?) { selectedFamilyID = id }
    func selectType(_ type: HealthEventType?) { selectedType = type }
}
