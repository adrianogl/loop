import Charts
import SwiftUI
import LoopCore

struct StrengthLoadRow: View {
    let series: StrengthLoadSeries

    var body: some View {
        HStack(spacing: DSSpacing.s3) {
            Text(series.name).font(.subheadline).foregroundStyle(BrandColors.text).lineLimit(2)
            Spacer(minLength: DSSpacing.s2)
            if series.points.count > 1 {
                StrengthSparkline(values: series.points.map(\.top), color: BrandColors.text)
            }
            Text(StrengthText.weightLabel(series.current)).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
                .lineLimit(1).fixedSize()
            Text(StrengthText.changeMark(series.change))
                .font(.caption.weight(.semibold))
                .foregroundStyle((series.change ?? 0) > 0 ? BrandColors.accent : (series.change ?? 0) < 0 ? BrandColors.attentionText : BrandColors.dim)
                .frame(width: StrengthConstants.changeWidth, alignment: .trailing)
            CardLinkChevron()
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
    }
}

struct StrengthWorkoutTags: View {
    let series: StrengthLoadSeries

    var body: some View {
        HStack(spacing: DSSpacing.s1) {
            ForEach(Array(series.workouts.enumerated()), id: \.offset) { _, title in
                DSChip(text: title)
            }
        }
    }
}

struct StrengthLoadsCard: View {
    let model: StrengthModel
    var showsHeader = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsHeader {
                DSCardLabel(StrengthText.loadsTitle).padding(.bottom, 4)
            }
            if model.loadSeries.isEmpty {
                DSEmptyState(symbol: StrengthText.loadsEmptySymbol, title: StrengthText.loadsEmptyTitle, text: StrengthText.loadsEmpty)
            }
            ForEach(Array(model.loadSeries.prefix(StrengthConstants.loadsCardLimit).enumerated()), id: \.element.id) { index, series in
                NavigationLink {
                    StrengthLoadDetailView(model: model, key: series.key)
                } label: {
                    StrengthLoadRow(series: series)
                }
                .buttonStyle(.cardLink)
                .overlay(alignment: .top) { if index > 0 { Divider().overlay(BrandColors.line) } }
            }
            if showsHeader ? !model.loadSeries.isEmpty : model.loadSeries.count > StrengthConstants.loadsCardLimit {
                NavigationLink {
                    StrengthLoadsView(model: model)
                } label: {
                    CardLinkFooter(title: showsHeader ? StrengthText.seeAllLoads : StrengthText.seeAll).padding(.top, 4)
                }
                .buttonStyle(.cardLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct StrengthLoadsView: View {
    let model: StrengthModel

    var body: some View {
        let series = model.loadSeries
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if series.isEmpty {
                    DSAnswerHeadline(primary: StrengthText.loadsEmptyHeadline, secondary: StrengthText.loadsEmptyDetail)
                } else {
                    DSAnswerHeadline(primary: StrengthText.loadsHeadline(series), secondary: StrengthText.loadsTopRise(series))
                    DSLaneGroup(title: StrengthText.loadsSubtitleWatch) {
                        ForEach(series) { item in
                            NavigationLink {
                                StrengthLoadDetailView(model: model, key: item.key)
                            } label: {
                                StrengthLoadRow(series: item)
                            }
                            .buttonStyle(.cardLink)
                        }
                    }
                    Text(StrengthText.loadsNote).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(StrengthText.loadsShortTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct StrengthLoadDetailView: View {
    let model: StrengthModel
    let key: String

    var body: some View {
        ScrollView {
            if let series = model.loadSeries(key: key) {
                StrengthLoadDetailContent(series: series)
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
            }
        }
        .background(BrandBackground())
        .navigationTitle(model.loadSeries(key: key)?.name ?? StrengthText.loadDetailTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct StrengthLoadDetailContent: View {
    let series: StrengthLoadSeries

    private typealias T = StrengthText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            StrengthWorkoutTags(series: series)
            HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s3) {
                Text(T.weightLabel(series.current)).font(BrandFonts.number(StrengthConstants.bigNumberSize)).foregroundStyle(BrandColors.text)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let change = series.change, let first = series.points.first {
                    Text(T.changeMark(change) + " " + T.sinceLabel(first.day))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(change > 0 ? BrandColors.accent : change < 0 ? BrandColors.attentionText : BrandColors.dim)
                }
            }
            .accessibilityElement(children: .combine)
            DSAnswerHeadline(primary: T.loadTrend(series), secondary: series.record.map { T.recordSentence($0.top, $0.day) })
            chart(series).padding(.top, DSSpacing.s2)
            legend(series)
            DSLaneGroup(title: T.records) {
                ForEach(series.points.reversed()) { point in
                    DSLane(title: T.recordLine(point.day, workout: point.workout)) {
                        HStack(spacing: DSSpacing.s2) {
                            DSChip(text: point.fromWatch ? T.fromWatch : T.fromMFIT)
                            Text(T.loadsList(point.loads)).font(.subheadline.monospacedDigit()).foregroundStyle(BrandColors.text)
                            if series.isNewRecord && point.id == series.points.last?.id {
                                Text(T.recordMark).font(.caption.weight(.bold)).foregroundStyle(BrandColors.accent)
                            }
                        }
                    }
                }
            }
        }
    }

    private func chart(_ series: StrengthLoadSeries) -> some View {
        Chart {
            ForEach(series.points) { point in
                LineMark(x: .value(T.chartDay, point.day.chartDate), y: .value(T.chartLoad, point.top))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                PointMark(x: .value(T.chartDay, point.day.chartDate), y: .value(T.chartLoad, point.top))
                    .foregroundStyle(BrandColors.text)
                    .symbol(symbol(point.workout, in: series))
                    .symbolSize(StrengthConstants.pointSize)
            }
            if let record = series.record {
                RuleMark(y: .value(T.chartLoad, record.top))
                    .foregroundStyle(BrandColors.dim)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: StrengthConstants.recordDash))
                    .annotation(position: .top, alignment: .leading) {
                        Text(T.recordChartLabel(record.top)).font(.caption2).foregroundStyle(BrandColors.dim)
                    }
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis { AxisMarks(position: .leading) }
        .frame(height: StrengthConstants.loadChartHeight)
    }

    private func legend(_ series: StrengthLoadSeries) -> some View {
        HStack(spacing: DSSpacing.s3) {
            ForEach(Array(series.workouts.enumerated()), id: \.offset) { index, workout in
                HStack(spacing: DSSpacing.s1) {
                    Image(systemName: StrengthConstants.workoutSymbols[index % StrengthConstants.workoutSymbols.count])
                        .font(.caption2).foregroundStyle(BrandColors.text)
                    Text(workout).font(.caption2).foregroundStyle(BrandColors.dim)
                }
            }
            Text(T.loadChartLegend).font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .combine)
    }

    private func symbol(_ workout: String, in series: StrengthLoadSeries) -> BasicChartSymbolShape {
        let index = series.workouts.firstIndex(of: workout) ?? 0
        return StrengthConstants.chartSymbols[index % StrengthConstants.chartSymbols.count]
    }
}


struct StrengthRecordBadge: View {
    var body: some View {
        Text(StrengthText.recordMark).font(.caption.weight(.bold)).foregroundStyle(BrandColors.accent)
    }
}
