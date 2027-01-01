import FITReader
import Foundation
import Narrative
import WorkoutAnalysis

enum WorkoutFeedback {
    private typealias C = WorkoutFeedbackConstants

    private struct Group {
        let kind: FindingKind
        let group: FindingGroup
        let status: BlockStatus?
        var findings: [Finding]

        var positions: [Int] { findings.compactMap(\.blockOrdinal) }
    }

    private struct Draft {
        let kind: FindingKind
        let tag: AnalysisTag
        let title: String
        let evidence: String?
        var why: String?
        let positions: [Int]
    }

    static func summary(
        assessment: WorkoutAssessment, blocks: [WorkoutBlock], workoutName: String? = nil, context: WorkoutFeedbackContext = WorkoutFeedbackContext()
    ) -> WorkoutAnalysisSummary {
        let session = FeedbackSession.make(assessment: assessment, blocks: blocks, workoutName: workoutName, context: context)
        let groups = grouped(session.findings, blocks: blocks)
        let tip = WorkoutFeedbackNext.tip(session, firstFix: groups.first { tag($0) == .fix }?.findings.first)
        let planned = WorkoutFeedbackNext.planned(session)
        var drafts = (groups.map { draft($0, session: session) } + seriesDrafts(session))
            .enumerated()
            .sorted { (rank($0.element, session: session), $0.offset) < (rank($1.element, session: session), $1.offset) }
            .map(\.element)
        if planned != nil, let tip, let index = drafts.firstIndex(where: { $0.tag == .fix }), C.tipKinds.contains(drafts[index].kind) {
            drafts[index].why = [drafts[index].why, tip].compactMap { $0 }.joined(separator: " ")
        }
        return WorkoutAnalysisSummary(
            headline: WorkoutFeedbackHeadline.text(session),
            sentences: WorkoutFeedbackParagraph.sentences(session),
            next: planned ?? tip.map { AnalysisNext(title: WorkoutDetailConstants.nextTag, text: $0) },
            entries: drafts.enumerated().map { index, draft in
                AnalysisEntry(id: index, tag: draft.tag, title: draft.title, evidence: draft.evidence, why: draft.why, kind: draft.kind, positions: draft.positions)
            }
        )
    }

    static func agree(_ forms: (String, String, String, String), _ name: BlockName?) -> String {
        switch (name?.feminine ?? false, name?.plural ?? false) {
        case (false, false): forms.0
        case (false, true): forms.1
        case (true, false): forms.2
        case (true, true): forms.3
        }
    }

    private static func grouped(_ findings: [Finding], blocks: [WorkoutBlock]) -> [Group] {
        var groups: [Group] = []
        for finding in findings {
            let bySeries = finding.kind == .blockOffTarget || finding.kind == .stepIncomplete
            let status = bySeries ? finding.blockOrdinal.flatMap { blocks.indices.contains($0) ? blocks[$0].status : nil } : nil
            let index = groups.firstIndex { group in
                guard group.kind == finding.kind, group.status == status, let position = finding.blockOrdinal, let first = group.positions.first else { return false }
                return !bySeries || isSameSeries(blocks[first], blocks[position])
            }
            if let index {
                groups[index].findings.append(finding)
            } else {
                groups.append(Group(kind: finding.kind, group: finding.group, status: status, findings: [finding]))
            }
        }
        return groups.sorted { priority($0.kind) < priority($1.kind) }
    }

    private static func isSameSeries(_ first: WorkoutBlock, _ second: WorkoutBlock) -> Bool {
        first.kind == second.kind && first.strides == second.strides
            && first.prescribed?.target == second.prescribed?.target && first.prescribed?.duration == second.prescribed?.duration
    }

    private static func priority(_ kind: FindingKind) -> Int {
        C.priority.firstIndex(of: kind) ?? C.priority.count
    }

    private static func rank(_ draft: Draft, session: FeedbackSession) -> Int {
        let order = session.isFulfilled ? C.fulfilledOrder : C.offTargetOrder
        let section: AnalysisSection = switch draft.tag {
        case .fix: .fix
        case .good: .good
        case .expected: draft.kind == .blockInTarget ? .series : .context
        }
        return (order.firstIndex(of: section) ?? order.count) * C.priority.count + priority(draft.kind)
    }

