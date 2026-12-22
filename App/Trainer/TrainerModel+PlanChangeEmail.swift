import Foundation
import Insights

extension TrainerModel {
    func recordPlanChange(from before: TrainerPlan?, kind: PlanChangeKind? = nil) {
        guard let store = planChangeEmails, NotificationPreferences(defaults: defaults).planChangeEmail, let after = plan else { return }
        let samePlan = before?.versions.first?.createdAt == after.versions.first?.createdAt
        let previous = samePlan ? before?.versions.last?.number ?? 0 : 0
        let active = before.flatMap { $0.endedOn == nil ? $0.workouts : nil } ?? []
        guard let email = PlanChangeEmailBuilder.email(
            before: active, after: after, versions: after.versions.filter { $0.number > previous }, kind: kind, today: currentDay, now: .now,
            isVisible: isVisible
        ) else { return }
        store.enqueue(email)
        onPlanChangeEmail()
    }
}
