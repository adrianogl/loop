import SwiftUI
import TrainingCore

struct TrainerAdjustDayStrip: View {
    let cells: [TrainerAdjustDayCell]
    @Binding var selected: Day?

    private typealias C = TrainerAdjustConstants

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DSSpacing.s2) {
                    ForEach(cells) { cell in
                        Button { selected = cell.day } label: { label(cell) }
                            .buttonStyle(.plain)
                            .disabled(!cell.isSelectable)
                            .id(cell.id)
                            .accessibilityAddTraits(cell.day == selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear {
                if let selected { proxy.scrollTo(selected.iso, anchor: .center) }
            }
            .onChange(of: selected) { _, value in
                if let value { withAnimation { proxy.scrollTo(value.iso, anchor: .center) } }
            }
        }
    }

    private func label(_ cell: TrainerAdjustDayCell) -> some View {
        let isSelected = cell.day == selected
        let shape = RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Text(cell.weekday)
                .font(.caption2.weight(isSelected || cell.isToday ? .bold : .regular))
                .foregroundStyle(isSelected ? BrandColors.accent : BrandColors.dim)
            Text(cell.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(BrandColors.text)
            Text(cell.detail)
                .font(.caption2)
                .foregroundStyle(cell.isDone ? BrandColors.accent : BrandColors.dim)
        }
        .lineLimit(1)
        .padding(.horizontal, DSSpacing.s3)
        .frame(width: C.dayCellWidth, height: C.dayCellHeight, alignment: .leading)
        .background(BrandColors.card, in: shape)
        .overlay(shape.strokeBorder(isSelected ? BrandColors.accent : BrandColors.cardBorder, lineWidth: isSelected ? 2 : 1))
        .opacity(cell.isSelectable ? 1 : C.unavailableDayOpacity)
    }
}
