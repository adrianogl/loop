public enum ReliefFilter {
    private typealias C = ReliefConstants

    public static func filtered(_ altitudes: [Double]) -> [Double] {
        let reach = window(samples: altitudes.count) / 2
        return windowed(windowed(altitudes, reach: reach, by: median), reach: reach, by: mean)
    }

    static func window(samples: Int) -> Int {
        let share = samples / C.windowsPerCourse
        let odd = share.isMultiple(of: 2) ? share - 1 : share
        return min(max(odd, C.shortestFilterWindow), C.filterWindow)
    }

    private static func windowed(_ values: [Double], reach: Int, by reduce: ([Double]) -> Double?) -> [Double] {
        values.indices.map { index in
            let window = values[max(index - reach, 0)...min(index + reach, values.count - 1)]
            return reduce(Array(window)) ?? values[index]
        }
    }
}
