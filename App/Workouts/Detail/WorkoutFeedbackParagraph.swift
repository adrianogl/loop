import FITReader
import Foundation
import WorkoutAnalysis

enum WorkoutFeedbackParagraph {
    private typealias C = WorkoutFeedbackConstants

    static func sentences(_ session: FeedbackSession) -> [String] {
        let sentences: [String]
        if let run = session.run {
            sentences = incomplete(run, session: session)
        } else if !session.off.isEmpty {
            sentences = offTarget(session)
        } else {
            let result = session.main.isEmpty ? nil : fulfilled(session)
            sentences = [result].compactMap { $0 } + (session.drift.map { drift($0, session: session) } ?? [lowerHeartRate(session)].compactMap { $0 })
        }
        return Array(sentences.prefix(C.maximumSentences))
    }

    static func versusText(_ session: FeedbackSession) -> String {
        session.context.previousDay.map { String(format: C.versusDayFormat, $0.dayMonth) } ?? C.versusLastTime
    }

    private static func incomplete(_ run: FeedbackIncompleteRun, session: FeedbackSession) -> [String] {
        let facts = run.finding.facts
        let rise = facts[FindingFact.heartRateRise].map { Int($0.rounded()) }
        var sentences: [String] = []
        if let kilometer = facts[FindingFact.fadeKilometer], let slowdown = facts[FindingFact.slowdown] {
            let held = String(format: C.heldPaceFormat, Int(kilometer) - 1, Int(slowdown.rounded()))
            sentences.append(held + (rise.map { String(format: C.heldHeartRateFormat, $0) } ?? "") + ".")
        } else if let rise {
            sentences.append(String(format: C.heartRateRiseFormat, rise))
        }
        if let count = facts[FindingFact.pauseCount].map({ Int($0) }), let kilometer = facts[FindingFact.pauseKilometer] {
            let start = WorkoutFormat.kilometers(kilometer * WorkoutConstants.metersPerKilometer)
            sentences.append(count == 1 ? String(format: C.pauseOneFormat, start) : String(format: C.pauseManyFormat, count, start))
        }
        if let readiness = facts[FindingFact.readiness] {
            sentences.append(String(format: C.readinessCauseFormat, Int(readiness)))
        } else if let cause = cause(facts) {
            sentences.append(cause)
        }
        guard sentences.isEmpty, let pace = session.averagePace([run.position]) else { return sentences }
        return [String(format: C.incompleteFormat, run.percent, run.noun.feminine ? C.ofFeminine : C.ofMasculine, run.noun.text, WorkoutFormat.clock(pace))]
    }

    private static func fulfilled(_ session: FeedbackSession) -> String? {
        guard let lead = session.leadSeries, let first = lead.positions.first else { return nil }
        let mainSeries = session.series.filter { $0.positions.contains(where: session.main.contains) }
        let isMixed = mainSeries.count > 1 && mainSeries.allSatisfy { $0.positions.count == 1 }
        let positions = isMixed ? session.main : lead.positions
        guard let result = result(positions, target: isMixed ? nil : lead.target, session: session) else { return nil }
        if positions.count == 1 {
            let block = session.blocks[first]
            if session.noun != nil, let size = lead.size {
                return String(format: C.singleNounFormat, size, result, singleDetail(first, block: block, target: lead.target, session: session))
            }
            return BlockNaming.capitalized("\(C.articleMasculine) \(BlockNaming.single(first, blocks: session.blocks).text) \(C.leftOne) \(result), \(average(positions, isInside: lead.target, session: session)).")
        }
        let others = isMixed ? "" : othersClause(lead, session: session)
        let noun = BlockNaming.sizedNoun(positions, blocks: session.blocks, plural: true)
        let inside = isMixed
            ? (positions.contains { session.verdicts[$0] == .passed } ? C.nearTarget : C.insideTarget)
            : average(positions, isInside: lead.target, session: session)
        return String(format: C.seriesFormat, positions.count, noun, result, inside, others)
    }

