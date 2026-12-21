import Insights
import SwiftUI
import LoopCore

struct TrainerDaysCards: View {
    @Binding var preference: TrainerDayPreference
    @Binding var structure: [Int: TrainerDayKind]
    @Binding var strength: [TrainerStrengthSession]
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
            ruler
            Text(T.legend).font(.caption).foregroundStyle(BrandColors.dim)
            DSLaneGroup {
                DSStepperLane(
                    title: T.runsTitle, detail: T.runsDetail(runs: preference.runs, optional: preference.optional), value: "\(preference.runs)",
                    canDecrement: preference.runs > TrainerDaysPlanner.runsRange(preference).lowerBound,
                    canIncrement: preference.runs < TrainerDaysPlanner.runsRange(preference).upperBound,
                    onDecrement: { preference = TrainerDaysPlanner.settingRuns(preference, runs: preference.runs - 1) },
                    onIncrement: { preference = TrainerDaysPlanner.settingRuns(preference, runs: preference.runs + 1) }
                )
                DSLane(title: T.optionalLane) {
                    Toggle(T.optionalTitle, isOn: $preference.optional).labelsHidden().tint(BrandColors.text).fixedSize()
                }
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

    private var ruler: some View {
        let warned = TrainerDaysPlanner.warnedDays(warnings)
        return VStack(spacing: DSSpacing.s1) {
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { weekday in
                    dayMenu(weekday, warned: warned.contains(weekday)).frame(maxWidth: .infinity)
                }
            }
            if showsStrength {
                HStack(spacing: C.chipSpacing) {
                    ForEach(weekdays, id: \.self) { strengthMenu($0) }
                }
            }
        }
    }

    private func dayMenu(_ weekday: Int, warned: Bool) -> some View {
        let kind = structure[weekday] ?? .off
        return Menu {
            ForEach(TrainerConstants.editableKinds, id: \.self) { option in
                Button(TrainerText.kindName(option)) { structure[weekday] = option }
            }
        } label: {
            VStack(spacing: DSSpacing.s1) {
                Text(TrainerText.weekdayName(weekday - 1)).font(.caption2).foregroundStyle(BrandColors.dim)
                Text((warned ? T.warnedMark : "") + T.letter(kind))
                    .font(.subheadline.weight(kind == .off ? .regular : .bold))
                    .foregroundStyle(warned ? BrandColors.attentionText : (kind == .off ? BrandColors.dim : BrandColors.text))
            }
            .frame(maxWidth: .infinity, minHeight: C.rulerHeight)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(TrainerText.weekdayName(weekday - 1) + ", " + TrainerText.kindName(kind))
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
            DSLane(title: T.allRulesLane) {
                Text(T.checkMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
            }
        } else {
            ForEach(hard, id: \.self) { warning in
                Text(T.warnedMark + warning.text)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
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

    private func strengthMenu(_ weekday: Int) -> some View {
        let current = strength.first { $0.weekday == weekday }
        return Menu {
            Button(TrainerText.strengthNone) { setStrength(nil, on: weekday) }
            ForEach(TrainerConstants.strengthGroups, id: \.self) { group in
                Button(TrainerText.groupName(group)) { setStrength(group, on: weekday) }
            }
        } label: {
            Text(current.map { TrainerText.groupShort($0.group) } ?? "+")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(current == nil ? BrandColors.dim : BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: C.strengthHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: C.cellCorner, style: .continuous)
                        .strokeBorder(current == nil ? BrandColors.line : BrandColors.text, lineWidth: 1)
                )
        }
    }

    private func setStrength(_ group: TrainerStrengthGroup?, on weekday: Int) {
        strength.removeAll { $0.weekday == weekday }
        guard let group else { return }
        strength.append(TrainerStrengthSession(
            weekday: weekday, group: group, legLoad: TrainerConstants.defaultLoad(for: group), name: TrainerText.groupName(group)
        ))
    }
}
