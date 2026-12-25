import Insights
import LoopCore

enum TrainerReorderChange {
    private typealias T = TrainerReorderText

    static func changed(_ day: Day, from initial: TrainerReorderDraft, to draft: TrainerReorderDraft) -> Bool {
        let before = initial.workout(on: day)
        let after = draft.workout(on: day)
        return before?.kind != after?.kind || before?.title != after?.title || before?.totalMeters != after?.totalMeters || before?.steps != after?.steps
    }

    static func fixed(_ day: Day, draft: TrainerReorderDraft, planned: TrainerWorkout?, done: Bool) -> (title: String, tag: String?) {
        if let choice = draft.doneChoices[day] {
            let title = choice.source.flatMap { draft.workouts[$0]?.title } ?? TrainerDoneSwapText.extraRun
            return (title, TrainerReorderConstants.doneMark + " " + T.done)
        }
        let sources: [TrainerReorderSource] = [.planned(day), .original(day)]
        if !done, sources.contains(where: { draft.missed.contains($0) && draft.slot(of: $0) != nil }) { return (T.rest, nil) }
        let title = (draft.restoredPast[day] ?? planned)?.title ?? T.rest
        if done { return (title, TrainerReorderConstants.doneMark + " " + T.done) }
        return (title, draft.tray.contains { $0.day == day && draft.missed.contains($0) } ? T.notDone : nil)
    }
}
