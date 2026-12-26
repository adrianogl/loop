import FITReader
import WorkoutAnalysis

enum BlockSeriesBuilder {
    static func series(_ blocks: [WorkoutBlock]) -> [BlockSeries] {
        blocks.indices.filter { blocks[$0].kind == .active && !blocks[$0].strides }.reduce(into: []) { result, position in
            let block = blocks[position]
            let size = block.prescribed.flatMap { BlockNaming.durationText($0.duration) }
            let target = block.prescribed?.target
            let isRepeat = block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix)
            if let index = result.firstIndex(where: { $0.size == size && $0.target == target && $0.isRepeat == isRepeat }) {
                result[index].positions.append(position)
            } else {
                result.append(BlockSeries(size: size, target: target, isRepeat: isRepeat, positions: [position]))
            }
        }
    }

    static func ordinal(_ position: Int, series: [BlockSeries], blocks: [WorkoutBlock]) -> Int? {
        guard let own = series.first(where: { $0.positions.contains(position) }), let index = own.positions.firstIndex(of: position) else { return nil }
        if series.filter({ $0.size == own.size }).count > 1 { return blocks[position].ordinal }
        return own.positions.count > 1 ? index + 1 : nil
    }
}
