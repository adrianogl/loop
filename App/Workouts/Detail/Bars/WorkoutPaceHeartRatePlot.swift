import SwiftUI
import WorkoutAnalysis

struct WorkoutPaceHeartRatePlot: View {
    let sections: [WorkoutSection]
    let groups: [WorkoutBarGroup]
    let easyHeartRate: ClosedRange<Int>?
    let height: CGFloat
    let metric: WorkoutBarMetric
    @Binding var selection: Int?

    private typealias C = WorkoutChartConstants
    private typealias B = WorkoutBarConstants

    var body: some View {
        let strides = Set(sections.filter { $0.kind == .strides }.flatMap(\.bars).map(\.id))
        let mains = WorkoutChartText.mains(sections)
        let labels = mains.count == 1 ? WorkoutChartText.labels(mains[0], easyHeartRate: easyHeartRate) : nil
        let scale = scale
        GeometryReader { proxy in
            let plotWidth = max(proxy.size.width - C.axisWidth, 1)
            let layout = WorkoutChartLayout(groups, strides: strides, width: plotWidth)
            let parts = layout.parts(sections, width: plotWidth)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    context.translateBy(x: C.axisWidth, y: 0)
                    switch metric {
                    case .pace: drawPace(context, scale: scale, parts: parts, width: plotWidth)
                    case .heartRate: drawHeartRate(context, layout: layout, parts: parts, width: plotWidth)
                    }
                    drawFooter(context, layout: layout, showsAverage: mains.count > 1 && metric == .pace, width: plotWidth)
                    if mains.count > 1 { drawPartLabels(context, parts: parts) }
                }
                .accessibilityHidden(true)
                switch metric {
                case .pace:
                    bars(layout, scale: scale)
                    partLines(parts, scale: scale)
                    if let labels { labelRow(labels.target, average: labels.average, isTarget: true).padding(.leading, C.axisWidth) }
                case .heartRate:
                    if let labels { labelRow(labels.heartRateBand, average: labels.heartRateAverage, isTarget: labels.isHeartRateTarget).padding(.leading, C.axisWidth) }
                }
                touches(layout, height: proxy.size.height)
            }
        }
        .frame(height: base + (showsNumbers ? C.numberRowHeight : 0) + (groups.count > 1 ? C.groupRowHeight : 0))
    }

    private var base: CGFloat { C.labelRowHeight + height }
    private var showsNumbers: Bool { groups.contains { $0.bars.contains { $0.number != nil } } }

    private var scale: WorkoutBarScale {
        let mains = Set(sections.filter(\.isMain).flatMap(\.bars).map(\.id))
        let bars = groups.flatMap(\.bars)
        return WorkoutBarScale(
            main: bars.filter { mains.contains($0.id) }.compactMap(WorkoutBarScale.pace), others: bars.filter { !mains.contains($0.id) }.compactMap(WorkoutBarScale.pace),
            target: WorkoutChartText.paceTargets(sections)
        )
    }

    private func y(_ share: Double) -> CGFloat { base - height * share * C.heightRatio }

    private func labelRow(_ band: String?, average: String?, isTarget: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            if let band { Text(band).fontWeight(isTarget ? .semibold : .regular).foregroundStyle(isTarget ? BrandColors.accent : BrandColors.dim) }
            Spacer(minLength: 0)
            if let average { Text(average).fontWeight(.semibold).foregroundStyle(BrandColors.text) }
        }
        .font(.footnote.monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(B.minimumTextScale)
        .accessibilityElement(children: .combine)
    }

    private func bars(_ layout: WorkoutChartLayout, scale: WorkoutBarScale) -> some View {
        ForEach(layout.bars) { item in
            let barHeight = height * (WorkoutBarScale.pace(item.bar).map { scale.share($0) * C.heightRatio } ?? B.pauseShare)
            let isFilled = item.bar.fit == .onTarget || item.bar.fit == .none
            WorkoutBarMark(fit: item.bar.fit, isPause: item.bar.isPause)
                .opacity(selection == nil || selection == item.id ? 1 : B.unselectedOpacity)
                .background { if isFilled { WorkoutBarShape().fill(BrandColors.background) } }
                .frame(width: item.width, height: barHeight)
                .offset(x: C.axisWidth + item.x, y: base - barHeight)
        }
        .accessibilityHidden(true)
    }

    private func partLines(_ parts: [WorkoutChartPart], scale: WorkoutBarScale) -> some View {
        ForEach(parts) { part in
            if let target = WorkoutChartText.paceTarget(part.section) {
                ForEach([target.fast, target.slow], id: \.self) { pace in
                    Rectangle().fill(BrandColors.accentFill)
                        .frame(width: part.width, height: C.lineWidth)
                        .offset(x: C.axisWidth + part.x, y: y(scale.share(pace)) - C.lineWidth / 2)
                }
            }
            if let pace = part.section.averages.paceSeconds {
                Rectangle().fill(BrandColors.text)
                    .frame(width: part.width, height: C.averageWidth)
                    .background { Rectangle().fill(BrandColors.background).frame(height: C.averageHalo) }
                    .offset(x: C.axisWidth + part.x, y: y(scale.share(pace)) - C.averageWidth / 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func touches(_ layout: WorkoutChartLayout, height: CGFloat) -> some View {
        ForEach(layout.bars) { item in
            Button {
                withAnimation(.snappy) { selection = selection == item.id ? nil : item.id }
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: item.width, height: height)
            .offset(x: C.axisWidth + item.x)
            .accessibilityLabel(WorkoutBarText.sentence(item.bar))
            .accessibilityAddTraits(selection == item.id ? .isSelected : [])
        }
    }

    private func drawPace(_ context: GraphicsContext, scale: WorkoutBarScale, parts: [WorkoutChartPart], width: CGFloat) {
        for pace in scale.ticks + [scale.cutTick].compactMap({ $0 }) {
            let line = y(scale.share(pace))
            context.stroke(horizontal(line, width: width), with: .color(BrandColors.line), lineWidth: 1)
            axisLabel(context, WorkoutFormat.clock(pace), y: line)
        }
        if let cutTick = scale.cutTick { drawCut(context, y: y(scale.share(cutTick)) - C.cutMarkOffset) }
        for part in parts {
            guard let target = WorkoutChartText.paceTarget(part.section) else { continue }
            let top = y(scale.share(target.fast))
            let bottom = y(scale.share(target.slow))
            context.fill(Path(CGRect(x: part.x, y: top, width: part.width, height: bottom - top)), with: .color(BrandColors.accentFill.opacity(C.bandOpacity)))
        }
    }

    private func drawFooter(_ context: GraphicsContext, layout: WorkoutChartLayout, showsAverage: Bool, width: CGFloat) {
        context.stroke(horizontal(base, width: width), with: .color(BrandColors.line), lineWidth: 1)
        for item in layout.bars where layout.numbered.contains(item.id) {
            guard let number = item.bar.number else { continue }
            context.draw(caption("\(number)"), at: CGPoint(x: item.middle, y: base + C.numberRowHeight / 2 + 1))
        }
        guard layout.groups.count > 1 else { return }
        drawGroups(context, layout: layout, showsAverage: showsAverage, width: width)
    }

    private func drawGroups(_ context: GraphicsContext, layout: WorkoutChartLayout, showsAverage: Bool, width: CGFloat) {
        let line = base + (showsNumbers ? C.numberRowHeight : 0) + C.groupRowHeight / 2
        var used: [ClosedRange<CGFloat>] = []
        for group in layout.groups.sorted(by: { $0.width > $1.width }) {
            for title in WorkoutChartText.groupTitles(group, showsAverage: showsAverage) {
                let text = context.resolve(caption(title))
                let size = text.measure(in: CGSize(width: width, height: C.groupRowHeight)).width
                let x = min(max(group.x + group.width / 2 - size / 2, 0), max(width - size, 0))
                let span = x - C.groupTitleSpacing ... x + size + C.groupTitleSpacing
                guard title == group.title || size <= group.width, !used.contains(where: { $0.overlaps(span) }) else { continue }
                used.append(span)
                context.draw(text, at: CGPoint(x: x, y: line), anchor: .leading)
                break
            }
        }
    }

    private func drawPartLabels(_ context: GraphicsContext, parts: [WorkoutChartPart]) {
        let color = metric == .pace ? BrandColors.accent : BrandColors.text
        for part in parts {
            for label in WorkoutChartText.partLabels(part.section, metric: metric) {
                let text = context.resolve(Text(label).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(color))
                guard text.measure(in: CGSize(width: CGFloat.infinity, height: C.labelRowHeight)).width <= part.width - C.groupTitleSpacing else { continue }
                context.draw(text, at: CGPoint(x: part.x + part.width / 2, y: C.labelRowHeight / 2), anchor: .center)
                break
            }
        }
    }

    private func drawCut(_ context: GraphicsContext, y: CGFloat) {
        var mark = Path()
        let left = -C.axisLabelGap - C.cutMarkSize.width
        mark.move(to: CGPoint(x: left, y: y))
        for step in 1 ... 4 {
            mark.addLine(to: CGPoint(x: left + C.cutMarkSize.width * CGFloat(step) / 4, y: y + (step.isMultiple(of: 2) ? 0 : -C.cutMarkSize.height)))
        }
        context.stroke(mark, with: .color(BrandColors.dim), lineWidth: 1)
    }

    private func drawHeartRate(_ context: GraphicsContext, layout: WorkoutChartLayout, parts: [WorkoutChartPart], width: CGFloat) {
        let values = layout.points.map { Double($0.heartRate) }
        guard let low = values.min().map({ $0 - C.heartRatePadding }), let high = values.max().map({ $0 + C.heartRatePadding }) else { return }
        let top = C.labelRowHeight + C.heartRateTopInset
        let span = max(height - C.heartRateTopInset - C.heartRateBottomInset, 1)
        func y(_ value: Double) -> CGFloat { top + span * (1 - (min(max(value, low), high) - low) / (high - low)) }
        for tick in WorkoutBarScale.ticks(from: low, to: high, count: C.heartRateTickCount) {
            context.stroke(horizontal(y(tick), width: width), with: .color(BrandColors.line), lineWidth: 1)
            axisLabel(context, "\(Int(tick))", y: y(tick))
        }
        for part in parts {
            if let band = WorkoutChartText.heartRateBand(part.section, easyHeartRate: easyHeartRate), Double(band.upperBound) > low, Double(band.lowerBound) < high {
                let edge = y(Double(band.upperBound))
                let isTarget = TargetFitBuilder.isHeartRate(part.section.target)
                let color = isTarget ? BrandColors.accentFill.opacity(C.bandOpacity) : BrandColors.text.opacity(C.heartRateBandOpacity)
                context.fill(Path(CGRect(x: part.x, y: edge, width: part.width, height: y(Double(band.lowerBound)) - edge)), with: .color(color))
            }
            if let average = part.section.averages.heartRate {
                var line = Path()
                line.move(to: CGPoint(x: part.x, y: y(Double(average))))
                line.addLine(to: CGPoint(x: part.x + part.width, y: y(Double(average))))
                context.stroke(line, with: .color(BrandColors.dim), lineWidth: C.averageWidth)
            }
        }
        let positions = layout.points.map { CGPoint(x: $0.x, y: y(Double($0.heartRate))) }
        var line = Path()
        line.addLines(positions)
        context.stroke(line, with: .color(BrandColors.text), style: StrokeStyle(lineWidth: C.heartRateLineWidth, lineCap: .round, lineJoin: .round))
        let regularDot = layout.labeled.count == positions.count ? C.dotSize : C.denseDotSize
        for (index, position) in positions.enumerated() {
            let isSelected = layout.points[index].id == selection
            let dot = isSelected ? C.selectedDotSize : regularDot
            context.fill(Path(ellipseIn: CGRect(x: position.x - dot / 2, y: position.y - dot / 2, width: dot, height: dot)), with: .color(BrandColors.text))
            guard isSelected || layout.labeled.contains(index) else { continue }
            let text = context.resolve(Text("\(layout.points[index].heartRate)").font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(BrandColors.text))
            let half = text.measure(in: CGSize(width: width, height: C.labelRowHeight)).width / 2
            let x = min(max(position.x, half), max(width - half, half))
            var halo = context
            for _ in 0 ..< C.labelHaloPasses { halo.addFilter(.shadow(color: BrandColors.background, radius: C.labelHaloRadius)) }
            halo.draw(text, at: CGPoint(x: x, y: position.y - dot / 2 - C.dotLabelGap), anchor: .bottom)
        }
    }

    private func horizontal(_ y: CGFloat, width: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: width, y: y))
        }
    }

    private func axisLabel(_ context: GraphicsContext, _ text: String, y: CGFloat) {
        context.draw(caption(text), at: CGPoint(x: -C.axisLabelGap, y: y), anchor: .trailing)
    }

    private func caption(_ text: String) -> Text {
        Text(text).font(.caption.monospacedDigit()).foregroundStyle(BrandColors.dim)
    }
}
