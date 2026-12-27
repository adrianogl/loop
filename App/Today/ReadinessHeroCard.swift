import Metrics
import SwiftUI

struct ReadinessHeroCard: View {
    let model: TodayModel
    var overload: OverloadAlert?
    var recovery: RecoveryEstimate?
    var legDay: StrengthLegDay?
    var titleTellsReadiness = false
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(AppModel.self) private var app

    private typealias C = TodayConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSExplainedTitle(ExplanationConstants.readinessTitle, items: ExplanationConstants.readiness)
            if model.readinessStage == .final, app.watchKind == .appleWatch, model.summary.readiness != nil, model.summary.readinessRaw[.hrv] == nil {
                DSStatusLine(tone: nil, title: C.appleBaselineTitle, text: C.appleBaselineText)
            }
            switch model.readinessStage {
            case .waiting, .missingNight: waitingContent
            case .preview: previewContent
            case .final: finalContent
            case .unavailable: unavailableContent
            }
            if let overload {
                ReadinessOverloadLine(alert: overload)
            }
            VStack(alignment: .leading, spacing: 0) {
                factors
                NavigationLink(value: TodayRoute.readiness) { recoveryLink }
                    .buttonStyle(.cardLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ovalWidth: Double {
        sizeClass == .regular ? DSTrackOvalConstants.heroWidth : DSTrackOvalConstants.compactWidth
    }

    private var recoveryLink: some View {
        HStack(spacing: DSSpacing.s2) {
            Text(recovery.map { RecoveryText.heroLine($0) } ?? C.readinessLink)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            CardLinkChevron()
        }
        .frame(minHeight: C.recoveryLinkHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var factors: some View {
        switch model.readinessStage {
        case .waiting, .missingNight:
            ReadinessFactorColumns(rows: model.waitingRows)
            if let line = model.yesterdayLine {
                DSLane(title: line, dimmed: true)
            }
        case .preview, .final:
            ReadinessFactorColumns(rows: model.factorRows)
            if model.readinessStage == .final, let legDay {
                DSLane(title: StrengthText.legFactorTitle, detail: StrengthText.legFactorDetail(legDay))
            }
        case .unavailable:
            EmptyView()
        }
    }

    @ViewBuilder
    private var waitingContent: some View {
        let missing = model.readinessStage == .missingNight
        heading(
            oval: DSTrackOval(state: .waiting, width: ovalWidth),
            title: missing ? C.readinessMissingNight : C.readinessWaitingTitle,
            titleColor: BrandColors.attentionText,
            note: missing ? C.readinessMissingNightNote : C.readinessWaitingNote
        )
        if let garmin = model.waitingGarminScore {
            footnote(String(format: C.garminWaitingFormat, garmin))
        }
        if let url = C.garminConnectURL {
            Link(destination: url) {
                Text(C.openGarminConnect).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
        }
    }

    @ViewBuilder
    private var previewContent: some View {
        if let breakdown = model.summary.readiness {
            HStack(alignment: .center, spacing: DSSpacing.s4) {
                DSTrackOval(state: .preview(breakdown.score), width: ovalWidth)
                    .introLandingOval()
                VStack(alignment: .leading, spacing: DSSpacing.tight) {
                    DSTrackOvalPreviewBadge()
                    Text(ReadinessStageText.previewTitle(model.readinessPending))
                        .font(.headline)
                        .foregroundStyle(BrandColors.text)
                    Text(ReadinessStageText.previewNote(model.readinessPending, bodyBatteryMissing: model.summary.supporting.bodyBattery == nil))
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            footnote(ReadinessStageText.previewFoot(model.readinessPending))
        }
    }

    @ViewBuilder
    private var finalContent: some View {
        if let breakdown = model.summary.readiness {
            let sentence = [model.readinessReason, legDay.map(StrengthText.legSentence)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
            heading(
                oval: DSTrackOval(state: .score(breakdown.score), width: ovalWidth),
                title: titleTellsReadiness ? nil : model.summary.verdict.flatMap { C.verdictPhrases[$0] },
                note: sentence
            )
            if let change = model.previewChange {
                footnote(change)
            }
        }
    }

    @ViewBuilder
    private var unavailableContent: some View {
        if let score = model.fallbackScore {
            heading(
                oval: DSTrackOval(state: .score(score), width: ovalWidth),
                title: titleTellsReadiness ? nil : C.verdictPhrases[readinessVerdict(score: score)],
                note: C.garminReadinessNote
            )
        } else {
            Text(C.readinessEmpty)
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
        }
    }

    private func heading(oval: DSTrackOval, title: String?, titleColor: Color = BrandColors.text, note: String) -> some View {
        HStack(alignment: .center, spacing: DSSpacing.s4) {
            oval.introLandingOval()
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                if let title {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(titleColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !note.isEmpty {
                    Text(note)
                        .font(title == nil ? .callout : .subheadline)
                        .foregroundStyle(title == nil ? BrandColors.text : BrandColors.dim)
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

private struct ReadinessOverloadLine: View {
    let alert: OverloadAlert

    var body: some View {
        let detail = OverloadText.flaggedLine(alert)
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(String(format: TodayConstants.warningLineFormat, OverloadText.headline(alert)))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.attentionText)
            Text(detail.isEmpty ? OverloadConstants.advice : detail + " " + OverloadConstants.advice)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
