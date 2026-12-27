enum PredictionSeriesConstants {
    static let queueCompactionThreshold = 64
    static let eventFraction = 0.0006
    static let minimumEventSeconds = 0.5
    static let metersPerKilometer = 1_000.0
    static let causePriority: [EffortKind] = [.race, .threshold, .interval, .split5k, .split1k]
}
