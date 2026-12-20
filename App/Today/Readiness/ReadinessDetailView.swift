import LoopCore
import Metrics
import SwiftUI

struct ReadinessDetailView: View {
    let model: TodayModel
    var recovery: RecoveryEstimate?
    @State private var showsFullExplanation = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    private typealias C = TodayConstants

    var body: some View {
        ScrollView { content }
            .background(BrandBackground())
            .navigationTitle(C.detailTitle)
            .navigationBarTitleDisplayMode(.inline)
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(TodayText.readinessDate(scoreDay))
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .padding(.bottom, DSSpacing.s2)
            if let overload = model.overload {
                OverloadCard(alert: overload).padding(.bottom, DSSpacing.s5)
            }
            scoreHeader
            factors
            if let history = model.summary.readinessHistory,
               history.compactMap(\.score).count >= ReadinessHistoryConstants.minimumScores {
                section(ReadinessHistoryConstants.title)
                ReadinessHistoryChart(history: history)
            }
            if let recovery {
                section(C.detailRecoveryTitle)
                RecoveryCard(estimate: recovery)
            }
            section(C.detailExplanationTitle)
            explanation
        }
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, DSSpacing.s2)
        .padding(.bottom, 32)
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop + DSSpacing.s1)
            .padding(.bottom, DSSpacing.sectionBottom)
    }

    private var scoreDay: Day {
        model.summary.readinessFromYesterday ? model.today.adding(days: -1) : model.today
    }

    private var isPreview: Bool { model.readinessStage == .preview }

    private var ovalWidth: Double {
        sizeClass == .regular ? DSTrackOvalConstants.heroWidth + DSTrackOvalConstants.compactWidth / 2 : DSTrackOvalConstants.heroWidth
    }

    @ViewBuilder
    private var scoreHeader: some View {
        let score = model.summary.readiness?.score ?? model.fallbackScore
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let score {
                HStack(alignment: .center, spacing: DSSpacing.s4) {
                    DSTrackOval(state: isPreview ? .preview(score) : .score(score), width: ovalWidth)
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        if isPreview {
                            DSTrackOvalPreviewBadge()
                        } else {
                            Text(C.verdictPhrases[model.summary.verdict ?? readinessVerdict(score: score)] ?? "")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(BrandColors.text)
                        }
                        ForEach(supportLines, id: \.self) { line in
                            Text(line).font(.subheadline).foregroundStyle(BrandColors.dim)
                        }
                    }
                }
                headline
                if !isPreview { ReadinessRuler(score: score, showsLabels: true) }
            } else {
                Text(C.readinessEmpty)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var headline: some View {
        if model.summary.readiness == nil {
            DSAnswerHeadline(primary: C.garminReadinessNote, size: DSAnswerHeadlineConstants.detailSize)
        } else if isPreview {
            DSAnswerHeadline(
                primary: ReadinessStageText.previewTitle(model.readinessPending) + ".",
                secondary: ReadinessStageText.previewNote(model.readinessPending, bodyBatteryMissing: model.summary.supporting.bodyBattery == nil),
                size: DSAnswerHeadlineConstants.detailSize
            )
        } else if let reason = model.readinessReason, !reason.isEmpty {
            DSAnswerHeadline(primary: reason, size: DSAnswerHeadlineConstants.detailSize)
        }
    }

    private var supportLines: [String] {
        [
            model.readinessWeekAverage.map { "\(C.detailWeekLabel) \($0)" },
            model.readinessNormal.map { "\(C.detailNormalLabel) \($0)" },
        ].compactMap { $0 }
    }

    @ViewBuilder
    private var factors: some View {
        let rows = model.factorRows
        if !rows.isEmpty {
            section(C.detailFactorsGroup)
            DSLaneGroup {
                ReadinessFactorLanes(rows: rows, showsDetail: true)
                if let stress = model.readinessDay.stress {
                    DSLane(title: C.stressLane, value: "\(stress)", color: BrandColors.dim, dimmed: true)
                }
            }
            if isPreview {
                Text(C.previewRulerNote).font(.caption).foregroundStyle(BrandColors.dim).padding(.top, DSSpacing.s2)
            }
        }
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(C.detailExplanationSummary)
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            if showsFullExplanation {
                Text(C.detailExplanation)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                withAnimation(.snappy) { showsFullExplanation.toggle() }
            } label: {
                HStack(spacing: DSSpacing.s1) {
                    Text(showsFullExplanation ? C.detailExplanationCollapse : C.detailExplanationExpand)
                    Image(systemName: C.detailExpandSymbol)
                        .font(.caption.weight(.semibold))
                        .rotationEffect(.degrees(showsFullExplanation ? C.detailExpandRotation : 0))
                }
            }
            .buttonStyle(.ds(.text))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
