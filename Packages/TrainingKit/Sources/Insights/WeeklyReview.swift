import Foundation
import TrainingCore

public enum WeeklyReview {
    private typealias C = WeeklyReviewConstants

    public static func sections(_ input: WeeklyReviewInput) -> [WeeklyReviewSection] {
        let changesTitle = input.next.index.map { index in
            input.next.total.map { String(format: C.changesTitleTotalFormat, index, $0) } ?? String(format: C.changesTitleFormat, index)
        } ?? C.changesTitle
        return [
            (C.wellTitle, well(input)),
            (C.shortTitle, short(input)),
            (C.recoveryTitle, recovery(input.recovery)),
            (changesTitle, changes(input)),
        ].compactMap { title, sentences in
            sentences.isEmpty ? nil : WeeklyReviewSection(title: title, text: sentences.joined(separator: " "))
        }
    }

    static func well(_ input: WeeklyReviewInput) -> [String] {
        var result: [String] = []
        if let planned = input.plannedKm, planned > 0 {
            if input.doneKm >= dueKm(input) * C.completeShare {
                let format = input.doneKm >= planned ? C.completeVolumeFormat : C.nearVolumeFormat
                var sentence = String(format: format, km(input.doneKm), km(planned))
                if let plannedRuns = input.plannedRuns, plannedRuns > 0, input.runs >= plannedRuns {
                    sentence += input.runs == 1 ? C.allRunsSingular : String(format: C.allRunsFormat, input.runs)
                } else {
                    sentence += C.loadEnd
                }
                result.append(sentence)
            }
        } else if input.runs > 0 {
            result.append(String(format: input.runs == 1 ? C.noPlanVolumeSingularFormat : C.noPlanVolumeFormat, km(input.doneKm), input.runs))
        }
        let quality = input.days.filter { $0.kind == .quality && $0.status == .done && $0.plannedKm != nil && !$0.offTarget }
        if !quality.isEmpty {
            let names = list(quality.map(label))
            result.append(capitalized(String(format: quality.count == 1 ? C.qualitySingularFormat : C.qualityPluralFormat, names)))
        }
        if let long = input.days.first(where: { $0.kind == .long && $0.status == .done }), let planned = long.plannedKm {
            result.append(String(format: C.longDoneFormat, km(planned)))
        }
        if let best = input.days.filter({ $0.score != nil }).max(by: { ($0.score ?? 0) < ($1.score ?? 0) }), let score = best.score {
            result.append(capitalized(String(format: C.bestFormat, label(best), score)))
        }
        if let strength = input.strength, strength.planned > 0, strength.done >= strength.planned {
            result.append(strength.planned == 1 ? C.strengthCompleteSingular : String(format: C.strengthCompleteFormat, strength.done, strength.planned))
        }
        return result
    }

    static func short(_ input: WeeklyReviewInput) -> [String] {
        var result: [String] = []
        if input.runs == 0 { result.append(C.noRuns) }
        let missed = input.days.filter { $0.status == .missed }
        if !missed.isEmpty {
            result.append(String(format: missed.count == 1 ? C.missedSingularFormat : C.missedPluralFormat, list(missed.map(label))))
        }
        for day in input.days where day.status == .partial {
            guard let done = day.doneKm else { continue }
            if day.kind == .long {
                result.append(String(format: C.longStoppedFormat, km(done)))
            } else if let planned = day.plannedKm {
                result.append(capitalized(String(format: C.partialFormat, label(day), km(done), km(planned))))
            }
        }
        let hot = input.days.filter { ($0.status == .partial || $0.kind == .long) && ($0.heat?.seconds ?? 0) >= RunWeatherConstants.minimumHeatSeconds }
        if let day = hot.max(by: { ($0.heat?.seconds ?? 0) < ($1.heat?.seconds ?? 0) }), let heat = day.heat {
            result.append(String(format: C.heatFormat, day.weekday, conditions(heat), heat.seconds))
        }
        let due = dueKm(input)
        if due > 0, input.doneKm < due * C.completeShare, missed.isEmpty {
            result.append(String(format: C.volumeShortFormat, km(due - input.doneKm)))
        }
        if let strength = input.strength, strength.planned > strength.done {
            let missing = strength.planned - strength.done
            if strength.planned == 1 {
                result.append(C.strengthMissingOnly)
            } else if missing == 1 {
                result.append(String(format: C.strengthMissingSingularFormat, strength.planned))
            } else {
                result.append(String(format: C.strengthMissingFormat, missing, strength.planned))
            }
        }
        return result
    }

