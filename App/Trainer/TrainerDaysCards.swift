import Insights
import SwiftUI
import LoopCore

struct TrainerDaysCards: View {
    @Binding var preference: TrainerDayPreference
    @Binding var structure: [Int: TrainerDayKind]
    @Binding var strength: [TrainerStrengthSession]
    @Binding var longerEasyRuns: Bool
    let suggested: [Int: TrainerDayKind]
    let meters: [Int: Double]
    let peakMeters: Double
    let warnings: [TrainerDayWarning]
    let showsStrength: Bool
    var volumeRows: [TrainerVolumeRangeRow] = []
    var suggestedRuns: Int?

    private var weekdays: [Int] { WeekStart.current.isoWeekdays }

    private typealias T = TrainerDaysText
    private typealias C = TrainerDaysConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(T.changeHint).font(.subheadline).foregroundStyle(BrandColors.dim)
            week
            DSLaneGroup {
                DSStepperLane(
                    title: T.runsTitle, detail: T.runsDetail(runs: preference.runs, optional: preference.optional), value: "\(preference.runs)",
                    canDecrement: preference.runs > TrainerDaysPlanner.runsRange(preference).lowerBound,
                    canIncrement: preference.runs < TrainerDaysPlanner.runsRange(preference).upperBound,
                    onDecrement: { preference = TrainerDaysPlanner.settingRuns(preference, runs: preference.runs - 1) },
                    onIncrement: { preference = TrainerDaysPlanner.settingRuns(preference, runs: preference.runs + 1) }
                )
                DSLaneToggle(title: T.optionalLane, isOn: $preference.optional)
                DSLaneToggle(title: T.longerRunsLane, detail: T.longerRunsDetail, isOn: $longerEasyRuns)
                offLane
                longLane
                rulesLane
            }
            ForEach(warnings.filter(\.isSoft), id: \.self) { warning in
                Text(warning.text).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Text(T.summary(
                peakMeters: peakMeters, meters: meters.values.reduce(0, +), quality: TrainerEngine.qualityPerWeek(structure),
                alternates: TrainerEngine.alternatesQuality(structure)
            ))
            .font(.caption).foregroundStyle(BrandColors.dim)
            if !volumeRows.isEmpty {
                TrainerVolumeRangeView(
                    rows: volumeRows, current: preference.runs, peakMeters: peakMeters, suggestedRuns: suggestedRuns
                ) { runs in preference = TrainerDaysPlanner.settingRuns(preference, runs: runs) }
            }
        }
    }

    private var week: some View {
        ViewThatFits(in: .horizontal) {
            grid.frame(minWidth: C.gridMinimumWidth)
            rows
        }
    }

    private var warnedDays: Set<Int> { TrainerDaysPlanner.warnedDays(warnings) }

    private var grid: some View {
        VStack(spacing: C.cellSpacing) {
            gridRow("") { weekday in
                Text(TrainerText.weekdayName(weekday - 1)).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .accessibilityHidden(true)
            gridRow(T.runRow) { dayMenu($0) }
            if showsStrength { gridRow(T.strengthRow) { strengthMenu($0) } }
        }
    }

    private func gridRow(_ title: String, @ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        HStack(spacing: C.cellSpacing) {
            Text(title).font(.subheadline).foregroundStyle(BrandColors.dim).frame(width: C.labelColumn, alignment: .leading)
            ForEach(weekdays, id: \.self) { cell($0).frame(maxWidth: .infinity) }
        }
    }

    private var rows: some View {
        VStack(spacing: C.cellSpacing) {
            ForEach(weekdays, id: \.self) { weekday in
                HStack(spacing: C.cellSpacing) {
                    Text(TrainerText.weekdayName(weekday - 1))
                        .font(.subheadline).foregroundStyle(BrandColors.dim)
                        .frame(minWidth: C.dayColumn, alignment: .leading)
                        .accessibilityHidden(true)
                    dayMenu(weekday)
                    if showsStrength { strengthMenu(weekday) }
                }
            }
        }
    }

    private func dayMenu(_ weekday: Int) -> some View {
        let kind = structure[weekday] ?? .off
        let warned = warnedDays.contains(weekday)
        let isQuality = kind == .threshold || kind == .vo2max
        return Menu {
            ForEach(TrainerConstants.editableKinds, id: \.self) { option in
                Button(TrainerText.kindName(option)) { structure[weekday] = option }
            }
        } label: {
            cell(
                (warned ? T.warnedMark : "") + T.kind(kind), isEmpty: kind == .off,
                color: warned ? BrandColors.attentionText : (kind == .off ? BrandColors.dim : (isQuality ? BrandColors.accent : BrandColors.text))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TrainerText.weekdayName(weekday - 1) + ", " + TrainerText.kindName(kind))
    }

    private func cell(_ title: String, isEmpty: Bool, color: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous)
        return Text(title)
            .font(.subheadline.weight(isEmpty ? .regular : .semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(C.cellScale)
            .padding(.horizontal, DSSpacing.s1)
            .frame(maxWidth: .infinity, minHeight: C.cellHeight)
            .background(isEmpty ? Color.clear : BrandColors.card, in: shape)
            .overlay(shape.strokeBorder(BrandColors.line, lineWidth: 1))
            .contentShape(shape)
    }

    private var offLane: some View {
        Menu {
            ForEach(weekdays, id: \.self) { weekday in
                Toggle(TrainerText.weekdayName(weekday - 1), isOn: Binding(
                    get: { preference.offDays.contains(weekday) },
                    set: { _ in preference = TrainerDaysPlanner.togglingOff(preference, weekday: weekday) }
                ))
                .disabled(weekday == preference.longDay)
            }
        } label: {
            DSLane(title: T.offLane, value: T.dayList(preference.offDays.sorted(), weekdays: weekdays), style: .text, showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    private var longLane: some View {
        Menu {
            ForEach(weekdays, id: \.self) { weekday in
                Button(TrainerText.weekdayName(weekday - 1)) { preference = TrainerDaysPlanner.choosingLong(preference, weekday: weekday) }
            }
        } label: {
            DSLane(title: T.longTitle, value: TrainerText.weekdayName(preference.longDay - 1), style: .text, showsChevron: true)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var rulesLane: some View {
        let hard = warnings.filter { !$0.isSoft }
        if hard.isEmpty && structure == suggested {
            DSLane(title: T.fits(peakMeters: peakMeters, runs: TrainerEngine.runCount(structure)), detail: T.allRulesDetail) {
                Text(DSLaneConstants.checkMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent)
            }
        } else {
            ForEach(hard, id: \.self) { warning in
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(T.warnedMark + warning.text)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.attentionText)
                        .fixedSize(horizontal: false, vertical: true)
                    if let fix = warning.fix {
                        Button { apply(fix) } label: {
                            Text(T.fix(fix)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                                .frame(minHeight: C.cellHeight, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, DSLaneConstants.verticalPadding)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
            if structure != suggested {
                Button { structure = suggested } label: { DSLaneLink(title: T.backToSuggestion) }
                    .buttonStyle(.cardLink)
            }
        }
    }

    private func apply(_ fix: TrainerVolumeFix) {
        switch fix {
        case .fixedRun:
            let fixed = TrainerEngine.fixingOptional(structure)
            preference.optional = false
            structure = fixed
        case .longerEasyRuns: longerEasyRuns = true
        }
    }

    private func strengthMenu(_ weekday: Int) -> some View {
        let current = strength.first { $0.weekday == weekday }
        let title = current.map { T.group($0.group) }
        return Menu {
            Button(TrainerText.strengthNone) { setStrength(nil, on: weekday) }
            ForEach(TrainerConstants.strengthGroups, id: \.self) { group in
                Button(T.group(group)) { setStrength(group, on: weekday) }
            }
        } label: {
            cell(title ?? T.addStrength, isEmpty: current == nil, color: current == nil ? BrandColors.dim : BrandColors.text)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TrainerText.weekdayName(weekday - 1) + ", " + T.strengthRow + ", " + (title ?? TrainerText.strengthNone))
    }

    private func setStrength(_ group: TrainerStrengthGroup?, on weekday: Int) {
        strength.removeAll { $0.weekday == weekday }
        guard let group else { return }
        strength.append(TrainerStrengthSession(
            weekday: weekday, group: group, legLoad: StrengthSessions.legLoad(group: group, intensity: .moderate), name: TrainerText.groupName(group)
        ))
    }
}
