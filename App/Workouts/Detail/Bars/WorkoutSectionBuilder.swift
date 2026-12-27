import FITReader
import Foundation
import WorkoutAnalysis

enum WorkoutSectionBuilder {
    private typealias C = WorkoutBarConstants

    private enum Key: Hashable {
        case warmup, cooldown, strides, series(Int)
    }

    private struct Source {
        let blocks: [WorkoutBlock]
        let kilometers: BlockKilometers
        let series: [BlockSeries]
        let noun: BlockName?
        let isHills: Bool
        let isFree: Bool
    }

    static func sections(_ blocks: [WorkoutBlock], kilometers: BlockKilometers, workoutName: String?, samples: [FITSample] = []) -> [WorkoutSection] {
        let source = Source(
            blocks: blocks, kilometers: kilometers, series: BlockSeriesBuilder.series(blocks), noun: BlockNaming.workoutNoun(blocks, workoutName: workoutName),
            isHills: TrainerHillsText.isHillRun(workoutName), isFree: blocks.allSatisfy { $0.prescribed == nil }
        )
        let keys = keys(source)
        var order: [Key] = []
        for key in keys where !order.contains(key) { order.append(key) }
        let sections = order.enumerated().map { index, key in
            section(index, key: key, positions: blocks.indices.filter { keys[$0] == key }, source: source)
        }
        return samples.isEmpty ? sections : detailed(sections, samples: samples)
    }

    private static func detailed(_ sections: [WorkoutSection], samples: [FITSample]) -> [WorkoutSection] {
        let bars = sections.flatMap(\.bars).filter { !$0.block.laps.isEmpty }.sorted { $0.id < $1.id }
        let details = Dictionary(uniqueKeysWithValues: zip(bars.map(\.id), stretchDetails(bars.map(\.block), samples: samples)))
        return sections.map { section in
            var section = section
            for index in section.bars.indices { section.bars[index].detail = details[section.bars[index].id] ?? nil }
            return section
        }
    }

    static func groups(_ sections: [WorkoutSection]) -> [WorkoutBarGroup] {
        let owner = Dictionary(uniqueKeysWithValues: sections.flatMap { section in section.positions.map { ($0, section.id) } })
        let bars = Dictionary(grouping: sections.flatMap(\.bars)) { $0.id / C.barsPerBlock }
        var runs: [(section: Int, positions: [Int])] = []
        for position in owner.keys.sorted() {
            guard let section = owner[position] else { continue }
            if runs.last?.section == section {
                runs[runs.count - 1].positions.append(position)
            } else {
                runs.append((section, [position]))
            }
        }
        let alternates = runs.count > Set(runs.map(\.section)).count
        let mains = Set(sections.filter { isMain($0.kind) }.map(\.id))
        var result: [(ids: Set<Int>, positions: [Int])] = []
        for run in runs {
            if alternates, mains.contains(run.section), let last = result.last, last.ids.isSubset(of: mains) {
                result[result.count - 1].ids.insert(run.section)
                result[result.count - 1].positions += run.positions
            } else {
                result.append(([run.section], run.positions))
            }
        }
        return result.enumerated().compactMap { index, group in
            let shown = group.positions.flatMap { bars[$0] ?? [] }.filter { !$0.isMissing }
            guard shown.contains(where: { !$0.isPause }) else { return nil }
            let own = sections.filter { group.ids.contains($0.id) }
            let averages = own.count == 1 && group.positions == own[0].positions ? own[0].averages : averages(shown.filter { !$0.isPause }.map(\.block))
            return WorkoutBarGroup(id: index, title: title(own), bars: shown, averages: averages)
        }
    }

