import Metrics

public func readinessStage(
    today: ReadinessInput?, yesterday: ReadinessInput?, fromYesterday: Bool, missingNight: Bool, hour: Int
) -> (stage: ReadinessStage, pending: [ReadinessComponent]) {
    typealias C = InsightsConstants
    if missingNight { return (.missingNight, []) }
    if fromYesterday { return (.waiting, C.nightComponents) }
    guard let today, readiness(today) != nil else { return (.unavailable, []) }
    let present = readinessComponents(today)
    let usual = yesterday.map(readinessComponents) ?? [:]
    let pending = C.nightComponents.filter { usual[$0] != nil && present[$0] == nil }
    guard !pending.isEmpty, hour < C.missingNightHour else { return (.final, []) }
    return (.preview, pending)
}
