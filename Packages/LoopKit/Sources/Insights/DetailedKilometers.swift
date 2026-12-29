import WorkoutAnalysis

private typealias C = DetailedKilometersConstants

public extension DetailedAnalysis {
    func kilometers(paces: TrainerPaces?) -> [DetailedKilometer] {
        let mainZone = zone(forPace: current.pace, paces: paces)
        return (splits + [partialSplit].compactMap { $0 }).map { split in
            DetailedKilometer(
                split: split, zone: mainZone,
                isClimb: split.climb > split.descent && split.paceSeconds - split.levelPace >= C.climbEffectSeconds,
                partialMeters: split == partialSplit ? partialMeters(split) : nil
            )
        }
    }

    private func partialMeters(_ split: DetailedSplit) -> Double? {
        let kilometer = DetailedAnalysisConstants.metersPerKilometer
        let rest = max(current.kilometers * kilometer - Double(splits.count) * kilometer, split.meters)
        let meters = (rest / C.partialStepMeters).rounded() * C.partialStepMeters
        return meters < kilometer ? meters : nil
    }

    func zone(forPace pace: Double?, paces: TrainerPaces?) -> Int {
        pace.flatMap { pace in paces.map { TrainerZones.zone(forPace: pace, paces: $0) } } ?? defaultZone
    }

    private var defaultZone: Int {
        switch kind {
        case .easy, .long: TrainerZonesConstants.easy
        case .race: TrainerZonesConstants.marathon
        case .tempo: TrainerZonesConstants.threshold
        case .intervals: TrainerZonesConstants.fast
        }
    }
}
