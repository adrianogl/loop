import LoopCore
import SwiftUI

struct WorkoutCalendarView: View {
    let month: Day
    @Binding var period: ClosedRange<Day>
    let days: [String: WorkoutCalendarDay]
    let today: Day

    @State private var width: CGFloat = 0
    @State private var anchor: Day?
    @ScaledMetric(relativeTo: .body) private var cellHeight = WorkoutCalendarConstants.cellHeight

    private typealias C = WorkoutCalendarConstants
    private typealias M = WorkoutCalendarModel

    var body: some View {
        VStack(spacing: DSSpacing.s1) {
            weekdays
            VStack(spacing: C.rowSpacing) {
                ForEach(M.weeks(month: month), id: \.first?.iso) { week in
                    HStack(spacing: 0) {
                        ForEach(week, id: \.iso) { day in
                            if M.contains(day, month: month) {
                                cell(day, in: week)
                            } else {
                                Color.clear.frame(maxWidth: .infinity).frame(height: cellHeight).accessibilityHidden(true)
                            }
                        }
                        total(week)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(WorkoutCalendarDragGesture(onBegin: begin, onMove: extend, onEnd: finish))
        }
        .sensoryFeedback(.selection, trigger: period) { _, _ in anchor != nil }
    }

    private var weekdays: some View {
        HStack(spacing: 0) {
            ForEach(WeekStart.current.ordered(TrainerConstants.weekdayShort), id: \.self) { name in
                Text(name).frame(maxWidth: .infinity)
            }
            Text(C.kilometerUnit).frame(width: C.totalWidth, alignment: .trailing)
        }
        .font(.caption)
        .foregroundStyle(BrandColors.dim)
        .lineLimit(1)
        .minimumScaleFactor(C.scale)
        .accessibilityHidden(true)
    }

    private func cell(_ day: Day, in week: [Day]) -> some View {
        let info = days[day.iso] ?? WorkoutCalendarDay()
        let trained = info.ran || info.strength
        return Button { select(day...day) } label: {
            VStack(spacing: C.dayMarkSpacing) {
                Text("\(day.day)")
                    .font(.body.weight(trained || day == today ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(day == today ? BrandColors.accent : trained ? BrandColors.text : BrandColors.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(C.scale)
                HStack(spacing: C.markSpacing) {
                    if info.ran || info.plannedRun { WorkoutKindMark(isStrength: false, isPlanned: !info.ran) }
                    if info.strength || info.plannedStrength { WorkoutKindMark(isStrength: true, isPlanned: !info.strength) }
                }
                .frame(height: C.markHeight)
            }
            .frame(maxWidth: .infinity)
            .frame(height: cellHeight)
            .background { if period.contains(day) { selection(day, in: week) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WorkoutCalendarText.accessibility(day, info: info))
        .accessibilityAddTraits(period.contains(day) ? .isSelected : [])
        .accessibilityAction(named: C.extendAction) { select(M.period(from: period.lowerBound, to: day)) }
    }

    private func selection(_ day: Day, in week: [Day]) -> some View {
        let visible = M.period(week: week, month: month)
        let leading = day == period.lowerBound || day == visible?.lowerBound ? DSRadius.medium : 0
        let trailing = day == period.upperBound || day == visible?.upperBound ? DSRadius.medium : 0
        return UnevenRoundedRectangle(
            topLeadingRadius: leading, bottomLeadingRadius: leading, bottomTrailingRadius: trailing, topTrailingRadius: trailing, style: .continuous
        )
        .fill(BrandColors.text.opacity(C.selectionOpacity))
    }

    @ViewBuilder
    private func total(_ week: [Day]) -> some View {
        if let text = WorkoutCalendarText.total(M.kilometers(week, month: month, info: days)), let range = M.period(week: week, month: month) {
            Button { select(range) } label: {
                Text(text)
                    .font(BrandFonts.number(C.totalSize))
                    .foregroundStyle(period == range ? BrandColors.text : BrandColors.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(C.scale)
                    .padding(.top, C.totalTopPadding)
                    .frame(width: C.totalWidth, height: cellHeight, alignment: .topTrailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(format: C.weekTotalFormat, WorkoutCalendarText.title(range), text))
            .accessibilityHint(C.selectWeekHint)
        } else {
            Color.clear.frame(width: C.totalWidth, height: cellHeight).accessibilityHidden(true)
        }
    }

    private func select(_ range: ClosedRange<Day>) {
        guard anchor == nil else { return }
        period = range
    }

    private func begin(_ point: CGPoint) {
        guard point.x < width - C.totalWidth, let day = M.day(at: point, width: width, cellHeight: cellHeight, month: month) else { return }
        anchor = day
        period = day...day
    }

    private func finish() {
        Task { anchor = nil }
    }

    private func extend(_ point: CGPoint) {
        guard let anchor, let day = M.day(at: point, width: width, cellHeight: cellHeight, month: month) else { return }
        let range = M.period(from: anchor, to: day)
        if range != period { period = range }
    }
}

struct WorkoutKindMark: View {
    let isStrength: Bool
    var isPlanned = false

    private typealias C = WorkoutCalendarConstants

    var body: some View {
        mark.opacity(isPlanned ? C.plannedMarkOpacity : 1)
    }

    @ViewBuilder
    private var mark: some View {
        if isStrength {
            StrengthMarkShape()
                .fill(BrandColors.strength)
                .frame(width: C.strengthMarkSize.width, height: C.strengthMarkSize.height)
                .accessibilityElement()
                .accessibilityLabel(isPlanned ? C.plannedStrengthLabel : C.strengthLabel)
        } else {
            Image(systemName: C.runSymbol)
                .font(.system(size: C.markSize, weight: .semibold))
                .foregroundStyle(BrandColors.fitness)
                .accessibilityLabel(isPlanned ? C.plannedRunLabel : C.runLabel)
        }
    }
}
