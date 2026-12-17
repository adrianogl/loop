import SwiftUI

struct PredictionSeriesToggle: View {
    let series: PredictionSeries
    let isOn: Bool
    let action: () -> Void

    private typealias C = PredictionSeriesConstants

    var body: some View {
        Button(action: action) {
            HStack(spacing: C.markSpacing) {
                mark
                Text(C.names[series] ?? "")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(isOn ? BrandColors.text : BrandColors.dim.opacity(C.offTextOpacity))
                    .lineLimit(1)
            }
            .padding(.horizontal, C.buttonHorizontalPadding)
            .frame(height: C.buttonHeight)
            .background(isOn ? BrandColors.iconTile : Color.clear, in: Capsule())
            .overlay(border)
            .padding(.vertical, C.touchVerticalPadding)
            .padding(.horizontal, C.touchHorizontalPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .accessibilityLabel(C.names[series] ?? "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var border: some View {
        Capsule().strokeBorder(
            BrandColors.text.opacity(isOn ? C.onBorderOpacity : C.offBorderOpacity),
            style: StrokeStyle(lineWidth: C.borderWidth, dash: isOn ? [] : C.offBorderDash)
        )
    }

    private var color: Color {
        guard isOn else { return BrandColors.dim.opacity(C.offMarkOpacity) }
        switch series {
        case .loop: return BrandColors.accent
        case .garmin: return BrandColors.garmin
        case .loopLastYear: return BrandColors.accent.opacity(GarminComparisonConstants.loopLastYearOpacity)
        case .garminLastYear: return BrandColors.garmin.opacity(GarminComparisonConstants.garminLastYearOpacity)
        case .races: return BrandColors.race
        }
    }

    @ViewBuilder
    private var mark: some View {
        switch C.marks[series] ?? .bar {
        case let .line(dashed, width):
            Path { path in
                path.move(to: CGPoint(x: 0, y: C.markHeight / 2))
                path.addLine(to: CGPoint(x: C.markWidth, y: C.markHeight / 2))
            }
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: dashed ? .round : .butt, dash: dashed ? C.markDash : []))
            .frame(width: C.markWidth, height: C.markHeight)
        case .bar:
            RoundedRectangle(cornerRadius: C.barRadius)
                .fill(color)
                .frame(width: C.barWidth, height: C.markHeight)
        }
    }
}
