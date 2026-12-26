import FITReader
import Foundation
import WorkoutAnalysis

enum SummaryTopicBuilder {
    private typealias C = SummaryTopicConstants

    static func list(_ input: SummaryTopicInput) -> SummaryTopicList {
        let mains = input.sections.filter { [.repeats, .continuous, .single].contains($0.kind) }
        let judged = mains.filter { isPace($0) }
        let session = judged.flatMap { explained(topics($0), section: $0, entries: input.summary.entries) }
        let judgedPositions = Set(judged.flatMap(\.positions))
        let isContinuous = mains.count == 1 && mains[0].kind != .repeats
        let distance = distanceTopic(input)
        let entries = input.summary.entries.filter { !judgedPositions.isSuperset(of: $0.positions) || !covered($0, by: session) }
        let regular = entries.filter { $0.kind.map(C.contextKinds.contains) != true }.map(topic)
        let context = entries.filter { $0.kind.map(C.contextKinds.contains) == true }.map(topic)

        var primary = (isContinuous ? [distance].compactMap { $0 } : []) + session + input.aboveExpected.compactMap(signal)
            + regular.filter { $0.mark != .attention } + regular.filter { $0.mark == .attention }
        if !primary.contains(where: { $0.mark == .attention }), let loss = scoreLoss(input.summary) { primary.append(loss) }
        let spare = extras(input, distance: isContinuous ? nil : distance)
        let missing = max(0, C.minimumTopics - primary.count)
        primary.append(contentsOf: spare.prefix(missing))

        let chosen = chosen(primary)
        return SummaryTopicList(
            topics: ordered(chosen.map { primary[$0] }),
            more: primary.indices.filter { !chosen.contains($0) }.map { primary[$0] } + context
        )
    }

    private static func chosen(_ topics: [SummaryTopic]) -> [Int] {
        let attention = topics.indices.filter { topics[$0].mark == .attention }.prefix(C.maximumAttention)
        let others = topics.indices.filter { topics[$0].mark != .attention }
        let kept = others.prefix(C.maximumTopics - attention.count)
        let rest = topics.indices.filter { topics[$0].mark == .attention }.dropFirst(C.maximumAttention).prefix(C.maximumTopics - attention.count - kept.count)
        return (Array(attention) + Array(kept) + Array(rest)).sorted()
    }

    private static func ordered(_ topics: [SummaryTopic]) -> [SummaryTopic] {
        topics.filter { $0.mark != .attention } + topics.filter { $0.mark == .attention }
    }

    private static func isPace(_ section: WorkoutSection) -> Bool {
        if case .speed? = section.target { return true }
        return false
    }

    private static func covered(_ entry: AnalysisEntry, by session: [SummaryTopic]) -> Bool {
        switch entry.kind {
        case .blockInTarget, .blockOffTarget: true
        case .paceFade: session.contains { $0.title == C.fadeTitle }
        case .steadyPace: session.contains { $0.title == C.steadyTitle }
        default: false
        }
    }

    private static func explained(_ topics: [SummaryTopic], section: WorkoutSection, entries: [AnalysisEntry]) -> [SummaryTopic] {
        let off = entries.first { $0.kind == .blockOffTarget && !$0.positions.isEmpty && Set(section.positions).isSuperset(of: $0.positions) }
        guard let why = off?.why, let index = topics.firstIndex(where: { $0.mark == .attention }) else { return topics }
        var topics = topics
        topics[index] = SummaryTopic(mark: .attention, title: topics[index].title, detail: [topics[index].detail, why].joined(separator: " "))
        return topics
    }

    private static func topics(_ section: WorkoutSection) -> [SummaryTopic] {
        let done = section.efforts.filter { !$0.isMissing }
        guard !done.isEmpty, let average = section.averages.paceSeconds.map(WorkoutFormat.clock) else { return [] }
        switch section.kind {
        case .repeats: return repeats(section, done: done, average: average)
        case .continuous: return continuous(done, average: average)
        default: return [single(section, average: average)]
        }
    }

    private static func single(_ section: WorkoutSection, average: String) -> SummaryTopic {
        guard let bar = section.efforts.first, bar.fit != .onTarget, let target = WorkoutBarText.target(bar) else {
            return SummaryTopic(mark: .good, title: String(format: C.onTargetFormat, section.title), detail: String(format: C.averageFormat, average))
        }
        return SummaryTopic(mark: .attention, title: String(format: C.offTargetFormat, section.title), detail: "\(average)/km, \(target).")
    }

