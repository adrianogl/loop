struct StretchNumber: Identifiable, Equatable {
    let value: String
    let caption: String
    let note: String?

    var id: String { caption }
}

struct StretchAverages: Equatable {
    let cadence: Double?
    let strideMeters: Double?
    let stanceMilliseconds: Double?
}

struct StretchCurve: Equatable {
    let title: String
    let range: String
    let values: [Double]
    let band: ClosedRange<Double>?
    let isInverted: Bool
    let minimumSpan: Double
}
