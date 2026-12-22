struct EvolutionZoneScale: Equatable {
    let maximum: Double
    let step: Double

    var marks: [Double] { Array(stride(from: 0, through: maximum, by: step)) }

    static func fitting(_ values: [Double]) -> EvolutionZoneScale {
        let peak = values.max() ?? 0
        let scales = EvolutionZonesConstants.scales
        return scales.first { $0.maximum >= peak } ?? scales[scales.count - 1]
    }
}
