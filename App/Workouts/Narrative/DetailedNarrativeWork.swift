struct DetailedNarrativeWork {
    let noun: String
    let count: Int
    let onTarget: Int
    let meters: Double
    let pace: Double
    let hasTarget: Bool

    init?(_ blocks: [DetailedBlock]) {
        let series = blocks.filter { $0.role == .series }
        meters = series.reduce(0) { $0 + $1.meters }
        let seconds = series.reduce(0) { $0 + ($1.pace ?? 0) * $1.meters }
        guard meters > 0, seconds > 0 else { return nil }
        pace = seconds / meters
        let nouns = Set(series.map(\.pluralNoun))
        noun = nouns.count == 1 ? series[0].pluralNoun : BlockNamingConstants.blockPlural
        count = series.reduce(0) { $0 + $1.reps.count }
        onTarget = series.reduce(0) { $0 + $1.reps.filter(\.isOnTarget).count }
        hasTarget = series.allSatisfy { $0.target != nil }
    }
}
