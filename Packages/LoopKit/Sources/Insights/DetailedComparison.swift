import Foundation
import Metrics
import WorkoutAnalysis

private typealias C = DetailedComparisonConstants
private typealias T = DetailedComparisonText

func paceOutliers(_ paces: [Double?]) -> [Bool] {
    let known = paces.compactMap { $0 }
    guard known.count >= C.outlierMinimumRuns, let reference = median(known), reference > 0 else { return paces.map { _ in false } }
    return paces.map { pace in pace.map { abs($0 - reference) / reference >= C.outlierShare } ?? false }
}

extension DetailedMetricKind {
    public func direction(_ difference: Double) -> DetailedDirection {
        let step = switch self {
        case .pace: C.paceStep
        case .heartRate: C.heartRateStep
        case .distance: C.distanceStep
        }
        return difference >= step ? .higher : difference <= -step ? .lower : .same
    }
}

func detailedComparison(kind: RunKind, current: DetailedRunPoint, similar: [DetailedRunPoint], plannedMeters: Double?, usesBlocks: Bool, windowDays: Int, hasSameKind: Bool = false) -> DetailedComparison? {
    let regular = similar.filter { !$0.isOutlier }
    var metrics: [DetailedMetric] = []
    if let pace = current.pace?.rounded() {
        let mean = average(regular.compactMap(\.pace))?.rounded()
        let tone: DetailedMetricTone = mean.map { pace < $0 ? .better : pace > $0 && kind != .easy ? .worse : .neutral } ?? .neutral
        metrics.append(DetailedMetric(kind: .pace, value: pace, average: mean, planned: nil, tone: tone, isRecord: isLowest(pace, similar.compactMap(\.pace))))
    }
    if let heartRate = current.heartRate?.rounded() {
        let mean = average(regular.compactMap(\.heartRate))?.rounded()
        let tone: DetailedMetricTone = mean.map { heartRate < $0 ? .better : heartRate > $0 ? .worse : .neutral } ?? .neutral
        metrics.append(DetailedMetric(kind: .heartRate, value: heartRate, average: mean, planned: nil, tone: tone, isRecord: isLowest(heartRate, similar.compactMap(\.heartRate))))
    }
    if current.kilometers > 0 {
        let distance = tenth(current.kilometers)
        let mean = average(regular.map(\.kilometers).filter { $0 > 0 }).map(tenth)
        let done = tenth(current.totalKilometers ?? current.kilometers)
        let planned = plannedMeters.map { tenth($0 / DetailedAnalysisConstants.metersPerKilometer) }
        let tone: DetailedMetricTone = if let planned {
            done >= tenth(planned * DetailedAnalysisConstants.completeRatio / 100) ? .better : .worse
        } else {
            mean.map { distance >= $0 ? .better : .neutral } ?? .neutral
        }
        metrics.append(DetailedMetric(kind: .distance, value: distance, average: mean, planned: planned, tone: tone, isRecord: false, done: done))
    }
    guard !metrics.isEmpty else { return nil }
    let headline = headline(kind: kind, metrics: metrics, hasSimilar: !regular.isEmpty, usesBlocks: usesBlocks, windowDays: windowDays, hasSameKind: hasSameKind)
    return DetailedComparison(metrics: metrics.filter { $0.kind == headline.lead } + metrics.filter { $0.kind != headline.lead }, headline: headline, usesBlocks: usesBlocks)
}

private func headline(kind: RunKind, metrics: [DetailedMetric], hasSimilar: Bool, usesBlocks: Bool, windowDays: Int, hasSameKind: Bool) -> DetailedHeadline {
    let noun = DetailedKindNoun.of(kind)
    let pace = metrics.first { $0.kind == .pace }
    let heartRate = metrics.first { $0.kind == .heartRate }
    let distance = metrics.first { $0.kind == .distance }
    if let distance, let planned = distance.planned, let done = distance.done, done < planned * DetailedAnalysisConstants.acceptableRatio / 100 {
        let detail = String(format: T.shortPlanDetail, DetailedFormat.kilometers(done), DetailedFormat.kilometers(planned))
        return DetailedHeadline(primary: T.shortPlan, secondary: detail, lead: .distance)
    }
    guard hasSimilar, let paceGap = pace?.difference ?? (heartRate?.difference == nil ? nil : 0) else {
        return DetailedHeadline(
            primary: hasSameKind
                ? String(format: noun.form(T.otherFormat, T.otherFormatFeminine), noun.singular, windowDays)
                : String(format: T.first, noun.form("Primeiro", "Primeira"), noun.singular, windowDays),
            secondary: pace.map { alone($0, distance: distance, usesBlocks: usesBlocks) } ?? "", lead: pace == nil ? metrics[0].kind : .pace
        )
    }
    let heartRateGap = heartRate?.difference ?? 0
    let owned = noun.form("seus", "suas")
    func answer(_ primary: String, _ metric: DetailedMetric?) -> DetailedHeadline {
        DetailedHeadline(primary: primary, secondary: metric.map { versus($0, usesBlocks: usesBlocks) } ?? "", lead: metric?.kind ?? .pace)
    }
    let paceLeads = abs(paceGap) / C.paceStep >= abs(heartRateGap) / C.heartRateStep
    if paceLeads, paceGap <= -C.paceStep {
        return answer(
            pace?.isRecord == true
                ? String(format: T.fastest, noun.form("Seu", "Sua"), noun.singular, noun.form("rápido", "rápida"))
                : String(format: T.faster, noun.form("rápido", "rápida"), owned, noun.plural),
            pace
        )
    }
    if paceLeads, paceGap >= C.paceStep {
        return answer(String(format: T.faster, noun.form("lento", "lenta"), owned, noun.plural), pace)
    }
    if heartRateGap <= -C.heartRateStep {
        return answer(
            heartRate?.isRecord == true
                ? String(format: T.lowestHeartRate, noun.form("um", "uma"), noun.singular)
                : String(format: T.lowerHeartRate, noun.form("os", "as"), owned, noun.plural),
            heartRate
        )
    }
    if heartRateGap >= C.heartRateStep {
        return answer(String(format: T.higherHeartRate, noun.form("os", "as"), owned, noun.plural), heartRate)
    }
    return answer(String(format: T.pattern, noun.singular), pace ?? heartRate)
}

private func versus(_ metric: DetailedMetric, usesBlocks: Bool) -> String {
    guard let average = metric.average else { return "" }
    if metric.kind == .heartRate {
        return String(format: usesBlocks ? T.blockHeartRateDetail : T.heartRateDetail, Int(metric.value), Int(average))
    }
    return String(format: usesBlocks ? T.blockPaceDetail : T.paceDetail, DetailedFormat.pace(metric.value), DetailedFormat.pace(average))
}

private func alone(_ pace: DetailedMetric, distance: DetailedMetric?, usesBlocks: Bool) -> String {
    guard !usesBlocks, let distance else { return String(format: T.blockPaceAlone, DetailedFormat.pace(pace.value)) }
    return String(format: T.paceAlone, DetailedFormat.pace(pace.value), DetailedFormat.kilometers(distance.value))
}

private func isLowest(_ value: Double, _ others: [Double]) -> Bool {
    others.count >= C.recordMinimumRuns && others.allSatisfy { value < $0.rounded() }
}

private func tenth(_ value: Double) -> Double {
    (value * 10).rounded() / 10
}
