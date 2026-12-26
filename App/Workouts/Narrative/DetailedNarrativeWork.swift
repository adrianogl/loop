struct DetailedNarrativeWork {
    let noun: String
    let part: String
    let count: Int
    let onTarget: Int
    let meters: Double
    let pace: Double
    let seconds: Double
    let hasTarget: Bool

    init?(_ blocks: [DetailedBlock]) {
        let series = blocks.filter { $0.role == .series }
        meters = series.reduce(0) { $0 + $1.meters }
        let paced = series.reduce(0) { $0 + ($1.pace ?? 0) * $1.meters }
        guard meters > 0, paced > 0 else { return nil }
        pace = paced / meters
        seconds = paced / WorkoutConstants.metersPerKilometer
        let nouns = Set(series.map(\.pluralNoun))
        count = series.reduce(0) { $0 + $1.reps.count }
        noun = count == 1 ? series[0].noun : nouns.count == 1 ? series[0].pluralNoun : BlockNamingConstants.blockPlural
        part = String(format: count == 1 ? DetailedNarrativeFallbackConstants.partOneFormat : DetailedNarrativeFallbackConstants.partManyFormat, noun)
        onTarget = series.reduce(0) { $0 + $1.reps.filter(\.isOnTarget).count }
        hasTarget = series.allSatisfy { $0.target != nil }
    }
}