    private static func result(_ positions: [Int], target: StepTarget?, session: FeedbackSession) -> String? {
        if case .heartRateBpm? = target { return session.averageHeartRate(positions).map { String(format: C.atHeartRateFormat, $0) } }
        return session.averagePace(positions).map { String(format: C.atPaceFormat, WorkoutFormat.clock($0)) }
    }

    private static func average(_ positions: [Int], isInside target: StepTarget?, session: FeedbackSession) -> String {
        if target == .open { return C.allCompleted }
        guard case let .speed(_, high)? = target, high > 0, let pace = session.averagePace(positions),
              Int(pace.rounded()) < FeedbackSession.displayedPace(high) else { return C.insideTarget }
        return C.nearTarget
    }

    private static func singleDetail(_ position: Int, block: WorkoutBlock, target: StepTarget?, session: FeedbackSession) -> String {
        let isSteady = session.findings.contains { $0.kind == .steadyPace && $0.blockOrdinal == position }
        let zone = session.drift == nil ? block.dominantZone.map { String(format: C.inZoneFormat, $0) } : nil
        let details = [isSteady ? C.evenPace : nil, zone].compactMap { $0 }
        return details.isEmpty ? average([position], isInside: target, session: session) : BlockNaming.list(details)
    }

    private static func othersClause(_ lead: BlockSeries, session: FeedbackSession) -> String {
        let others = session.series.filter { $0 != lead }
        guard !others.isEmpty, others.flatMap(\.positions).allSatisfy({ session.verdicts[$0]?.isGood ?? true }) else { return "" }
        guard others.count == 1, let other = others.first, let size = other.size else { return C.otherSeriesClause }
        guard other.isRepeat == lead.isRepeat else {
            let noun = BlockNaming.sizedNoun(other.positions, blocks: session.blocks, plural: other.positions.count > 1)
            return other.positions.count == 1 ? String(format: C.otherNamedOneFormat, noun) : String(format: C.otherNamedFormat, other.positions.count, noun)
        }
        return other.positions.count == 1 ? String(format: C.otherOneFormat, size) : String(format: C.otherFormat, other.positions.count, size)
    }

    private static func drift(_ finding: Finding, session: FeedbackSession) -> [String] {
        guard let from = finding.facts[FindingFact.fromHR], let to = finding.facts[FindingFact.toHR] else { return [] }
        let range = String(format: C.driftRangeFormat, Int(from.rounded()), Int(to.rounded()))
        let heat = session.context.temperature.flatMap { $0 >= C.hotTemperature ? String(format: C.heatCauseFormat, Int($0.rounded())) : nil }
        return [range, heat ?? cause(finding.facts)].compactMap { $0 }
    }

    private static func lowerHeartRate(_ session: FeedbackSession) -> String? {
        guard let lower = session.lowerHeartRate, lower.isBroad else { return nil }
        return String(format: C.lowerHeartRateSentenceFormat, lower.bpm, versusText(session))
    }

    private static func offTarget(_ session: FeedbackSession) -> [String] {
        let missed = session.main.filter { session.verdicts[$0]?.isMissed == true }
        var sentences = missed.isEmpty ? [] : [completed(session, missed: missed)].compactMap { $0 }
        let slow = session.positions(.slower)
        let fast = session.positions(.faster)
        let fadesAfterFastStart = WorkoutFeedbackHeadline.leadingCount(fast, in: session.main) != nil
            && WorkoutFeedbackHeadline.trailingCount(slow, in: session.main) != nil
        let deviations = C.deviations
            .filter { !session.positions($0).isEmpty && !($0 == .slower && fadesAfterFastStart) }
            .sorted { session.positions($0).count > session.positions($1).count }
        sentences += deviations.prefix(2).compactMap { deviation($0, fades: fadesAfterFastStart, session: session) }
        let facts = session.findings.first { finding in finding.blockOrdinal.map { slow.contains($0) || missed.contains($0) } ?? false }?.facts ?? [:]
        return sentences + [cause(facts) ?? lowerHeartRate(session)].compactMap { $0 }
    }

