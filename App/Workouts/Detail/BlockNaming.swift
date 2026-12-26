import FITReader
import Foundation
import WorkoutAnalysis

struct BlockName: Equatable {
    let text: String
    let feminine: Bool
    let plural: Bool
}

enum BlockNaming {
    private typealias C = BlockNamingConstants

    static func name(_ positions: [Int], blocks: [WorkoutBlock], noun: BlockName? = nil) -> BlockName? {
        let valid = positions.filter { blocks.indices.contains($0) }.sorted()
        guard let first = valid.first else { return nil }
        if let noun, valid == [first], first == singleMainPosition(blocks) { return noun }
        if valid.allSatisfy({ blocks[$0].strides }) {
            return valid.count == 1
                ? BlockName(text: blocks[first].label.lowercased(), feminine: false, plural: false)
                : BlockName(text: C.strides, feminine: false, plural: true)
        }
        let kind = blocks[first].kind
        guard valid.allSatisfy({ blocks[$0].kind == kind }) else {
            return BlockName(text: valid.map { single($0, blocks: blocks).text }.joined(separator: ", "), feminine: false, plural: true)
        }
        switch kind {
        case .warmup: return BlockName(text: C.warmup, feminine: false, plural: false)
        case .cooldown: return BlockName(text: C.cooldown, feminine: false, plural: false)
        case .recovery: return recoveries(valid, blocks: blocks)
        case .active: return actives(valid, blocks: blocks)
        }
    }

    static func single(_ position: Int, blocks: [WorkoutBlock], noun: BlockName? = nil) -> BlockName {
        name([position], blocks: blocks, noun: noun) ?? BlockName(text: blocks[position].label.lowercased(), feminine: false, plural: false)
    }

    static func workoutNoun(_ blocks: [WorkoutBlock], workoutName: String?) -> BlockName? {
        guard let workoutName, let position = singleMainPosition(blocks),
              blocks[position].label.hasPrefix(WorkoutDetailConstants.blockLabelPrefix) else { return nil }
        let text = workoutName.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        return C.workoutNouns.first { text.contains($0.keyword) }.map { BlockName(text: $0.noun, feminine: $0.feminine, plural: false) }
    }

    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    static func kilometerLabel(_ rows: [WorkoutBlock], index: Int) -> String? {
        guard index > 0, index == rows.count - 1 else { return nil }
        let covered = rows.reduce(0) { $0 + $1.distance } - Double(index) * WorkoutConstants.metersPerKilometer
        let meters = rounded(covered)
        guard meters > 0, Double(meters) < WorkoutConstants.metersPerKilometer else { return nil }
        return lastPart(covered)
    }

    static func targetLabel(_ positions: [Int], index: Int, blocks: [WorkoutBlock]) -> String? {
        let block = blocks[positions[index]]
        guard block.kind != .recovery, let target = block.prescribed?.target, let text = SessionEffortText.target(target) else { return nil }
        let previous = positions[..<index].last { blocks[$0].kind != .recovery }
        return previous.map { blocks[$0].prescribed?.target } == target ? nil : String(format: C.targetFormat, text)
    }

    static func lastPart(_ meters: Double) -> String {
        String(format: C.lastPartialFormat, rounded(meters))
    }

    private static func rounded(_ meters: Double) -> Int {
        Int((meters / C.partialRounding).rounded() * C.partialRounding)
    }

    private static func singleMainPosition(_ blocks: [WorkoutBlock]) -> Int? {
        let mains = blocks.indices.filter { blocks[$0].kind == .active && !blocks[$0].strides }
        return mains.count == 1 ? mains.first : nil
    }

    static func tableLabel(_ block: WorkoutBlock, noun: BlockName? = nil) -> (title: String, detail: String?) {
        let detail = block.prescribed.flatMap { durationText($0.duration) }
        if block.strides { return (block.label, detail) }
        switch block.kind {
        case .warmup: return (C.tableWarmup, detail)
        case .cooldown: return (C.tableCooldown, detail)
        case .recovery: return (C.tableRecovery, detail ?? WorkoutListModel.clockText(block.seconds))
        case .active:
            if let noun, block.label.hasPrefix(WorkoutDetailConstants.blockLabelPrefix) { return (capitalized(noun.text), detail) }
            guard isNumbered(block) else { return (block.label, detail) }
            let format = isRepeat(block) ? C.tableRepeatFormat : C.tableBlockFormat
            return (String(format: format, block.ordinal), detail)
        }
    }