    private static func repeats(_ section: WorkoutSection, done: [WorkoutBar], average: String) -> [SummaryTopic] {
        let off = done.filter { $0.fit != .onTarget }
        guard off.isEmpty else {
            let title = off.count == done.count
                ? String(format: C.offTargetFormat, section.title)
                : String(format: C.partialFormat, done.count - off.count, section.title)
            let detail = [deviation(off.filter { $0.fit == .below }, isSlower: true), deviation(off.filter { $0.fit == .above }, isSlower: false)]
                .compactMap { $0 }.joined(separator: " ")
            return [SummaryTopic(mark: .attention, title: title, detail: detail)] + [finish(done)].compactMap { $0 }
        }
        let detail = done.count <= C.listedPaces
            ? String(format: C.pacesFormat, BlockNaming.list(done.map(WorkoutBarText.value)))
            : String(format: C.averageFormat, average) + slowest(done, average: section.averages.paceSeconds)
        let isComplete = done.count == section.efforts.count
        let title = isComplete ? String(format: C.onTargetFormat, section.title) : String(format: C.partialFormat, done.count, section.title)
        return [SummaryTopic(mark: isComplete ? .good : .attention, title: title, detail: detail)] + [finish(done)].compactMap { $0 }
    }

    private static func slowest(_ bars: [WorkoutBar], average: Double?) -> String {
        guard let average, let bar = bars.max(by: { pace($0) < pace($1) }), pace(bar) - Int(average.rounded()) >= C.slowestMinimumGap else { return "" }
        return String(format: C.slowestFormat, bar.shortName, WorkoutBarText.value(bar))
    }

    private static func finish(_ bars: [WorkoutBar]) -> SummaryTopic? {
        guard bars.count >= C.finishMinimumRepeats else { return nil }
        let last = Array(bars.suffix(C.finishRepeats))
        let before = bars.dropLast(C.finishRepeats)
        guard !last.contains(where: { $0.fit == .below }), mean(Array(before)) - mean(last) >= C.finishMinimumGain else { return nil }
        return SummaryTopic(mark: .standout, title: C.finishTitle, detail: String(format: C.finishFormat, BlockNaming.list(last.map(WorkoutBarText.value))))
    }

