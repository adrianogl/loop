import LoopCore
import Metrics

enum RaceAxisBuilder {
    private typealias B = RaceBlockConstants
    private typealias C = RaceAxisConstants

    static func weeks(_ weeks: [BlockWeek], blockStart: Day, today: Day) -> [RaceAxisLabel] {
        guard weeks.count > 1, let first = weeks.first?.start else { return [] }
        let last = weeks.count - 1
        func position(_ index: Int) -> Double { (Double(index) + 0.5) / Double(weeks.count) }
        let block = String(format: B.blockFormat, blockStart.day, blockStart.month)
        var labels = [RaceAxisLabel(text: blockStart == first ? block : String(format: B.dateFormat, first.day, first.month), position: 0)]
        if let index = weeks.firstIndex(where: { $0.start == today.weekStart }), index > 0, index < last {
            labels.append(RaceAxisLabel(text: B.today, position: position(index)))
        }
        if let index = weeks.firstIndex(where: { $0.start == blockStart }), index > 0, index < last {
            labels.append(RaceAxisLabel(text: block, position: position(index)))
        }
        labels.append(RaceAxisLabel(text: B.race, position: 1))
        return labels.sorted { $0.position < $1.position }
    }

    static func kilometers(_ count: Int) -> [RaceAxisLabel] {
        guard count > 1 else { return [] }
        let step = count > C.longRaceKms ? C.longKmStep : C.kmStep
        let middle = stride(from: step, to: count - step / 2, by: step).map {
            RaceAxisLabel(text: "\($0)", position: (Double($0) - 0.5) / Double(count))
        }
        return [RaceAxisLabel(text: String(format: C.kmFormat, 1), position: 0)] + middle + [RaceAxisLabel(text: "\(count)", position: 1)]
    }
}
