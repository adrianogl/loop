import Foundation

extension TrainerPlan {
    public func losesCycleDecisions(to incoming: TrainerPlan) -> Bool {
        guard (incoming.rulesVersion ?? 0) < (rulesVersion ?? 0), versions.first?.createdAt == incoming.versions.first?.createdAt else { return false }
        return cycle?.focus != incoming.cycle?.focus
            || cycle?.emphasis != incoming.cycle?.emphasis
            || cycleChoices != incoming.cycleChoices
            || renewalChoice != incoming.renewalChoice
            || longFinish != incoming.longFinish
    }

    public func losesPendingChanges(to incoming: TrainerPlan) -> Bool {
        guard versions.first?.createdAt == incoming.versions.first?.createdAt else { return false }
        return versions.contains { version in
            !version.trigger.isAutomatic && !incoming.versions.contains {
                $0.createdAt == version.createdAt && $0.trigger == version.trigger && $0.summary == version.summary
            }
        }
    }
}
