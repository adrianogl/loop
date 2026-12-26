import FITReader

struct BlockSeries: Equatable {
    let size: String?
    let target: StepTarget?
    let isRepeat: Bool
    var positions: [Int]
}
