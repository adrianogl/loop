struct TrainerPlanProfileRow: Identifiable, Equatable {
    let title: String
    let level: Int
    let levels: Int
    let word: String
    let detail: String

    var id: String { title }
}
