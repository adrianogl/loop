import LoopCore

struct TrainerMissedRow: Identifiable, Equatable {
    let day: Day
    let before: String
    let after: String
    var tag: String? = nil

    var id: String { day.iso }
    var changed: Bool { before != after }
}