    static func rowTitle(_ block: WorkoutBlock, noun: BlockName? = nil) -> String {
        let label = tableLabel(block, noun: noun)
        if block.kind == .recovery {
            guard case .distance? = block.prescribed?.duration, let detail = label.detail else { return label.title }
            return label.title + C.rowSeparator + detail
        }
        let title = switch block.kind {
        case .warmup where !block.strides: C.rowWarmup
        case .cooldown where !block.strides: C.rowCooldown
        case .active where !block.strides && noun == nil && isNumbered(block): String(format: C.rowOrdinalFormat, block.ordinal)
        default: label.title
        }
        return [title, label.detail].compactMap { $0 }.joined(separator: C.rowSeparator)
    }

    static func durationText(_ duration: StepDuration) -> String? {
        switch duration {
        case .distance(let meters):
            return WorkoutFormat.blockDistance(meters)
        case .time(let seconds):
            return seconds.truncatingRemainder(dividingBy: 60) == 0
                ? "\(Int(seconds / 60)) \(C.minuteUnit)"
                : seconds < 60 ? "\(Int(seconds)) \(C.secondUnit)" : WorkoutListModel.clockText(seconds)
        case .open, .repeatSteps:
            return nil
        }
    }

    static func sections(_ blocks: [WorkoutBlock], noun: BlockName? = nil) -> [(title: String, positions: [Int], stridesAtEnd: Bool)] {
        var sections: [(title: String, positions: [Int], stridesAtEnd: Bool)] = []
        let lastMain = blocks.lastIndex { $0.kind == .active && !$0.strides }
        for position in blocks.indices {
            let stridesAtEnd = blocks[position].strides && lastMain.map { position > $0 } == true
            let title = stridesAtEnd ? C.sectionStridesAtEnd
                : blocks[position].strides ? C.sectionWarmup : sectionTitle(blocks[position].kind, blocks: blocks, noun: noun)
            if let last = sections.last, last.title == title {
                sections[sections.count - 1].positions.append(position)
            } else {
                sections.append((title, [position], stridesAtEnd))
            }
        }
        return sections
    }

    private static func sectionTitle(_ kind: BlockKind, blocks: [WorkoutBlock], noun: BlockName?) -> String {
        switch kind {
        case .warmup: return C.sectionWarmup
        case .cooldown: return C.sectionCooldown
        case .active, .recovery:
            let actives = blocks.filter { $0.kind == .active && !$0.strides }
            let sizes = Set(actives.compactMap { $0.prescribed.flatMap { durationText($0.duration) } })
            guard actives.count > 1, actives.allSatisfy(isRepeat), sizes.count == 1, let size = sizes.first else {
                return noun.map { capitalized($0.text) } ?? C.sectionMain
            }
            return String(format: C.sectionSeriesFormat, actives.count, size)
        }
    }

    static func ordinal(_ value: Int) -> String {
        String(format: C.rowOrdinalFormat, value)
    }

    static func list(_ values: [String]) -> String {
        guard values.count > 1 else { return values.first ?? "" }
        return values.dropLast().joined(separator: C.rowSeparator) + " \(C.and) " + values[values.count - 1]
    }

    static func countedNoun(_ positions: [Int], blocks: [WorkoutBlock], plural: Bool) -> String {
        let chosen = positions.map { blocks[$0] }
        if chosen.allSatisfy(isRepeat) { return plural ? C.repeatPlural : C.repeatNoun }
        if chosen.allSatisfy(isNumbered) { return plural ? C.blockPlural : C.blockNoun }
        return plural ? C.stretchPlural : C.stretchNoun
    }

    static func sizedNoun(_ positions: [Int], blocks: [WorkoutBlock], plural: Bool) -> String {
        let noun = countedNoun(positions, blocks: blocks, plural: plural)
        let sizes = Set(positions.map { blocks[$0].prescribed.flatMap { durationText($0.duration) } })
        guard sizes.count == 1, let size = sizes.first ?? nil else { return noun }
        return "\(noun) \(C.of) \(size)"
    }

