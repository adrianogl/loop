import Foundation
import Insights

enum TrainerChangesText {
    private typealias C = TrainerChangesConstants

    static func headline(_ version: TrainerVersion, plan: TrainerPlan? = nil) -> String {
        let trigger = TrainerText.triggerText(version, plan: plan)
        guard let first = trigger.first else { return TrainerText.noChanges }
        return first.uppercased() + trigger.dropFirst() + C.period
    }

    static func count(_ version: TrainerVersion) -> String { "\(version.changes.count)" }

    static func countCaption(_ version: TrainerVersion) -> String {
        version.changes.count == 1 ? C.oneChange : C.changesCaption
    }

    static func olderVersions(_ count: Int) -> String {
        count == 1 ? C.oneOlderVersion : String(format: C.olderVersionsFormat, count)
    }

    static func versionLine(_ version: TrainerVersion, plan: TrainerPlan? = nil) -> String {
        TrainerPlanPageText.version(version) + C.separator + TrainerText.triggerText(version.trigger, plan: plan)
    }
}
