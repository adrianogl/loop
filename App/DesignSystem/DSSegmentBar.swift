import SwiftUI

struct DSSegmentBar<Value: Hashable & Sendable>: View {
    let options: [DSSegmentOption<Value>]
    @Binding var selection: Value
    var neutral = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias C = DSSegmentBarConstants

    var body: some View {
        let outer = RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous)
        HStack(spacing: C.spacing) {
            ForEach(options) { option in
                let selected = option.value == selection
                Button {
                    if reduceMotion { selection = option.value } else { withAnimation(.snappy(duration: C.animation)) { selection = option.value } }
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(selected ? .bold : .medium))
                        .foregroundStyle(selected ? (neutral ? BrandColors.text : BrandColors.onAccent) : (option.isEnabled ? BrandColors.dim : BrandColors.dim.opacity(C.disabledOpacity)))
                        .lineLimit(1)
                        .minimumScaleFactor(C.scale)
                        .frame(maxWidth: .infinity, minHeight: C.segmentHeight)
                        .background {
                            if selected { RoundedRectangle(cornerRadius: DSRadius.control - C.padding, style: .continuous).fill(neutral ? BrandColors.card : BrandColors.accentFill) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!option.isEnabled)
                .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(C.padding)
        .background(BrandColors.track, in: outer)
    }
}
