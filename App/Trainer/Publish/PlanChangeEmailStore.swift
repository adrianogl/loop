import Foundation

struct PlanChangeEmailStore: @unchecked Sendable {
    var defaults: UserDefaults = AccountScope.current.defaults
    var now: () -> Date = { .now }

    private typealias C = PlanChangeEmailConstants

    func pending() -> [PlanChangePending] {
        let items = defaults.data(forKey: C.pendingKey).flatMap { try? JSONDecoder().decode([PlanChangePending].self, from: $0) } ?? []
        let oldest = now().addingTimeInterval(-C.maxAge)
        return items.filter { $0.queuedAt >= oldest }
    }

    func enqueue(_ email: PlanChangeEmail) {
        save(Array((pending() + [PlanChangePending(email: email, queuedAt: now())]).suffix(C.pendingLimit)))
    }

    func remove(eventId: String) {
        save(pending().filter { $0.email.eventId != eventId })
    }

    func keepNewest() {
        save(Array(pending().suffix(1)))
    }

    func clear() {
        defaults.removeObject(forKey: C.pendingKey)
    }

    private func save(_ items: [PlanChangePending]) {
        guard !items.isEmpty else { return clear() }
        defaults.set(try? JSONEncoder().encode(items), forKey: C.pendingKey)
    }
}
