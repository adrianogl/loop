import SwiftUI

struct DSStepperLane: View {
    let title: String
    var detail: String?
    let value: String
    var canDecrement = true
    var canIncrement = true
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    private typealias C = DSStepperLaneConstants

    var body: some View {
        HStack(spacing: DSLaneConstants.spacing) {
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(title).font(.subheadline).foregroundStyle(BrandColors.text)
                if let detail { Text(detail).font(.caption).foregroundStyle(BrandColors.dim) }
            }
            .accessibilityHidden(true)
            Spacer(minLength: DSLaneConstants.spacing)
            button(C.minus, enabled: canDecrement, action: onDecrement)
            Text(value)
                .font(BrandFonts.number(DSLaneConstants.valueSize))
                .foregroundStyle(BrandColors.text)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(C.valueScale)
                .frame(minWidth: C.valueWidth)
                .accessibilityHidden(true)
            button(C.plus, enabled: canIncrement, action: onIncrement)
        }
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if canIncrement { onIncrement() }
            case .decrement: if canDecrement { onDecrement() }
            @unknown default: break
            }
        }
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(enabled ? BrandColors.text : BrandColors.dim)
                .frame(width: C.buttonSize, height: C.buttonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
