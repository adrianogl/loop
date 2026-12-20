import Insights
import SwiftUI

struct TodayWeekDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    let model: TodayModel
    let trainer: [TrainerWorkout]
    let goal: Int
    var strength: StrengthModel?

    private typealias C = WeeklyReportConstants
    private typealias G = GamificationText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                let shown = model.shownWeekReport(trainer: trainer)
                let display = app.gamification.weekScore(displayedFrom: shown.start)
                Text(WeeklyReportText.groupTitle(shown, isClosed: model.shownWeek.isClosed))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .padding(.bottom, DSSpacing.s2)
                if let display { scoreHeader(display) }
                DSAnswerHeadline(primary: WeeklyReportText.answer(display: display, report: shown), secondary: shown.text, size: DSAnswerHeadlineConstants.detailSize)
                    .padding(.vertical, DSSpacing.s4)
                WeekVolumeHeadline(report: shown)
                WeeklyDaysRow(days: shown.days, compact: sizeClass != .regular, strength: strength?.weekSummary(start: shown.start)?.titles ?? [:], neutral: true)
                    .padding(.top, DSSpacing.s3)
                if !shown.note.isEmpty {
                    Text(String(format: C.warningFormat, shown.note))
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.attentionText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, DSSpacing.s3)
                }
                scoreLanes(shown, display: display)
                if let summary = strength?.weekSummary(start: shown.start) {
                    DSLaneGroup(title: StrengthText.section) {
                        WeeklyStrengthBlock(summary: summary, sources: app.trainer.strengthTally(weekStart: shown.start))
                            .padding(.vertical, DSSpacing.s3)
                    }
                }
                DSSectionTitle(C.volumeTitle)
                    .padding(.top, DSLaneConstants.groupTop)
                    .padding(.bottom, DSSpacing.s2)
                VolumeHistoryCard(week: model.summary.week, goal: goal, planned: model.plannedWeeks)
                if !model.shownWeek.isCurrent {
                    let current = model.currentWeekReport(trainer: trainer)
                    DSLaneGroup(title: WeeklyReportText.groupTitle(current, isClosed: false)) {
                        WeekVolumeHeadline(report: current, size: C.secondaryNumberSize)
                            .padding(.vertical, DSSpacing.s3)
                        WeeklyDaysRow(days: current.days, compact: sizeClass != .regular, strength: strength?.weekSummary(start: current.start)?.titles ?? [:], neutral: true)
                            .padding(.bottom, DSSpacing.s3)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationTitle(C.detailTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func scoreHeader(_ display: WeekScoreDisplay) -> some View {
        HStack(alignment: .center, spacing: DSSpacing.s4) {
            DSTrackOval(state: .score(display.score.value), color: BrandColors.accentFill, accessibilityName: G.weekScoreLabel)
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(G.weekScoreLabel).font(.subheadline).foregroundStyle(BrandColors.dim)
                Text(display.headline).font(.headline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                if display.isAboveExpected {
                    Text(C.aboveExpected).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.ready)
                }
            }
        }
    }

    @ViewBuilder
    private func scoreLanes(_ report: WeeklyReport, display: WeekScoreDisplay?) -> some View {
        DSLaneGroup(title: G.weekScoreLabel) {
            if let display {
                DSLane(title: G.execution, value: display.score.execution.map(String.init) ?? G.missing)
                DSLane(title: G.volume, value: G.percent(display.score.volumePercent))
                DSLane(title: G.strength, value: G.strengthCount(display.score))
                DSLane(title: G.sleep, value: G.sleepAverage(display.score.sleepSeconds))
                if display.bars.count > 1 {
                    DSLane(title: WeeklyReportText.scoreBarsTitle(display.bars), detail: WeeklyReportText.scoreBarsLegend(display.bars)) {
                        WeekScoreBars(bars: display.bars)
                    }
                }
            }
            if let count = report.runCount {
                DSLane(title: C.runsTitle, value: String(format: C.countFormat, count.done, count.planned))
            } else {
                DSLane(title: C.runsTitle, value: "\(report.runs)")
            }
            if let quality = report.quality {
                let full = quality.done == quality.planned
                DSLane(
                    title: C.qualityTitle,
                    value: String(format: C.stateValueFormat, full ? C.goodSymbol : C.attentionSymbol, String(format: C.countShortFormat, quality.done, quality.planned)),
                    color: full ? BrandColors.ready : BrandColors.attentionText
                )
            }
            if let long = report.long {
                let full = long.doneKm >= long.plannedKm * C.completeShare
                DSLane(
                    title: C.longTitle,
                    value: String(format: C.stateValueFormat, full ? C.goodSymbol : C.attentionSymbol, String(format: C.longFormat, TodayText.decimal(long.doneKm, fractionDigits: 1), TodayText.decimal(long.plannedKm, fractionDigits: 0))),
                    color: full ? BrandColors.ready : BrandColors.attentionText
                )
            }
            if let best = report.bestCard {
                DSLane(title: C.bestTitle + C.laneSeparator + best.title, detail: best.detail, value: "\(best.score)", color: ScoreBadge.textColor(for: best.score))
            }
            if let race = report.race {
                DSLane(title: C.raceTitle + C.laneSeparator + race.name, detail: race.prediction.map { String(format: C.racePredictionFormat, $0) }, value: String(format: C.raceDaysFormat, race.days))
            }
        }
    }
}