    private static func tag(_ group: Group) -> AnalysisTag {
        guard group.group == .positive else { return .fix }
        return WorkoutDetailConstants.expectedKinds.contains(group.kind) ? .expected : .good
    }

    private static func draft(_ group: Group, session: FeedbackSession) -> Draft {
        Draft(
            kind: group.kind, tag: tag(group), title: title(group, session: session), evidence: evidence(group, session: session), why: why(group, session: session),
            positions: group.positions
        )
    }

    private static func seriesDrafts(_ session: FeedbackSession) -> [Draft] {
        var explained = false
        return session.series.compactMap { series in
            let good = series.positions.filter { session.verdicts[$0]?.isGood == true }
            guard !good.isEmpty else { return nil }
            let note = passedNote(good, series: series, session: session, explains: !explained)
            explained = explained || note != nil
            return Draft(
                kind: .blockInTarget, tag: .expected, title: seriesTitle(series, good: good, session: session), evidence: seriesEvidence(good, session: session), why: note, positions: good
            )
        }
    }

    private static func seriesTitle(_ series: BlockSeries, good: [Int], session: FeedbackSession) -> String {
        let place = isHeartRate(series.target) ? C.onTarget : series.target == .open ? C.completed : C.onPace
        let total = series.positions.count
        if total == 1 {
            let name = BlockNaming.single(good[0], blocks: session.blocks, noun: session.noun)
            let size = name == session.noun ? series.size.map { " \(BlockNamingConstants.of) \($0)" } ?? "" : ""
            return BlockNaming.capitalized(name.text + size) + " " + place
        }
        guard good.count == total else {
            return String(format: BlockNamingConstants.countFormat, good.count, total, BlockNaming.sizedNoun(series.positions, blocks: session.blocks, plural: true)) + " " + place
        }
        let size = series.size.map { String(format: C.seriesTitleFormat, total, $0) }
            ?? "\(total) \(BlockNaming.countedNoun(series.positions, blocks: session.blocks, plural: true))"
        return size + " " + place
    }

    private static func seriesEvidence(_ positions: [Int], session: FeedbackSession) -> String? {
        let target = session.blocks[positions[0]].prescribed?.target
        if isHeartRate(target) {
            let values = positions.compactMap { session.blocks[$0].avgHeartRate.map(String.init) }
            let text = positions.count > BlockNamingConstants.maxListedOrdinals
                ? session.averageHeartRate(positions).map { "\(C.average) \($0)" } : values.isEmpty ? nil : values.joined(separator: C.separator)
            return join([text.map { $0 + C.bpmUnit }, rangeText(target)])
        }
        let values = positions.compactMap { WorkoutListModel.paceClock(metersPerSecond: session.blocks[$0].avgSpeed) }
        let text = positions.count > BlockNamingConstants.maxListedOrdinals
            ? session.averagePace(positions).map { "\(C.average) \(WorkoutFormat.clock($0))" } : values.isEmpty ? nil : values.joined(separator: C.separator)
        return join([text.map { $0 + WorkoutConstants.paceUnit }, rangeText(target)])
    }

    private static func passedNote(_ good: [Int], series: BlockSeries, session: FeedbackSession, explains: Bool) -> String? {
        let passed = good.filter { session.verdicts[$0] == .passed }
        guard let excess = passed.compactMap(session.excess).max() else { return nil }
        let ordinals = passed.compactMap { position in series.positions.firstIndex(of: position).map { BlockNaming.ordinal($0 + 1) } }
        let text: String
        if series.positions.count == 1 {
            text = String(format: C.passedSingleFormat, excess)
        } else if passed.count > BlockNamingConstants.maxListedOrdinals {
            let noun = BlockNaming.countedNoun(series.positions, blocks: session.blocks, plural: true)
            let subject = passed.count == series.positions.count
                ? String(format: BlockNamingConstants.allFormat, passed.count, noun)
                : String(format: BlockNamingConstants.countFormat, passed.count, series.positions.count, noun)
            text = String(format: C.passedFormat, BlockNaming.capitalized(subject), excess)
        } else if passed.count == 1 {
            text = String(format: C.passedOneFormat, ordinals[0], excess)
        } else {
            let subject = BlockNaming.list(ordinals.map { "\(C.articleMasculine) \($0)" })
            text = String(format: C.passedFormat, BlockNaming.capitalized(subject), excess)
        }
        return explains ? text + " " + C.passedNote : text
    }

