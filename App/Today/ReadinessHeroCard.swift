import Metrics
import SwiftUI

struct ReadinessHeroCard: View {
    let model: TodayModel
    var overload: OverloadAlert?
    var recovery: RecoveryEstimate?
    var legDay: StrengthLegDay?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(AppModel.self) private var app

    private typealias C = TodayConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if model.readinessStage == .final, app.watchKind == .appleWatch, model.summary.readiness != nil, model.summary.readinessRaw[.hrv] == nil {
                DSNotice(tone: .info, title: C.appleBaselineTitle, text: C.appleBaselineText)
            }
            DSCardLabel(C.readinessTitle)
            switch model.readinessStage {
            case .waiting, .missingNight: waitingContent
            case .preview: previewContent
            case .final: finalContent
            case .unavailable: unavailableContent
            }
            if let stress = model.summary.supporting.stress {
                Text(String(format: C.stressContextFormat, stress))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
            }
            if let overload {
                ReadinessOverloadLine(alert: overload)
            }
            if let recovery {
                ReadinessRecoveryStrip(estimate: recovery)
            }
            Spacer(minLength: 0)
            NavigationLink(value: TodayRoute.readiness) { CardLinkFooter(title: CardLinkConstants.details) }
                .buttonStyle(.cardLink)
        }
        .brandCard(fillsHeight: true)
    }

    private var gaugeSize: Double {
        sizeClass == .regular ? C.heroGaugeSize : C.compactGaugeSize
    }

    @ViewBuilder
    private var waitingContent: some View {
        let missing = model.readinessStage == .missingNight
        heading(
            gauge: ScorePlaceholderGauge(size: gaugeSize),
            title: missing ? C.readinessMissingNight : C.readinessWaitingTitle,
            note: missing ? C.readinessMissingNightNote : C.readinessWaitingNote
        )
        ReadinessFactorList(rows: model.waitingRows)
        if let garmin = model.waitingGarminScore {
            footnote(String(format: C.garminWaitingFormat, garmin))
        }
        if let url = C.garminConnectURL {
            Link(C.openGarminConnect, destination: url)
                .buttonStyle(.ds(.secondary))
        }
        if let line = model.yesterdayLine {
            footnote(line)
        }
    }

    @ViewBuilder
    private var previewContent: some View {
        if let breakdown = model.summary.readiness {
            heading(
                gauge: DSScoreGauge(score: breakdown.score, size: gaugeSize, provisional: true),
                title: ReadinessStageText.previewTitle(model.readinessPending),
                note: ReadinessStageText.previewNote(model.readinessPending, bodyBatteryMissing: model.summary.supporting.bodyBattery == nil)
            )
            ReadinessFactorList(rows: model.factorRows)
            footnote(ReadinessStageText.previewFoot(model.readinessPending))
        }
    }

    @ViewBuilder
    private var finalContent: some View {
        if let breakdown = model.summary.readiness {
            let sentence = [model.readinessReason, legDay.map(StrengthText.legSentence)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
            heading(
                gauge: DSScoreGauge(score: breakdown.score, size: gaugeSize),
                title: model.summary.verdict.flatMap { C.verdictPhrases[$0] } ?? "",
                note: sentence
            )
            ReadinessFactorList(rows: model.factorRows)
            if let legDay { StrengthLegFactorRow(leg: legDay) }
            if let change = model.previewChange {
                footnote(change)
            }
        }
    }

    @ViewBuilder
    private var unavailableContent: some View {
        if let score = model.fallbackScore {
            HStack(alignment: .center, spacing: 18) {
                DSScoreGauge(score: score, size: gaugeSize)
                VStack(alignment: .leading, spacing: 6) {
                    Text(C.verdictPhrases[readinessVerdict(score: score)] ?? "")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                    Text(C.garminReadinessNote)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            Text(C.readinessEmpty)
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
        }
    }

    private func heading(gauge: some View, title: String, note: String) -> some View {
        HStack(alignment: .center, spacing: 18) {
            gauge
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                if !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.text.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(BrandColors.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}


private struct ReadinessFactorList: View {
    let rows: [ReadinessFactorRowData]

    var body: some View {
        let scale = ReadinessFactorScale.of(rows)
        VStack(spacing: 8) {
            ForEach(rows) { ReadinessFactorLine(row: $0, scale: scale) }
            if rows.contains(where: { $0.points != nil }) { ReadinessFactorAxis() }
        }
    }
}

private struct ReadinessOverloadLine: View {
    let alert: OverloadAlert

    var body: some View {
        let detail = OverloadText.flaggedLine(alert)
        DSNotice(tone: .attention, title: OverloadText.headline(alert), text: detail.isEmpty ? OverloadConstants.advice : detail + "\n" + OverloadConstants.advice)
    }
}

private struct ReadinessRecoveryStrip: View {
    let estimate: RecoveryEstimate

    private typealias C = RecoveryConstants

    var body: some View {
        let ready = estimate.remainingHours <= 0
        VStack(alignment: .leading, spacing: 6) {
            Divider().overlay(BrandColors.line)
            HStack(alignment: .firstTextBaseline) {
                if ready {
                    Text(C.readyNowLine).foregroundStyle(BrandColors.accent)
                } else {
                    Text(String(format: C.readyLineFormat, RecoveryText.dayHour(estimate.readyAt))).foregroundStyle(BrandColors.text)
                }
                Spacer()
                if !ready {
                    Text("\(String(format: C.hoursRemainingFormat, estimate.remainingHours)) \(C.hoursRemainingUnit)")
                        .foregroundStyle(BrandColors.dim)
                }
            }
            .font(.footnote.weight(.semibold))
            DSProgressBar(value: max(estimate.progress, 0.0001), color: ready ? BrandColors.readyFill : BrandColors.attention, height: C.stripHeight)
        }
        .accessibilityElement(children: .combine)
    }
}
