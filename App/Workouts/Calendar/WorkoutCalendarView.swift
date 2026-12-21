import SwiftUI
import LoopCore

struct WorkoutCalendarView: View {
    @Binding var month: Day
    @Binding var selected: Day
    let days: [String: WorkoutCalendarDay]
    let today: Day

    private typealias C = WorkoutCalendarConstants

    var body: some View {
        VStack(spacing: DSSpacing.s2) {
            HStack {
                navButton(C.previousSymbol, label: C.previousMonth) { month = WorkoutCalendarModel.shift(month, by: -1) }
                Spacer()
                Text(WorkoutCalendarModel.title(month).lowercased()).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer()
                navButton(C.nextSymbol, label: C.nextMonth) { month = WorkoutCalendarModel.shift(month, by: 1) }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: C.cellSpacing), count: 7), spacing: C.cellSpacing) {
                ForEach(Array(WeekStart.current.ordered(TrainerConstants.weekdayShort).enumerated()), id: \.offset) { _, name in
                    Text(name).font(.caption2).foregroundStyle(BrandColors.dim)
                }
                ForEach(WorkoutCalendarModel.grid(month: month), id: \.iso) { day in cell(day) }
            }
            Text(C.legend).font(.caption2).foregroundStyle(BrandColors.dim).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func navButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.navCircle, height: C.navCircle)
                .background(BrandColors.track, in: Circle())
                .frame(width: C.navButtonSize, height: C.navButtonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func cell(_ day: Day) -> some View {
        let info = days[day.iso] ?? WorkoutCalendarDay()
        let inMonth = day.month == month.month && day.year == month.year
        let isToday = day == today
        let shape = RoundedRectangle(cornerRadius: C.cellRadius, style: .continuous)
        return Button { selected = day } label: {
            VStack(spacing: C.dotSpacing) {
                Text("\(day.day)").font(.caption).monospacedDigit()
                    .foregroundStyle(isToday ? BrandColors.accent : BrandColors.text)
                HStack(spacing: C.markSpacing) {
                    Text(WorkoutCalendarText.value(info, isToday: isToday))
                        .font(info.ran ? BrandFonts.number(C.kilometersSize) : .caption2)
                        .foregroundStyle(isToday && !info.ran ? BrandColors.accent : (info.ran ? BrandColors.text : BrandColors.dim))
                        .lineLimit(1)
                        .minimumScaleFactor(C.scale)
                    if info.strength || info.mfit {
                        Text(C.strengthMark).font(.caption2).foregroundStyle(BrandColors.text)
                    }
                }
                .frame(height: C.valueHeight)
            }
            .padding(.vertical, C.cellVerticalPadding)
            .frame(maxWidth: .infinity, minHeight: C.cellHeight)
            .overlay(shape.strokeBorder(day == selected ? BrandColors.text : .clear, lineWidth: C.selectedBorder))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .opacity(inMonth ? 1 : C.outsideOpacity)
        .accessibilityLabel(WorkoutCalendarText.accessibility(day, info: info))
        .accessibilityAddTraits(day == selected ? .isSelected : [])
    }
}