    private static func title(_ group: Group, session: FeedbackSession) -> String {
        guard let first = group.findings.first else { return "" }
        let blocks = session.blocks
        if let run = session.run, group.kind == .stepIncomplete, group.positions == [run.position] {
            return BlockNaming.capitalized("\(run.noun.text) \(agree(C.incomplete, run.noun))")
        }
        let name = BlockNaming.name(group.positions, blocks: blocks, noun: session.noun)
        let subject = name?.text ?? ""
        let text: String
        switch group.kind {
        case .blockOffTarget:
            switch group.status {
            case .faster: text = "\(subject) \(agree(C.faster, name))"
            case .aboveTarget: text = "\(subject) \(C.heartRateAbove)"
            case .belowTarget: text = "\(subject) \(C.heartRateBelow)"
            default: text = "\(subject) \(agree(C.slower, name))"
            }
        case .stepIncomplete:
            text = "\(subject) \(agree(group.status == .notExecuted ? C.notExecuted : C.incomplete, name))"
        case .zoneAboveTarget:
            let zone = group.findings.compactMap { $0.facts[FindingFact.zone] }.max() ?? 0
            text = "\(subject) \(String(format: C.inZoneTitleFormat, Int(zone)))"
        case .cardiacDrift: text = session.drift == nil ? "\(subject) \(C.drift)" : C.driftTitle
        case .paceFade: text = "\(subject) \(C.fade)"
        case .goodRecovery: text = "\(subject) \(C.recovered)"
        case .lowerHeartRateThanBefore:
            guard let lower = session.lowerHeartRate, !lower.isBroad else { return C.lowerHeartRateTitle }
            text = String(format: C.lowerHeartRatePartFormat, lower.blocks, lower.total, lower.noun)
        case .steadyPace: text = "\(subject) \(first.facts[FindingFact.flatAdjusted] == 1 ? C.steadyLevel : C.steady)"
        case .climbSlower: text = C.climbTitle
        case .descentFaster: text = C.descentTitle
        case .courseDescentFaster: text = C.courseDescentTitle
        case .windAgainst:
            let from = Int((first.facts[FindingFact.fromKilometer] ?? 0).rounded())
            let to = Int((first.facts[FindingFact.toKilometer] ?? 0).rounded())
            text = to > from ? String(format: C.windRangeFormat, from, to) : String(format: C.windSingleFormat, from)
        case .runFormFade: text = C.formTitle
        case .hardOnLowReadiness: text = C.lowReadinessTitle
        case .highAcuteChronic: text = C.highLoadTitle
        case .blockInTarget: text = ""
        }
        return BlockNaming.capitalized(text.trimmingCharacters(in: .whitespaces))
    }

    private static func evidence(_ group: Group, session: FeedbackSession) -> String? {
        guard let first = group.findings.first else { return nil }
        switch group.kind {
        case .hardOnLowReadiness: return String(format: C.lowReadinessFormat, Int((first.facts[FindingFact.readiness] ?? 0).rounded()))
        case .highAcuteChronic:
            let ratio = ((first.facts[FindingFact.ratio] ?? 0) * 10).rounded() / 10
            return String(format: C.highLoadFormat, TodayText.decimal(ratio, fractionDigits: 1), ratio >= C.timesManyFrom ? C.timesMany : C.timesOne)
        case .lowerHeartRateThanBefore:
            return session.lowerHeartRate.map { String(format: C.lowerHeartRateFormat, $0.bpm, WorkoutFeedbackParagraph.versusText(session)) }
        default: break
        }
        guard group.findings.count > 1 else { return FindingDetail.evidence(first, blocks: session.blocks) }
        switch group.kind {
        case .blockOffTarget:
            return seriesEvidence(group.positions, session: session)
        case .zoneAboveTarget:
            let rates = group.findings.compactMap { $0.facts[FindingFact.heartRate].map { String(Int($0.rounded())) } }
            let paces = group.findings.compactMap { WorkoutListModel.paceClock(metersPerSecond: $0.facts[FindingFact.speed]) }
            return join([rates.isEmpty ? nil : BlockNaming.list(rates) + C.bpmUnit, paces.isEmpty ? nil : "\(C.jogAt) \(BlockNaming.list(paces))\(WorkoutConstants.paceUnit)"])
        case .cardiacDrift:
            let parts = group.findings.compactMap { finding -> String? in
                guard let from = finding.facts[FindingFact.fromHR], let to = finding.facts[FindingFact.toHR], let rise = finding.facts[FindingFact.rise] else { return nil }
                return String(format: C.driftFormat, Int(from.rounded()), Int(to.rounded()), Int((rise * 100).rounded()))
            }
            return parts.isEmpty ? nil : BlockNaming.list(parts)
        case .goodRecovery:
            let drops = group.findings.compactMap { $0.facts[FindingFact.drop] }.map { Int($0.rounded()) }
            guard let low = drops.min(), let high = drops.max() else { return nil }
            return String(format: C.fromPeakFormat, low, high)
        default:
            return join(group.findings.map { FindingDetail.evidence($0, blocks: session.blocks) })
        }
    }

