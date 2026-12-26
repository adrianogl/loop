import Foundation

enum DetailedSeriesMath {
    private typealias C = NarrativeDraftConstants

    static func thirds(_ block: DetailedBlock) -> [DetailedThird] {
        guard block.reps.count >= C.longSeriesRepeats else { return [] }
        let size = Double(block.reps.count) / Double(C.thirds)
        return (0 ..< C.thirds).compactMap { index in
            let reps = Array(block.reps[Int((Double(index) * size).rounded()) ..< Int((Double(index + 1) * size).rounded())])
            let paces = reps.filter(\.isFinished).compactMap(\.pace)
            let rates = reps.compactMap(\.heartRate)
            guard let first = reps.first, let last = reps.last, !paces.isEmpty else { return nil }
            return DetailedThird(
                first: first.id, last: last.id, pace: paces.reduce(0, +) / Double(paces.count),
                heartRate: rates.count == reps.count ? Int((Double(rates.reduce(0, +)) / Double(rates.count)).rounded()) : nil
            )
        }
    }

    static func recoveryDrop(_ block: DetailedBlock, drops: [Int: Double]) -> Int? {
        let known = block.reps.compactMap { drops[$0.position] }
        guard !known.isEmpty else { return nil }
        let mean = Int((known.reduce(0, +) / Double(known.count)).rounded())
        return mean > 0 ? mean : nil
    }

    static func spread(_ reps: [DetailedRep]) -> Int? {
        let paces = reps.compactMap(\.pace).map { Int($0.rounded()) }
        guard paces.count == reps.count, let fast = paces.min(), let slow = paces.max() else { return nil }
        return slow - fast
    }

    static func regular(_ block: DetailedBlock) -> (skipsFirst: Bool, reps: [DetailedRep])? {
        let skipsFirst = block.reps.first?.opensAboveTarget == true
        let reps = skipsFirst ? Array(block.reps.dropFirst()) : block.reps
        guard block.target != nil, reps.count >= C.minimumRegularRepeats, reps.allSatisfy(\.isOnTarget) else { return nil }
        return (skipsFirst, reps)
    }
}