    static func recovery(_ recovery: WeeklyReviewRecovery) -> [String] {
        var parts: [String] = []
        if let readiness = average(recovery.readiness.map(Double.init)) {
            parts.append(String(format: C.readinessFormat, Int(readiness.rounded())))
        }
        if let hrv = average(recovery.hrv), let range = recovery.hrvRange {
            parts.append(hrv < range.lowerBound ? C.hrvBelow : hrv > range.upperBound ? C.hrvAbove : C.hrvInside)
        }
        if let sleep = average(recovery.sleepSeconds.filter { $0 > 0 }.map(Double.init)) {
            let minutes = Int((sleep / 60).rounded())
            parts.append(String(format: C.sleepFormat, minutes / 60, minutes % 60))
        }
        var result: [String] = []
        if !parts.isEmpty { result.append(capitalized(list(parts)) + C.loadEnd) }
        var load: String?
        if let current = recovery.load, let previous = recovery.previousLoad, previous > 0 {
            let change = (current - previous) / previous
            let percent = Int((abs(change) * 100).rounded())
            load = abs(change) < C.stableLoadShare ? C.loadStable : String(format: change > 0 ? C.loadUpFormat : C.loadDownFormat, percent)
        }
        if let ratio = recovery.acuteChronic {
            let limit = ratio > TrainerEngineConstants.signalLoadRatio
                ? String(format: C.loadAboveLimitFormat, decimal(ratio, digits: 2))
                : C.loadWithinLimit
            result.append(load.map { $0 + limit } ?? C.loadOnly + limit.dropFirst())
        } else if let load {
            result.append(load + C.loadEnd)
        }
        return result
    }

    static func changes(_ input: WeeklyReviewInput) -> [String] {
        var result: [String] = []
        if let reason = input.next.reason?.trimmingCharacters(in: .whitespacesAndNewlines), !reason.isEmpty {
            result.append(reason)
        }
        if let next = input.next.plannedKm, next > 0 {
            if let closed = input.plannedKm, closed > 0 {
                let format = abs(next - closed) < C.stableVolumeKm ? C.volumeSameFormat : next > closed ? C.volumeUpFormat : C.volumeDownFormat
                result.append(String(format: format, km(next)))
            }
        }
        if let after = input.next.longAfter {
            if let before = input.next.longBefore {
                if before != after { result.append(String(format: C.longChangeFormat, before, after)) }
            } else {
                result.append(String(format: C.longNewFormat, after))
            }
        }
        return result
    }

    static func dueKm(_ input: WeeklyReviewInput) -> Double {
        let upcoming = input.days.filter { $0.status == .upcoming }.reduce(0) { $0 + ($1.plannedKm ?? 0) }
        return max((input.plannedKm ?? 0) - upcoming, 0)
    }

    static func label(_ day: WeeklyReviewDay) -> String {
        String(format: C.ofWeekdayFormat, day.noun ?? C.genericNoun, day.weekday)
    }

    static func list(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.first ?? "" }
        return items.dropLast().joined(separator: C.listJoin) + C.andJoin + last
    }

    static func conditions(_ heat: WeeklyReviewHeat) -> String {
        guard let dewPoint = heat.dewPoint else { return String(format: C.temperatureFormat, Int(heat.temperature.rounded())) }
        return String(format: C.dewPointFormat, Int(heat.temperature.rounded()), Int(dewPoint.rounded()))
    }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    public static func km(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return decimal(rounded, digits: 1)
    }

    static func decimal(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",")
    }
}
