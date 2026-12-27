import FITReader
import SwiftUI
import WorkoutAnalysis

struct WorkoutChartLayout {
    let bars: [WorkoutChartBar]
    let groups: [WorkoutChartGroup]
    let points: [WorkoutChartPoint]
    let numbered: Set<Int>
    let labeled: Set<Int>

    private typealias C = WorkoutChartConstants

    init(_ source: [WorkoutBarGroup], strides: Set<Int>, width: CGFloat) {
        let count = source.reduce(0) { $0 + $1.bars.count }
        let spacing = count > WorkoutBarConstants.denseBars ? WorkoutBarConstants.denseSpacing : WorkoutBarConstants.barSpacing
        let widths = WeightedRow(
            items: source.map { group in
                WeightedRow.Item(weight: group.bars.reduce(0) { $0 + WorkoutBarScale.weight($1) }, fixed: CGFloat(group.bars.count - 1) * spacing)
            },
            spacing: WorkoutBarConstants.groupSpacing, minimum: min(WorkoutBarConstants.minimumGroupWidth, width / CGFloat(max(source.count, 1) * 2))
        ).widths(total: width)
        var x: CGFloat = 0
        var bars: [WorkoutChartBar] = []
        var groups: [WorkoutChartGroup] = []
        for (group, groupWidth) in zip(source, widths) {
            groups.append(WorkoutChartGroup(id: group.id, title: group.title, averagePace: group.averages.paceSeconds, x: x, width: groupWidth))
            var barX = x
            let row = WeightedRow(items: group.bars.map { WeightedRow.Item(weight: WorkoutBarScale.weight($0)) }, spacing: spacing)
            for (bar, barWidth) in zip(group.bars, row.widths(total: groupWidth)) {
                bars.append(WorkoutChartBar(bar: bar, x: barX, width: barWidth))
                barX += barWidth + spacing
            }
            x += groupWidth + WorkoutBarConstants.groupSpacing
        }
        self.bars = bars
        self.groups = groups
        points = bars.compactMap { item in
            guard !item.bar.isPause, !item.bar.isMissing, !strides.contains(item.id), let heartRate = item.bar.block.avgHeartRate else { return nil }
            return WorkoutChartPoint(id: item.id, x: item.middle, heartRate: heartRate)
        }
        numbered = Self.numbered(bars)
        labeled = Self.spaced(points.map(\.x), by: C.dotLabelSpacing)
    }

    func parts(_ sections: [WorkoutSection], width: CGFloat) -> [WorkoutChartPart] {
        let owners = Dictionary(uniqueKeysWithValues: WorkoutChartText.mains(sections).flatMap { section in section.efforts.map { ($0.id, section) } })
        var runs: [(section: WorkoutSection, first: WorkoutChartBar, last: WorkoutChartBar)] = []
        for bar in bars {
            guard let section = owners[bar.id] else { continue }
            if let last = runs.last, last.section.id == section.id {
                runs[runs.count - 1].last = bar
            } else {
                runs.append((section, bar, bar))
            }
        }
        return runs.indices.map { index in
            let start = index == 0 ? 0 : (runs[index - 1].last.x + runs[index - 1].last.width + runs[index].first.x) / 2
            let end = index == runs.count - 1 ? width : (runs[index].last.x + runs[index].last.width + runs[index + 1].first.x) / 2
            return WorkoutChartPart(id: index, section: runs[index].section, x: start, width: max(end - start, 0))
        }
    }

    private static func numbered(_ bars: [WorkoutChartBar]) -> Set<Int> {
        let shown = bars.filter { $0.bar.number != nil }
        let isTight = zip(shown, shown.dropFirst()).contains { $1.middle - $0.middle < C.numberSpacing }
        return Set(shown.filter { !isTight || $0.bar.number == 1 || ($0.bar.number ?? 0) % C.numberStep == 0 }.map(\.id))
    }

    private static func spaced(_ positions: [CGFloat], by gap: CGFloat) -> Set<Int> {
        guard let end = positions.last else { return [] }
        var chosen = [0]
        for index in positions.indices.dropFirst().dropLast() where positions[index] - positions[chosen[chosen.count - 1]] >= gap && end - positions[index] >= gap {
            chosen.append(index)
        }
        return Set(chosen + [positions.count - 1])
    }
}