    private static func title(_ own: [WorkoutSection]) -> String {
        guard own.count > 1 else { return own.first?.chartTitle ?? "" }
        let count = own.reduce(0) { $0 + $1.efforts.count }
        let isRepeat = own.allSatisfy { $0.efforts.allSatisfy { $0.block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix) } }
        return "\(count) " + (isRepeat ? BlockNamingConstants.repeatPlural : BlockNamingConstants.blockPlural)
    }

    private static func isMain(_ kind: WorkoutSectionKind) -> Bool {
        kind == .repeats || kind == .single || kind == .continuous
    }

    private static func keys(_ source: Source) -> [Key] {
        var keys: [Key?] = source.blocks.indices.map { position in
            let block = source.blocks[position]
            if block.strides { return .strides }
            switch block.kind {
            case .warmup: return .warmup
            case .cooldown: return .cooldown
            case .active: return source.series.firstIndex { $0.positions.contains(position) }.map(Key.series)
            case .recovery: return nil
            }
        }
        for position in keys.indices where keys[position] == nil && position > 0 { keys[position] = keys[position - 1] }
        for position in keys.indices.reversed() where keys[position] == nil && position + 1 < keys.count { keys[position] = keys[position + 1] }
        return keys.map { $0 ?? .warmup }
    }

    private static func section(_ id: Int, key: Key, positions: [Int], source: Source) -> WorkoutSection {
        let actives = positions.filter { source.blocks[$0].kind != .recovery }
        let kind = kind(key, actives: actives, source: source)
        let bars = positions.flatMap { position in self.bars(position, kind: kind, actives: actives, source: source) }
        let meters = actives.reduce(0) { $0 + source.blocks[$1].distance }
        let size = actives.first.flatMap { source.blocks[$0].prescribed }.flatMap { BlockNaming.durationText($0.duration) }
        let titles = titles(kind, count: actives.count, size: size, distance: meters > 0 ? TrainerText.distance(meters) : size, source: source)
        return WorkoutSection(
            id: id, kind: kind, title: titles.title, chartTitle: titles.chart, target: actives.first.flatMap { source.blocks[$0].prescribed?.target },
            positions: positions, bars: bars, averages: averages(actives.map { source.blocks[$0] })
        )
    }

    private static func averages(_ blocks: [WorkoutBlock]) -> WorkoutBarAverages {
        let done = blocks.filter { $0.status != .notExecuted && $0.seconds > 0 }
        let seconds = done.reduce(0) { $0 + $1.seconds }
        let meters = done.reduce(0) { $0 + $1.distance }
        let measured = done.filter { $0.avgHeartRate != nil }
        let measuredSeconds = measured.reduce(0) { $0 + $1.seconds }
        return WorkoutBarAverages(
            paceSeconds: seconds > 0 && meters > 0 ? seconds / (meters / WorkoutConstants.metersPerKilometer) : nil,
            heartRate: measuredSeconds > 0 ? Int((measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / measuredSeconds).rounded()) : nil
        )
    }

    private static func kind(_ key: Key, actives: [Int], source: Source) -> WorkoutSectionKind {
        switch key {
        case .warmup: return .warmup
        case .cooldown: return .cooldown
        case .strides: return .strides
        case .series:
            if source.isFree { return .free }
            if actives.count > 1 { return .repeats }
            return actives.first.map { (source.kilometers[$0] ?? []).count > 1 } == true ? .continuous : .single
        }
    }

    private static func titles(_ kind: WorkoutSectionKind, count: Int, size: String?, distance: String?, source: Source) -> (title: String, chart: String) {
        func named(_ name: String) -> String { distance.map { String(format: C.titleFormat, name, $0) } ?? name }
        switch kind {
        case .warmup: return (named(C.warmup), C.warmupShort)
        case .cooldown: return (named(C.cooldown), C.cooldownShort)
        case .free: return (named(C.run), named(C.run))
        case .strides:
            guard let size, count > 1 else { return (C.strides, C.strides) }
            if source.isHills { return (String(format: TrainerHillsText.sprintsTitleFormat, count, size), C.strides) }
            return (String(format: C.stridesFormat, String(format: C.seriesFormat, count, size)), C.strides)
        case .repeats:
            let title = size.map { String(format: C.seriesFormat, count, $0) } ?? "\(count) \(BlockNamingConstants.blockPlural)"
            return (title, title.hasSuffix(C.meterUnit) ? String(title.dropLast(C.meterUnit.count)) : title)
        case .continuous, .single:
            let title = named(source.noun.map { BlockNaming.capitalized($0.text) } ?? C.block)
            return (title, source.series.count > 1 ? distance ?? title : title)
        }
    }

    private static func bars(_ position: Int, kind: WorkoutSectionKind, actives: [Int], source: Source) -> [WorkoutBar] {
        let block = source.blocks[position]
        let base = position * C.barsPerBlock
        guard block.kind != .recovery else {
            let name = block.prescribed?.intensity == .recovery ? C.jog : C.pause
            return [WorkoutBar(id: base, name: name, shortName: name.lowercased(), isPause: true, block: block, fit: .none)]
        }
        let rows = source.kilometers[position] ?? []
        if rows.count > 1, kind != .repeats, kind != .strides, kind != .free {
            return rows.enumerated().map { index, row in
                let part = BlockNaming.kilometerLabel(rows, index: index)
                let own = String(format: C.kilometerFormat, index + 1)
                let name = kind == .continuous ? own : String(format: C.partKilometerFormat, kind == .warmup ? C.warmup : kind == .cooldown ? C.cooldown : C.block, index + 1)
                return WorkoutBar(
                    id: base + index, name: part ?? name, shortName: part == nil ? String(format: C.kilometerShortFormat, index + 1) : WorkoutFormat.blockDistance(row.distance),
                    isPause: false, block: row, fit: TargetFitBuilder.fit(row), number: kind == .continuous && part == nil ? index + 1 : nil
                )
            }
        }
        let ordinal = (actives.firstIndex(of: position) ?? 0) + 1
        let names = names(block, ordinal: ordinal, count: actives.count, kind: kind, source: source)
        return [WorkoutBar(id: base, name: names.name, shortName: names.short, isPause: false, block: block, fit: TargetFitBuilder.fit(block), kilometers: rows, number: number(block, ordinal: ordinal, kind: kind))]
    }

    private static func number(_ block: WorkoutBlock, ordinal: Int, kind: WorkoutSectionKind) -> Int? {
        switch kind {
        case .repeats: ordinal
        case .free: block.distance < WorkoutConstants.metersPerKilometer * C.fullKilometerShare ? nil : ordinal
        case .warmup, .cooldown, .strides, .continuous, .single: nil
        }
    }

    private static func names(_ block: WorkoutBlock, ordinal: Int, count: Int, kind: WorkoutSectionKind, source: Source) -> (name: String, short: String) {
        let short = String(format: C.ordinalFormat, ordinal)
        switch kind {
        case .warmup: return (C.warmup, short)
        case .cooldown: return (C.cooldown, short)
        case .free:
            guard block.distance < WorkoutConstants.metersPerKilometer * C.fullKilometerShare else {
                return (String(format: C.kilometerFormat, ordinal), String(format: C.kilometerShortFormat, ordinal))
            }
            return (BlockNaming.lastPart(block.distance), WorkoutFormat.blockDistance(block.distance))
        case .strides: return (String(format: C.strideFormat, ordinal), short)
        case .repeats:
            let isRepeat = block.label.hasPrefix(WorkoutDetailConstants.repeatLabelPrefix)
            let size = block.prescribed.flatMap { BlockNaming.durationText($0.duration) }
            guard source.series.count > 1, let size else { return (String(format: isRepeat ? C.repeatFormat : C.blockFormat, ordinal), short) }
            return (String(format: isRepeat ? C.repeatSizedFormat : C.blockSizedFormat, ordinal, size), short)
        case .continuous, .single: return (source.noun.map { BlockNaming.capitalized($0.text) } ?? C.block, short)
        }
    }
}
