import LoopCore
import SwiftUI

struct WeekClosingRunSection: View {
    let rows: [WeekClosingRunRow]

    var body: some View {
        DSLaneGroup(title: WeekClosingText.runSection, first: true) {
            ForEach(rows) { row in
                WeekClosingLink(route: row.route) { WeekClosingRunLane(row: row) }
            }
        }
    }
}

struct WeekClosingStrengthSection: View {
    let rows: [WeekClosingStrengthRow]

    var body: some View {
        if !rows.isEmpty {
            DSLaneGroup(title: WeekClosingText.strength, first: true) {
                ForEach(rows) { row in
                    WeekClosingLink(route: row.route) { WeekClosingStrengthLane(row: row) }
                }
            }
        }
    }
}

struct WeekClosingLink<Label: View>: View {
    let route: TrainerRoute?
    @ViewBuilder var label: Label

    var body: some View {
        if let route {
            NavigationLink(value: route) { label }.buttonStyle(.cardLink)
        } else {
            label
        }
    }
}

struct WeekClosingDate: View {
    let day: Day

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(TrainerText.weekdayShort(day)).font(.subheadline)
            Text("\(day.day)").font(.caption).monospacedDigit()
        }
        .foregroundStyle(BrandColors.dim)
        .fixedSize()
        .frame(minWidth: TrainerWeekBoardConstants.dayWidth, alignment: .leading)
    }
}

struct WeekClosingRunLane: View {
    let row: WeekClosingRunRow

    private typealias C = TrainerWeekBoardConstants
    private typealias T = WeekClosingText

    var body: some View {
        Group {
            if row.isRest { rest } else { run }
        }
        .weekClosingTopLine()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var rest: some View {
        HStack(spacing: DSSpacing.s2) {
            Text("\(TrainerText.weekdayShort(row.day)) \(row.day.day)").font(.caption).monospacedDigit()
            Text(row.title).font(.footnote)
        }
        .foregroundStyle(BrandColors.dim)
        .frame(minHeight: C.restRowHeight)
    }

    private var run: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            WeekClosingDate(day: row.day)
            VStack(alignment: .leading, spacing: C.loadSpacing) {
                Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                if let load = row.load { WeekClosingLoadBar(load: load, zone: row.zone) }
                Grid(alignment: .topLeading, horizontalSpacing: DSSpacing.s2, verticalSpacing: DSLaneConstants.detailSpacing) {
                    line(T.planned, row.planned, tone: .done)
                    line(T.done, row.done, tone: row.doneTone)
                }
                if let note = row.note { Text(note).font(.caption).foregroundStyle(BrandColors.dim) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let kilometers = row.kilometers { distance(kilometers) }
            Text(row.score.map(String.init) ?? "")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                .monospacedDigit()
                .fixedSize()
                .frame(minWidth: WeekClosingConstants.scoreWidth, alignment: .trailing)
                .accessibilityLabel(row.score.map { "\(T.scoreLabel) \($0)" } ?? "")
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
    }

    private func line(_ label: String, _ value: String, tone: TrainerBoardTone) -> some View {
        GridRow {
            Text(label).foregroundStyle(BrandColors.dim).fixedSize()
            Text(T.unbroken(value))
                .foregroundStyle(TrainerWeekBoardText.color(tone))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.footnote)
        .monospacedDigit()
    }

    private func distance(_ kilometers: Double) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: C.unitSpacing) {
            Text(WeeklyPublishText.km(kilometers))
                .font(BrandFonts.number(DSLaneConstants.valueSize))
                .foregroundStyle(row.isPending ? BrandColors.dim : BrandColors.text)
            Text(C.kilometerUnit).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .fixedSize()
    }
}

struct WeekClosingLoadBar: View {
    let load: TrainerWeekLaneLoad
    let zone: Int?

    private typealias C = TrainerWeekBoardConstants

    var body: some View {
        VStack(alignment: .leading, spacing: C.loadBarSpacing) {
            TrainerDifficultySegments(
                score: score, color: TrainerWeekBoardText.loadColor(zone: zone), height: C.loadHeight, spacing: C.loadSegmentSpacing,
                emptyColor: BrandColors.text.opacity(C.loadEmptyOpacity)
            )
            .frame(maxWidth: C.loadWidth)
            TrainerWeekBoardText.loadCaption(load, zone: zone).font(.caption).monospacedDigit().fixedSize(horizontal: false, vertical: true)
        }
    }

    private var score: Int {
        if case .done(_, let done) = load { done ?? 0 } else { 0 }
    }
}

struct WeekClosingStrengthLane: View {
    let row: WeekClosingStrengthRow

    var body: some View {
        HStack(alignment: .center, spacing: TrainerWeekBoardConstants.spacing) {
            WeekClosingDate(day: row.day)
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(row.title).font(.subheadline).foregroundStyle(BrandColors.text)
                Text(row.source).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(row.done)
                .font(.subheadline)
                .foregroundStyle(TrainerWeekBoardText.color(row.tone))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .weekClosingTopLine()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
