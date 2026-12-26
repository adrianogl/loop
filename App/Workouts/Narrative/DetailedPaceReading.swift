struct DetailedPaceReading: Equatable {
    private(set) var shape: DetailedPaceShape
    let first: Int
    let last: Int
    let fastest: Int
    let slowest: Int

    private typealias C = DetailedPaceReadingConstants

    init?(_ values: [Double]) {
        let paces = values.map { $0.rounded() }
        guard paces.count > 1, let fast = paces.min(), let slow = paces.max(), let fastest = paces.firstIndex(of: fast), let slowest = paces.firstIndex(of: slow) else { return nil }
        first = 0
        last = paces.count - 1
        self.fastest = fastest
        self.slowest = slowest
        let change = paces[last] - paces[first]
        shape = if slow - fast < C.minimumRange {
            .steady
        } else if slow - paces[first] >= C.step, slow - paces[last] >= C.step {
            change >= C.step ? .partlyRecovered : .recovered
        } else if change >= C.step {
            .faded
        } else if change <= -C.step {
            .built
        } else {
            .uneven
        }
    }

    init?(_ reps: [DetailedRep]) {
        self.init(reps.compactMap(\.pace))
        guard reps[first].opensAboveTarget else { return }
        if shape == .partlyRecovered, reps[last].isOnTarget { shape = .recovered }
        if shape == .faded, reps.dropFirst().allSatisfy(\.isOnTarget) { shape = .settled }
    }
}