    private static func isRepeat(_ block: WorkoutBlock) -> Bool {
        block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix)
    }

    private static func isNumbered(_ block: WorkoutBlock) -> Bool {
        isRepeat(block) || block.label.hasPrefix(WorkoutDetailConstants.blockLabelPrefix)
    }

    private static func actives(_ positions: [Int], blocks: [WorkoutBlock]) -> BlockName {
        let chosen = positions.map { blocks[$0] }
        let plural = chosen.count > 1
        guard chosen.allSatisfy(isNumbered) else {
            return BlockName(text: chosen.map { $0.label.lowercased() }.joined(separator: C.rowSeparator), feminine: false, plural: plural)
        }
        let series = BlockSeriesBuilder.series(blocks)
        let shared = series.first { Set($0.positions).isSuperset(of: positions) }
        if positions.count > C.maxListedOrdinals {
            let pool = shared?.positions ?? series.flatMap(\.positions)
            let noun = sizedNoun(shared == nil ? pool : positions, blocks: blocks, plural: true)
            let text = positions.count == pool.count
                ? String(format: C.allFormat, pool.count, noun)
                : String(format: C.countFormat, positions.count, pool.count, noun)
            return BlockName(text: text, feminine: false, plural: true)
        }
        let ordinals = positions.compactMap { BlockSeriesBuilder.ordinal($0, series: series, blocks: blocks) }
        guard ordinals.count == positions.count, shared != nil || !plural else {
            let names = positions.map { position in
                [BlockSeriesBuilder.ordinal(position, series: series, blocks: blocks).map(ordinal), sizedNoun([position], blocks: blocks, plural: false)]
                    .compactMap { $0 }.joined(separator: " ")
            }
            return BlockName(text: list(names), feminine: false, plural: plural)
        }
        return BlockName(text: "\(list(ordinals.map(ordinal))) \(sizedNoun(positions, blocks: blocks, plural: plural))", feminine: false, plural: plural)
    }

    private static func recoveries(_ positions: [Int], blocks: [WorkoutBlock]) -> BlockName {
        let previous = positions.compactMap { position in
            blocks[..<position].lastIndex { $0.kind == .active && isNumbered($0) }
        }
        let plural = positions.count > 1
        let noun = plural ? C.recoveryPlural : C.recoverySingular
        guard previous.count == positions.count else {
            return BlockName(text: noun, feminine: true, plural: plural)
        }
        let series = BlockSeriesBuilder.series(blocks)
        let shared = series.first { Set($0.positions).isSuperset(of: previous) }
        let ordinals = previous.compactMap { BlockSeriesBuilder.ordinal($0, series: series, blocks: blocks) }
        guard positions.count <= C.maxListedOrdinals, shared != nil, ordinals.count == previous.count else {
            guard plural else {
                return BlockName(text: "\(noun) \(C.after) \(single(previous[0], blocks: blocks).text)", feminine: true, plural: false)
            }
            let total = blocks.filter { $0.kind == .recovery && !$0.strides }.count
            let format = positions.count == total ? C.allRecoveriesFormat : C.recoveryCountFormat
            let text = positions.count == total ? String(format: format, total) : String(format: format, positions.count, total)
            return BlockName(text: text, feminine: true, plural: true)
        }
        let activeNoun = series.count > 1 ? sizedNoun(previous, blocks: blocks, plural: false) : countedNoun(previous, blocks: blocks, plural: false)
        if isRun(ordinals) {
            return BlockName(text: "\(noun) \(C.from) \(ordinal(ordinals[0])) \(C.to) \(ordinal(ordinals[ordinals.count - 1])) \(activeNoun)", feminine: true, plural: true)
        }
        let places = ordinals.enumerated().map { $0.offset == 0 ? ordinal($0.element) : "\(C.from) \(ordinal($0.element))" }
        return BlockName(text: "\(noun) \(C.after) \(list(places)) \(activeNoun)", feminine: true, plural: plural)
    }

    private static func isRun(_ ordinals: [Int]) -> Bool {
        ordinals.count >= 3 && zip(ordinals, ordinals.dropFirst()).allSatisfy { $1 == $0 + 1 }
    }
}
