func activeSpans(_ blocks: [WorkoutBlock]) -> [BlockSpan] {
    let starts = blocks.flatMap(\.laps).map(\.startOffset).sorted()
    return blocks.filter { $0.kind == .active }.compactMap { block in
        guard let first = block.laps.first, let last = block.laps.last else { return nil }
        let end = starts.first { $0 > last.startOffset } ?? last.startOffset + last.timerSeconds
        return end > first.startOffset ? BlockSpan(block: block, range: first.startOffset...end) : nil
    }
}
