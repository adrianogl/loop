import SwiftUI
import WorkoutAnalysis

struct StretchDetailView: View {
    let bar: WorkoutBar
    let section: WorkoutSection
    let note: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = StretchDetailTextConstants

    var body: some View {
        let summary = StretchDetailText.summary(bar, section: section)
        let curves = StretchDetailText.curves(bar, section: section)
        let numbers = StretchDetailText.numbers(bar, section: section)
        let form = numbers.filter(StretchDetailText.isRunningForm)
        let effort = numbers.filter { !StretchDetailText.isRunningForm($0) }
        VStack(alignment: .leading, spacing: C.rowSpacing) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(bar.name).font(.headline)
                    Spacer(minLength: DSSpacing.s2)
                    Text(WorkoutSectionText.value(bar)).font(BrandFonts.number(C.valueSize))
                }
                .foregroundStyle(BrandColors.text)
                if !summary.lead.isEmpty {
                    (Text(summary.lead).fontWeight(.semibold).foregroundStyle(BrandColors.text) + Text(summary.rest.isEmpty ? "" : " " + summary.rest).foregroundStyle(BrandColors.dim))
                        .font(.subheadline.monospacedDigit())
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            if !curves.isEmpty { curveRow(curves) }
            if !effort.isEmpty { ruled { grid(effort) } }
            if !form.isEmpty {
                ruled {
                    DSExplainedTitle(ExplanationConstants.runningFormTitle, items: ExplanationConstants.runningForm, style: .caption)
                    grid(form)
                }
            }
            if bar.kilometers.count > 1 || bar.block.laps.count > 1 { WorkoutLapRows(bar: bar) }
            if let note {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func curveRow(_ curves: [StretchCurve]) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: C.rowSpacing)) : AnyLayout(HStackLayout(alignment: .top, spacing: C.curveSpacing))
        return layout {
            ForEach(curves, id: \.title) { curve in
                VStack(spacing: DSSpacing.tight) {
                    HStack(spacing: DSSpacing.s1) {
                        Text(curve.title).foregroundStyle(BrandColors.dim)
                        Spacer(minLength: 0)
                        Text(curve.range).fontWeight(.semibold).foregroundStyle(BrandColors.text)
                    }
                    .font(.footnote.monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(WorkoutBarConstants.minimumTextScale)
                    StretchCurveLine(curve: curve).frame(height: C.curveHeight).accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func grid(_ numbers: [StretchNumber]) -> some View {
        let columns = typeSize.isAccessibilitySize ? C.largeTextColumns : C.columns
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: C.columnSpacing, alignment: .topLeading), count: columns), alignment: .leading, spacing: C.rowSpacing) {
            ForEach(numbers) { number in
                VStack(alignment: .leading, spacing: 1) {
                    Text(number.value).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.text).lineLimit(1)
                    Text(number.caption).font(.footnote).foregroundStyle(BrandColors.text)
                    if let note = number.note { Text(note).font(.caption.monospacedDigit()).foregroundStyle(BrandColors.dim) }
                }
                .minimumScaleFactor(WorkoutBarConstants.minimumTextScale)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func ruled(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: C.rowSpacing) { content() }
            .padding(.top, C.rowSpacing)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}

struct StretchCurveLine: View {
    let curve: StretchCurve

    private typealias C = StretchDetailTextConstants

    var body: some View {
        Canvas { context, size in
            let bounds = curve.values + [curve.band?.lowerBound, curve.band?.upperBound].compactMap { $0 }
            guard let smallest = bounds.min(), let largest = bounds.max(), curve.values.count > 1 else { return }
            let slack = max(curve.minimumSpan - (largest - smallest), 0) / 2
            let low = smallest - slack
            let high = largest + slack
            func y(_ value: Double) -> CGFloat {
                let share = (value - low) / (high - low)
                return C.curveInset + (size.height - C.curveInset * 2) * (curve.isInverted ? share : 1 - share)
            }
            if let band = curve.band {
                let edges = [y(band.lowerBound), y(band.upperBound)].sorted()
                context.fill(Path(CGRect(x: 0, y: edges[0], width: size.width, height: edges[1] - edges[0])), with: .color(BrandColors.accentFill.opacity(C.bandOpacity)))
            }
            var line = Path()
            line.addLines(curve.values.enumerated().map { CGPoint(x: size.width * CGFloat($0.offset) / CGFloat(curve.values.count - 1), y: y($0.element)) })
            context.stroke(line, with: .color(BrandColors.text), style: StrokeStyle(lineWidth: C.curveLineWidth, lineCap: .round, lineJoin: .round))
        }
    }
}
