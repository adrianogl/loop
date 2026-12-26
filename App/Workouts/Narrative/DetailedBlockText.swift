import WorkoutAnalysis

enum DetailedBlockText {
    private typealias C = DetailedBlockConstants

    static func result(_ block: DetailedBlock, metric: DetailedKilometerMetric) -> String? {
        switch metric {
        case .pace: block.pace.map { String(format: C.paceResultFormat, WorkoutFormat.clock($0)) }
        case .heartRate: block.heartRate.map { String(format: C.heartRateResultFormat, $0) }
        }
    }

    static func caption(_ block: DetailedBlock, metric: DetailedKilometerMetric, explains: Bool) -> String? {
        guard block.role == .series else { return parts(block) }
        if metric == .heartRate { return String(format: C.heartRateCaptionFormat, block.noun) }
        let items = [target(block).map { String(format: C.targetFormat, $0) }, explains ? C.higherIsFaster : nil].compactMap { $0 }
        return items.isEmpty ? nil : items.joined(separator: C.captionSeparator)
    }

    static func target(_ block: DetailedBlock) -> String? {
        guard let target = block.target, let text = SessionEffortText.target(target) else { return nil }
        let range = text.replacingOccurrences(of: C.rangeDash, with: C.rangeSeparator)
        if case .speed = target { return String(format: C.paceResultFormat, range) }
        return range
    }

    static func parts(_ block: DetailedBlock) -> String? {
        let items = [block.meters > 0 ? WorkoutFormat.blockDistance(block.meters) : nil, block.strides].compactMap { $0 }
        return items.isEmpty ? nil : items.joined(separator: C.andSeparator)
    }

    static func spoken(_ rep: DetailedRep, block: DetailedBlock, metric: DetailedKilometerMetric) -> String {
        let value = metric == .pace
            ? rep.pace.map { String(format: C.paceResultFormat, WorkoutFormat.clock($0)) }
            : rep.heartRate.map { String(format: C.heartRateResultFormat, $0) }
        return String(format: C.spokenFormat, rep.id, block.noun, value ?? C.missing)
    }
}
