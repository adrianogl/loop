import SwiftUI

struct DSWeekBars: View {
    let bars: [DSWeekBar]
    let doneColor: Color
    var plannedColor = BrandColors.neutralBar
    var height: CGFloat = DSWeekBarsConstants.height
    var unitPlacement = DSWeekUnitPlacement.besideNumber
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = DSWeekBarsConstants

    var body: some View {
        let scale = max(bars.map { max($0.planned ?? 0, $0.done ?? 0) }.max() ?? 0, 1)
        Grid(alignment: .center, horizontalSpacing: C.spacing, verticalSpacing: C.labelSpacing) {
            GridRow {
                corner
                ForEach(bars) { bar in
                    column(bar, scale: scale)
                        .frame(minWidth: 0, maxWidth: .infinity)
                        .accessibilityElement()
                        .accessibilityLabel(bar.accessibility)
                }
            }
            GridRow {
                corner
                ForEach(bars) { bar in
                    cell(Text(bar.letter).font(.footnote.weight(bar.isToday ? .bold : .regular)))
                        .foregroundStyle(bar.isToday ? BrandColors.text : BrandColors.dim)
                }
            }
            .accessibilityHidden(true)
            GridRow {
                rowStart(isStrength: false, unit: C.kilometerUnit)
                ForEach(bars) { bar in
                    let value = bar.shown > 0 ? TodayText.decimal(bar.shown, fractionDigits: 0) : nil
                    cell(number(value, unit: C.kilometerUnit, isDone: bar.done != nil, isToday: bar.isToday))
                }
            }
            .accessibilityHidden(true)
            if bars.contains(where: { $0.strength != nil }) {
                GridRow {
                    rowStart(isStrength: true, unit: C.minuteUnit)
                    ForEach(bars) { bar in strengthCell(bar) }
                }
                .accessibilityHidden(true)
            }
        }
        .dynamicTypeSize(...C.largestType)
    }

    private var showsUnitBesideNumber: Bool { unitPlacement == .besideNumber && typeSize <= C.largestTypeWithUnits }

    private var corner: some View {
        Color.clear.frame(width: 0, height: 0)
    }

    private func rowStart(isStrength: Bool, unit: String) -> some View {
        HStack(spacing: C.markSpacing) {
            WorkoutKindMark(isStrength: isStrength)
                .frame(width: WorkoutCalendarConstants.strengthMarkSize.width)
            if !showsUnitBesideNumber {
                Text(unit).font(.caption2).foregroundStyle(BrandColors.dim)
            }
        }
        .fixedSize()
        .gridColumnAlignment(.leading)
    }

    @ViewBuilder
    private func strengthCell(_ bar: DSWeekBar) -> some View {
        if let strength = bar.strength, strength.minutes == nil {
            WorkoutKindMark(isStrength: true, isPlanned: !strength.isDone).frame(minWidth: 0, maxWidth: .infinity)
        } else {
            cell(number(bar.strength?.minutes.map(String.init), unit: C.minuteUnit, isDone: bar.strength?.isDone == true, isToday: bar.isToday))
        }
    }

    private func cell(_ content: some View) -> some View {
        content
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(DSStatConstants.minimumScale)
            .frame(minWidth: 0, maxWidth: .infinity)
    }

    @ViewBuilder
    private func number(_ value: String?, unit: String, isDone: Bool, isToday: Bool) -> some View {
        if let value {
            let number = Text(value)
                .font(.footnote.weight(isToday ? .bold : isDone ? .semibold : .regular))
                .foregroundStyle(isToday || isDone ? BrandColors.text : BrandColors.dim)
            if showsUnitBesideNumber {
                Text("\(number)\(Text(C.unitSpace + unit).font(.caption2).foregroundStyle(BrandColors.dim))")
            } else {
                number
            }
        } else {
            Text(C.empty).font(.footnote).foregroundStyle(BrandColors.dim).opacity(C.emptyOpacity)
        }
    }

    private func column(_ bar: DSWeekBar, scale: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.radius, style: .continuous)
        return ZStack(alignment: .bottom) {
            if let planned = bar.planned, bar.done.map({ $0 < planned * C.shortShare }) ?? true {
                shape
                    .strokeBorder(
                        bar.state == .today ? BrandColors.accent : plannedColor,
                        style: StrokeStyle(lineWidth: C.lineWidth, dash: bar.state == .today ? [] : C.dash)
                    )
                    .frame(height: length(planned, scale: scale))
            }
            if let done = bar.done {
                shape.fill(doneColor).frame(height: length(done, scale: scale))
            }
            if bar.state == .off {
                Capsule().fill(BrandColors.track).frame(height: C.offHeight)
            }
        }
        .frame(height: height, alignment: .bottom)
    }

    private func length(_ kilometers: Double, scale: Double) -> CGFloat {
        max(height * kilometers / scale, C.minimumHeight)
    }
}
