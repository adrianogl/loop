import CoreGraphics

struct TrainerShapeLayout {
    let spacing: CGFloat
    let widths: [CGFloat]

    private typealias C = TrainerConstants

    init(bars: [TrainerShapeBar], width: CGFloat) {
        let turns = CGFloat(bars.filter(\.turnsAfter).count)
        let gaps = CGFloat(max(bars.count - 1, 0)) + turns
        let fixed = CGFloat(bars.count) * C.shapeMinimumWidth + turns * C.turnMarkWidth
        spacing = gaps > 0 ? min(C.shapeSpacing, max(width - fixed, 0) / gaps) : 0
        let available = max(width - spacing * gaps - turns * C.turnMarkWidth, 0)
        let rest = min(C.shapeRestWidth, available / CGFloat(max(bars.count, 1)))
        let active = bars.filter { !$0.isRest }
        let activeWidth = max(available - rest * CGFloat(bars.count - active.count), 0)
        let minimum = min(C.shapeMinimumWidth, activeWidth / CGFloat(max(active.count, 1)))
        var small: Set<Int> = []
        var scale: CGFloat = 0
        while true {
            let large = active.filter { !small.contains($0.id) }
            let meters = large.reduce(0) { $0 + $1.meters }
            scale = meters > 0 ? (activeWidth - CGFloat(small.count) * minimum) / meters : 0
            let next = large.filter { $0.meters * scale < minimum }.map(\.id)
            if next.isEmpty || meters <= 0 { break }
            small.formUnion(next)
        }
        widths = bars.map { bar in
            if bar.isRest { return rest }
            return small.contains(bar.id) ? minimum : bar.meters * scale
        }
    }
}
