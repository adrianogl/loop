import WorkoutAnalysis

enum WorkoutSectionText {
    private typealias C = WorkoutBarConstants

    static func heartRate(_ value: Int, zone: Int?) -> String {
        let text = String(format: C.heartRateFormat, value)
        return zone.map { "\(text) \(ZoneText.short($0))" } ?? text
    }

    static func heartRate(_ block: WorkoutBlock) -> String? {
        block.avgHeartRate.map { heartRate($0, zone: block.dominantZone) }
    }

    static func title(_ bar: WorkoutBar) -> String {
        guard bar.isPause else {
            return bar.block.status == .incomplete ? [bar.name, C.incomplete].joined(separator: C.separator) : bar.name
        }
        guard case .distance? = bar.block.prescribed?.duration, let size = bar.block.prescribed.flatMap({ BlockNaming.durationText($0.duration) }) else { return bar.name }
        return "\(bar.name) \(BlockNamingConstants.of) \(size)"
    }

    static func value(_ bar: WorkoutBar) -> String {
        guard !bar.isMissing else { return C.notDone }
        return bar.isPause ? WorkoutListModel.clockText(bar.block.seconds) : WorkoutBarText.value(bar)
    }
}
