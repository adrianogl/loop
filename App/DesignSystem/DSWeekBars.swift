import SwiftUI

struct DSWeekBars: View {
    let bars: [DSWeekBar]
    let doneColor: Color
    var height: CGFloat = DSWeekBarsConstants.height
    var showsKilometers = true

    private typealias C = DSWeekBarsConstants

    var body: some View {
        let scale = max(bars.map { max($0.planned ?? 0, $0.done ?? 0) }.max() ?? 0, 1)
        HStack(alignment: .top, spacing: C.spacing) {
            ForEach(bars) { bar in
                VStack(spacing: C.labelSpacing) {
                    column(bar, scale: scale)
                    Text(bar.letter).font(.footnote.weight(bar.isToday ? .bold : .regular))
                    if showsKilometers {
                        Text(bar.shown > 0 ? TodayText.decimal(bar.shown, fractionDigits: 0) : C.empty)
                            .font(.footnote.weight(bar.isToday ? .bold : .regular))
                            .monospacedDigit()
                    }
                    if bars.contains(where: \.hasStrength) {
                        Image(systemName: C.strengthSymbol)
                            .font(.caption2)
                            .foregroundStyle(BrandColors.strength)
                            .opacity(bar.hasStrength ? 1 : 0)
                    }
                }
                .foregroundStyle(bar.isToday ? BrandColors.text : BrandColors.dim)
                .lineLimit(1)
                .minimumScaleFactor(DSStatConstants.minimumScale)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(bar.accessibility)
            }
        }
    }

    private func column(_ bar: DSWeekBar, scale: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.radius, style: .continuous)
        return ZStack(alignment: .bottom) {
            if let planned = bar.planned, bar.done.map({ $0 < planned * C.shortShare }) ?? true {
                shape
                    .strokeBorder(
                        bar.state == .today ? BrandColors.accent : BrandColors.neutralBar,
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
