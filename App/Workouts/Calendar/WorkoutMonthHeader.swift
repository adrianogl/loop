import LoopCore
import SwiftUI

struct WorkoutMonthHeader: View {
    @Binding var month: Day
    let kilometers: Double
    let today: Day

    private typealias C = WorkoutCalendarConstants

    var body: some View {
        let headline = WorkoutCalendarText.headline(kilometers: kilometers, month: month, today: today)
        HStack(alignment: .center, spacing: DSSpacing.s2) {
            DSAnswerHeadline(primary: headline.0, secondary: headline.1)
            HStack(spacing: 0) {
                button(C.previousSymbol, label: C.previousMonth, by: -1)
                button(C.nextSymbol, label: C.nextMonth, by: 1)
            }
        }
    }

    private func button(_ symbol: String, label: String, by months: Int) -> some View {
        Button { month = WorkoutCalendarModel.shift(month, by: months) } label: {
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
}