    private static func deviation(_ bars: [WorkoutBar], isSlower: Bool) -> String? {
        guard let excess = bars.map({ abs(TargetFitBuilder.excess($0.block)) }).max() else { return nil }
        let isRepeat = bars.allSatisfy { $0.block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix) }
        let subject = bars.count > BlockNamingConstants.maxListedOrdinals
            ? String(format: isRepeat ? C.countSubjectFormat : C.countBlockSubjectFormat, bars.count)
            : BlockNaming.capitalized(BlockNaming.list(bars.map { "\(WorkoutFeedbackConstants.articleMasculine) \($0.shortName)" }))
        let format = bars.count == 1 ? (isSlower ? C.slowerFormat : C.fasterFormat) : (isSlower ? C.slowerManyFormat : C.fasterManyFormat)
        return String(format: format, subject, excess)
    }

    private static func continuous(_ bars: [WorkoutBar], average: String) -> [SummaryTopic] {
        let off = bars.filter { $0.fit == .above || $0.fit == .below }
        guard !off.isEmpty else { return [SummaryTopic(mark: .good, title: C.steadyTitle, detail: String(format: C.steadyFormat, average))] }
        var topics: [SummaryTopic] = []
        var explained: Set<Int> = []
        if let first = bars.first, first.fit == .above {
            explained.insert(first.id)
            topics.append(SummaryTopic(
                mark: .attention, title: C.fastStartTitle, detail: String(format: C.fastStartFormat, WorkoutBarText.value(first), abs(TargetFitBuilder.excess(first.block)))
            ))
        }
        let trailing = Array(bars.reversed().prefix { $0.fit == .below }.reversed())
        if trailing.count >= C.fadeMinimumKilometers, trailing.count < bars.count {
            explained.formUnion(trailing.map(\.id))
            let seconds = trailing.reduce(0) { $0 + $1.block.seconds }
            let kilometers = trailing.reduce(0) { $0 + $1.block.distance } / WorkoutConstants.metersPerKilometer
            topics.append(SummaryTopic(
                mark: .attention, title: C.fadeTitle,
                detail: String(
                    format: C.fadeFormat, bars.count - trailing.count + 1, bars.count, WorkoutFormat.clock(seconds / kilometers),
                    trailing.map { TargetFitBuilder.excess($0.block) }.max() ?? 0
                )
            ))
        }
        let other = off.filter { !explained.contains($0.id) }
        guard !other.isEmpty else { return topics }
        let mostly = other.count * WorkoutFeedbackConstants.mostlyGoodRatio <= bars.count
        let detail = [
            String(format: C.mostlyFormat, average), deviation(other.filter { $0.fit == .below }, isSlower: true), deviation(other.filter { $0.fit == .above }, isSlower: false),
        ].compactMap { $0 }.joined(separator: " ")
        return [SummaryTopic(mark: mostly ? .good : .attention, title: String(format: C.mostlyTitleFormat, bars.count - off.count, bars.count), detail: detail)] + topics
    }

    private static func distanceTopic(_ input: SummaryTopicInput) -> SummaryTopic? {
        guard let done = input.doneMeters, let planned = input.plannedMeters, planned > 0,
              (done / C.distanceStep).rounded() >= (planned / C.distanceStep).rounded() else { return nil }
        let text = TrainerText.distance(done)
        let detail = input.temperature.flatMap { $0 >= WorkoutFeedbackConstants.hotTemperature ? String(format: C.distanceHeatFormat, text, Int($0.rounded())) : nil }
        return SummaryTopic(mark: .good, title: C.distanceTitle, detail: detail ?? String(format: C.distanceFormat, text))
    }

    private static func signal(_ signal: AboveExpectedSignal) -> SummaryTopic? {
        guard let title = C.signalTitles[signal.kind], let format = C.signalFormats[signal.kind] else { return nil }
        let previous = signal.compared == 1 ? C.signalPreviousOne : String(format: C.signalPreviousFormat, signal.compared)
        return SummaryTopic(mark: .standout, title: title, detail: String(format: format, Int(signal.today), Int(signal.before), previous))
    }

    private static func topic(_ entry: AnalysisEntry) -> SummaryTopic {
        let mark: SummaryTopicMark = switch entry.tag {
        case .fix: .attention
        case .good: .standout
        case .expected: .good
        }
        if entry.kind == .hardOnLowReadiness, let evidence = entry.evidence {
            return SummaryTopic(mark: mark, title: String(format: C.readinessFormat, evidence), detail: entry.why ?? "")
        }
        let why = mark == .attention || entry.evidence == nil ? entry.why : nil
        return SummaryTopic(mark: mark, title: entry.title, detail: [entry.evidence.map { SummaryHeaderText.sentence(BlockNaming.capitalized($0)) }, why].compactMap { $0 }.joined(separator: " "))
    }

    private static func scoreLoss(_ summary: WorkoutAnalysisSummary) -> SummaryTopic? {
        guard let headline = summary.headline,
              WorkoutFeedbackConstants.headlineLosses.values.contains(headline) || WorkoutFeedbackConstants.headlineRaceLosses.values.contains(headline) else { return nil }
        return SummaryTopic(mark: .attention, title: headline, detail: summary.sentences.first ?? "")
    }

    private static func extras(_ input: SummaryTopicInput, distance: SummaryTopic?) -> [SummaryTopic] {
        let warmup = input.sections.first { $0.kind == .warmup && !$0.efforts.isEmpty && $0.efforts.allSatisfy { $0.fit == .onTarget } }.flatMap { section in
            section.averages.paceSeconds.map { SummaryTopic(mark: .good, title: C.warmupTitle, detail: String(format: C.averageFormat, WorkoutFormat.clock($0))) }
        }
        let strides = input.sections.first { $0.kind == .strides && !$0.efforts.contains(where: \.isMissing) }.flatMap { section in
            section.averages.paceSeconds.map {
                SummaryTopic(mark: .good, title: C.stridesTitle, detail: String(format: C.stridesFormat, String(section.title.drop { !$0.isNumber }), WorkoutFormat.clock($0)))
            }
        }
        let averagePace = input.averagePace.map { pace in
            SummaryTopic(
                mark: .good, title: String(format: C.paceTitleFormat, WorkoutFormat.clock(pace)),
                detail: input.doneMeters.map { String(format: C.paceFormat, TrainerText.distance($0)) } ?? ""
            )
        }
        let heartRate = input.averageHeartRate.map { SummaryTopic(mark: .good, title: String(format: C.heartRateTitleFormat, $0), detail: C.heartRateText) }
        let fastest = input.sections.first { [.free, .continuous].contains($0.kind) && !isPace($0) && $0.efforts.count > 1 }?.efforts.min { pace($0) < pace($1) }.map {
            SummaryTopic(mark: .good, title: String(format: C.fastestTitleFormat, $0.name), detail: String(format: C.pacesFormat, WorkoutBarText.value($0)))
        }
        return [distance, warmup, strides, averagePace, heartRate, fastest].compactMap { $0 }
    }

    private static func pace(_ bar: WorkoutBar) -> Int {
        bar.block.avgSpeed.flatMap { $0 > 0 ? FeedbackSession.displayedPace($0) : nil } ?? 0
    }

    private static func mean(_ bars: [WorkoutBar]) -> Double {
        bars.isEmpty ? 0 : Double(bars.reduce(0) { $0 + pace($1) }) / Double(bars.count)
    }
}
