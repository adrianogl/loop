public enum ReliefFilter {
    public static func filtered(_ altitudes: [Double]) -> [Double] {
        windowed(windowed(altitudes, by: median), by: mean)
    }

    private static func windowed(_ values: [Double], by reduce: ([Double]) -> Double?) -> [Double] {
        let reach = ReliefConstants.filterWindow / 2
        return values.indices.map { index in
            let window = values[max(index - reach, 0)...min(index + reach, values.count - 1)]
            return reduce(Array(window)) ?? values[index]
        }
    }
}
