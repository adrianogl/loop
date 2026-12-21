import SwiftUI
import LoopCore

struct TrainerAdjustDayStrip: View {
    let cells: [TrainerAdjustDayCell]
    @Binding var selected: Day?

    private typealias C = TrainerAdjustConstants
    private typealias T = TrainerAdjustText

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(cells) { cell in
                        Button { selected = cell.day } label: { label(cell) }
                            .buttonStyle(.plain)
                            .disabled(!cell.isSelectable)
                            .containerRelativeFrame(.horizontal, count: C.rulerColumns, spacing: 0)
                            .id(cell.id)
                            .accessibilityLabel(cell.weekday + C.detailSeparator + cell.title)
                            .accessibilityAddTraits(cell.day == selected ? .isSelected : [])
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .onAppear {
                if let selected { proxy.scrollTo(selected.iso, anchor: .leading) }
            }
        }
    }

    private func label(_ cell: TrainerAdjustDayCell) -> some View {
        let isSelected = cell.day == selected
        let shape = RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
        return VStack(spacing: DSSpacing.s1) {
            Text(cell.isToday ? T.today : TrainerText.weekdayShort(cell.day))
                .font(.caption2.weight(cell.isToday ? .bold : .regular))
                .foregroundStyle(cell.isToday ? BrandColors.accent : BrandColors.dim)
            Text("\(cell.day.day)")
                .font(BrandFonts.number(DSLaneConstants.valueSize))
                .foregroundStyle(cell.isSelectable ? BrandColors.text : BrandColors.dim)
        }
        .frame(maxWidth: .infinity, minHeight: C.rulerCellHeight)
        .overlay {
            if isSelected { shape.strokeBorder(BrandColors.text, lineWidth: C.rulerSelectedBorder) }
        }
        .contentShape(shape)
        .opacity(cell.isSelectable ? 1 : C.unavailableDayOpacity)
    }
}
