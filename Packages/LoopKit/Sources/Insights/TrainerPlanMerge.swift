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
}
