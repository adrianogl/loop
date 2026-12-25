import SwiftUI
import WorkoutAnalysis

struct AboveExpectedGroup: View {
    let signals: [AboveExpectedSignal]

    private typealias C = WorkoutDetailConstants
    private typealias L = DSLaneConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Label(C.aboveExpectedTitle, systemImage: C.aboveExpectedSymbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.ready)
            DSLaneGroup {
                ForEach(Array(signals.enumerated()), id: \.offset) { _, signal in
                    item(signal)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func item(_ signal: AboveExpectedSignal) -> some View {
        let scale = max(signal.before, signal.today, 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text(C.aboveExpectedTitles[signal.kind] ?? "")
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
            bar(String(format: C.aboveExpectedBeforeFormat, signal.compared), value: signal.before, scale: scale, color: BrandColors.zoneShade(2))
            bar(C.aboveExpectedToday, value: signal.today, scale: scale, color: BrandColors.intensityHard)
        }
        .padding(.vertical, L.verticalPadding)
        .padding(.horizontal, L.horizontalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private func bar(_ label: String, value: Double, scale: Double, color: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .frame(width: C.aboveExpectedLabelWidth, alignment: .leading)
            DSProgressBar(value: value / scale, color: color, height: C.aboveExpectedBarHeight)
            Text(String(format: C.aboveExpectedValueFormat, Int(value)))
                .font(BrandFonts.number(14))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.aboveExpectedValueWidth, alignment: .trailing)
        }
    }
}
