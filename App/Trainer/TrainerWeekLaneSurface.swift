import LoopCore
import SwiftUI

struct TrainerWeekLaneSurface: ViewModifier {
    let isHighlighted: Bool
    let hidesTopLine: Bool

    func body(content: Content) -> some View {
        content
            .background {
                if isHighlighted {
                    RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
                        .fill(BrandColors.track)
                        .padding(.horizontal, -TrainerWeekBoardConstants.todayOutset)
                }
            }
            .overlay(alignment: .top) {
                if !isHighlighted && !hidesTopLine { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
            .contentShape(Rectangle())
    }
}

extension View {
    func weekLaneSurface(isHighlighted: Bool, hidesTopLine: Bool) -> some View {
        modifier(TrainerWeekLaneSurface(isHighlighted: isHighlighted, hidesTopLine: hidesTopLine))
    }
}

struct TrainerWeekLaneDate: View {
    let day: Day
    let isToday: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(TrainerText.weekdayShort(day)).font(.subheadline.weight(isToday ? .semibold : .regular))
            Text("\(day.day)").font(.caption.weight(isToday ? .semibold : .regular)).monospacedDigit()
        }
        .foregroundStyle(isToday ? BrandColors.accent : BrandColors.dim)
        .frame(width: TrainerWeekBoardConstants.dayWidth, alignment: .leading)
    }
}
