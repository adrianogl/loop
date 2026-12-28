import LoopCore
import SwiftUI

struct WeekClosingNextHeadline: View {
    let closing: WeekClosing
    let title: String

    private typealias T = WeekClosingText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if let phase = T.phase(closing.payload.next) { Text(phase).font(.footnote).foregroundStyle(BrandColors.dim) }
            DSAnswerHeadline(primary: title + T.period, secondary: T.nextSummary(closing.payload.next))
            if let reason = closing.payload.next.reason {
                Text(T.reasonPrefix + reason).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct WeekClosingNextRuns: View {
    let next: WeeklyEmailNext
    let title: String
    let route: (String) -> TrainerRoute?

    private typealias T = WeekClosingText

    var body: some View {
        if !next.runs.isEmpty || next.restDays != nil {
            DSLaneGroup(title: T.nextRuns(title), first: true) {
                ForEach(next.runs, id: \.day) { run in
                    WeekClosingLink(route: route(run.day)) {
                        WeekClosingNextLane(title: T.run(run)) {
                            ForEach(Array(run.steps.enumerated()), id: \.offset) { _, step in
                                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                                    Text(step.text).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                    if let zone = step.zone { Text(zone).fixedSize() }
                                }
                            }
                        }
                    }
                }
                if let rest = next.restDays {
                    Text(rest).font(.footnote).foregroundStyle(BrandColors.dim).padding(.vertical, DSLaneConstants.verticalPadding).weekClosingTopLine()
                }
            }
        }
    }
}

struct WeekClosingNextStrength: View {
    let next: WeeklyEmailNext
    let watch: WeeklyEmailWatch?
    let title: String

    private typealias T = WeekClosingText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !next.strength.isEmpty {
                DSLaneGroup(title: T.nextStrength(title), first: true) {
                    ForEach(Array(next.strength.enumerated()), id: \.offset) { _, session in
                        WeekClosingNextLane(title: T.session(session)) {
                            if !session.exercises.isEmpty {
                                Text(session.exercises.joined(separator: T.joiner)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            if let watch {
                WeekClosingNextLane(title: T.watch(watch)) {
                    Text(T.watchDetail(watch)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct WeekClosingNextLane<Detail: View>: View {
    let title: String
    @ViewBuilder var detail: Detail

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            detail.font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .weekClosingTopLine()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