    private static func completed(_ session: FeedbackSession, missed: [Int]) -> String? {
        guard session.main.count > 1 else { return nil }
        let done = session.main.filter { !missed.contains($0) }
        let noun = BlockNaming.sizedNoun(session.main, blocks: session.blocks, plural: true)
        guard let pace = session.averagePace(done) else { return String(format: C.noneCompletedFormat, session.main.count, noun) }
        return String(format: C.completedFormat, done.count, session.main.count, noun, WorkoutFormat.clock(pace))
    }

    private static func deviation(_ verdict: BlockVerdict, fades: Bool, session: FeedbackSession) -> String? {
        let positions = session.positions(verdict)
        let leading = WorkoutFeedbackHeadline.leadingCount(positions, in: session.main)
        let trailing = WorkoutFeedbackHeadline.trailingCount(positions, in: session.main)
        if verdict == .slower, let trailing, let excess = session.averageExcess(positions) {
            let before = session.main.dropLast(trailing)
            if let last = before.last, before.allSatisfy({ session.verdicts[$0]?.isGood == true }) {
                return String(format: C.heldUntilFormat, BlockNaming.single(last, blocks: session.blocks).text, excess)
            }
        }
        let subject = subject(positions, leading: leading, trailing: trailing, session: session)
        switch verdict {
        case .faster, .slower:
            guard let excess = session.averageExcess(positions) else { return nil }
            let state = WorkoutFeedback.agree(verdict == .faster ? C.faster : C.slower, subject)
            let text = "\(subject.text) \(subject.plural ? C.leftMany : C.leftOne) \(excess) \(C.secondsPerKilometer) \(state)"
            return text + (verdict == .faster && fades ? C.lastFadedClause : "") + "."
        case .heartRateAbove, .heartRateBelow:
            return "\(subject.text) \(subject.plural ? C.stayedMany : C.stayedOne) \(verdict == .heartRateAbove ? C.heartRateAbove : C.heartRateBelow)."
        case .onTarget, .passed, .notExecuted, .incomplete:
            return nil
        }
    }

    private static func subject(_ positions: [Int], leading: Int?, trailing: Int?, session: FeedbackSession) -> BlockName {
        let noun = BlockNaming.countedNoun(positions, blocks: session.blocks, plural: true)
        if let leading { return BlockName(text: String(format: C.firstOnesFormat, leading, noun), feminine: false, plural: true) }
        if let trailing, trailing > 1 { return BlockName(text: String(format: C.lastOnesFormat, trailing, noun), feminine: false, plural: true) }
        guard let name = BlockNaming.name(positions, blocks: session.blocks, noun: session.noun) else { return BlockName(text: "", feminine: false, plural: true) }
        guard positions.count <= BlockNamingConstants.maxListedOrdinals else {
            return BlockName(text: BlockNaming.capitalized(name.text), feminine: name.feminine, plural: name.plural)
        }
        let article = name.feminine ? C.articleFeminine : C.articleMasculine
        let text = name.plural
            ? C.listJoiners.reduce(name.text) { $0.replacingOccurrences(of: $1, with: "\($1)\(article) ") }
            : name.text
        return BlockName(text: BlockNaming.capitalized("\(article) \(text)"), feminine: name.feminine, plural: name.plural)
    }

    private static func cause(_ facts: [String: Double]) -> String? {
        if let sleep = facts[FindingFact.sleepSeconds] {
            let minutes = Int((sleep / WorkoutDetailConstants.secondsPerMinute).rounded())
            return String(format: C.causeSleepFormat, minutes / 60, minutes % 60)
        }
        if let score = facts[FindingFact.sleepScore] { return String(format: C.causeSleepScoreFormat, Int(score)) }
        if facts[FindingFact.hrvLow] == 1 { return C.causeHrv }
        return facts[FindingFact.bodyBattery].map { String(format: C.causeBatteryFormat, Int($0)) }
    }
}
