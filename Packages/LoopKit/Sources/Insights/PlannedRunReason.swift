import LoopCore

private typealias T = PlannedRunReasonText

extension PlannedRunReader {
    public static func reason(for run: PlannedRun, paces: TrainerPaces?) -> TrainerReason {
        TrainerReason(purpose: T.purpose(run.kind), format: T.format(run), pace: pace(run, paces: paces))
    }

    private static func pace(_ run: PlannedRun, paces: TrainerPaces?) -> String {
        guard !run.paces.isEmpty else { return run.hasHeartRateTarget ? T.heartRateOnly : T.noPace }
        guard let paces, paces.thresholdSource != .fallback,
              let band = TrainerZones.paceBand(zone: TrainerZonesConstants.threshold, paces: paces) else { return T.source }
        let relations = Set(run.paces.map { pace -> PlannedPaceRelation in
            let middle = (pace.fastest + pace.slowest) / 2
            if middle < band.low { return .faster }
            return middle > band.high ? .slower : .within
        })
        guard relations.count == 1, let relation = relations.first else { return T.source }
        return "\(T.source) \(T.threshold(relation, pace: paces.threshold))"
    }
}

enum PlannedPaceRelation: Sendable {
    case faster
    case within
    case slower
}