    private static func why(_ group: Group, session: FeedbackSession) -> String? {
        guard let first = group.findings.first else { return nil }
        let blocks = session.blocks
        switch group.kind {
        case .hardOnLowReadiness: return session.isFulfilled ? C.whyLowReadinessFulfilled : C.whyLowReadinessOff
        case .highAcuteChronic: return C.whyHighLoad
        case .lowerHeartRateThanBefore: return C.whyLowerHeartRate
        case .stepIncomplete where session.run != nil:
            guard let target = first.facts[FindingFact.targetDistance], let done = first.facts[FindingFact.distance], target > done else { return nil }
            return String(format: C.whyRemainingFormat, WorkoutFormat.blockDistance(target - done))
        case .blockOffTarget where group.status == .slower && group.findings.count > 1:
            if let highest = group.findings.first(where: { $0.facts[FindingFact.recoveryHighest] == 1 }),
               let position = highest.blockOrdinal, let bpm = highest.facts[FindingFact.recoveryHeartRate] {
                return String(format: C.whyHighestRecoveryFormat, BlockNaming.single(position, blocks: blocks, noun: session.noun).text, Int(bpm.rounded()))
            }
            return C.whySlowerGroup
        case .climbSlower where group.findings.count > 1, .descentFaster where group.findings.count > 1:
            let paces = group.findings.compactMap { $0.facts[FindingFact.flatPace] }
            guard let low = paces.min(), let high = paces.max() else { return FindingDetail.why(first, blocks: blocks) }
            let format = group.kind == .climbSlower ? C.whyClimbGroupFormat : C.whyDescentGroupFormat
            return String(format: format, WorkoutFormat.clock(low), WorkoutFormat.clock(high))
        case .zoneAboveTarget:
            let base = FindingDetail.why(first, blocks: blocks)
            let slowedNext = group.positions.compactMap { position in
                blocks.indices.dropFirst(position + 1).first { blocks[$0].kind == .active }
            }.first { blocks[$0].status == .slower }
            guard let slowedNext else { return base }
            return base + String(format: C.whyNextBlockFormat, BlockNaming.single(slowedNext, blocks: blocks, noun: session.noun).text)
        default:
            return FindingDetail.why(first, blocks: blocks)
        }
    }

    private static func isHeartRate(_ target: StepTarget?) -> Bool {
        switch target {
        case .heartRateBpm, .heartRatePercentMax, .heartRateZone: true
        case .speed, .open, nil: false
        }
    }

    private static func rangeText(_ target: StepTarget?) -> String? {
        switch target {
        case let .speed(low, high)?:
            let clocks = [high, low].compactMap { WorkoutListModel.paceClock(metersPerSecond: $0) }
            return clocks.count == 2 ? "\(C.target) \(clocks[0])–\(clocks[1])" : nil
        case let .heartRateBpm(low, high)? where low > 0 && high > 0:
            return "\(C.target) \(low)–\(high)\(C.bpmUnit)"
        default:
            return nil
        }
    }

    private static func join(_ parts: [String?]) -> String? {
        let text = parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: C.separator)
        return text.isEmpty ? nil : text
    }
}
