import Foundation

private typealias C = SameEffortConstants

func dropChance(from before: [Double], to now: [Double], smallest: Double) -> Double {
    guard before.count > 1, now.count > 1, let old = average(before), let new = average(now) else { return 0 }
    let freedom = Double(before.count + now.count - 2)
    let pooled = (squares(before, around: old) + squares(now, around: new)) / freedom
    let error = (pooled * (1 / Double(before.count) + 1 / Double(now.count))).squareRoot()
    guard error > 0 else { return old - new > smallest ? 1 : 0 }
    return studentCDF((old - new - smallest) / error, freedom: freedom)
}

private func squares(_ values: [Double], around mean: Double) -> Double {
    values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
}

private func studentCDF(_ t: Double, freedom: Double) -> Double {
    let scale = exp(lgamma((freedom + 1) / 2) - lgamma(freedom / 2)) / (freedom * .pi).squareRoot()
    let width = t / Double(C.integrationSteps)
    let area = (0..<C.integrationSteps).reduce(0.0) { total, step in
        let x = (Double(step) + 0.5) * width
        return total + pow(1 + x * x / freedom, -(freedom + 1) / 2)
    }
    return min(max(0.5 + scale * area * width, 0), 1)
}
