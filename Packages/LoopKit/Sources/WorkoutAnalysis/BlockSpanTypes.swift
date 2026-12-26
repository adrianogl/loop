struct BlockSpan {
    let block: WorkoutBlock
    let range: ClosedRange<Double>

    var seconds: Double { range.upperBound - range.lowerBound }
}
