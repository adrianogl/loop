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
            .navigationBarTitleDisplayMode(.inline)
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            section(C.detailScoreTitle)
            scoreCard
            if let overload = model.overload {
                OverloadCard(alert: overload).padding(.top, DSSpacing.s4)
            }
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
        .padding(.bottom, 32)
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop)
            .padding(.bottom, DSSpacing.sectionBottom)
    }

    private var scoreDay: Day {
        model.summary.readinessFromYesterday ? model.today.adding(days: -1) : model.today
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(TodayText.readinessDate(scoreDay))
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
            Text(C.detailTitle)
                .font(.title2.bold())
                .foregroundStyle(BrandColors.text)
            if !stats.isEmpty {
                DSStatGrid(items: stats).padding(.top, 12)
            }
        }
    }

    private var stats: [DSStatItem] {
        [
            (model.summary.readinessRaw[.hrv]?.today.map { "\(Int($0.rounded()))" }, C.detailHRVLabel),
            (model.readinessDay.sleepSeconds.map(TodayText.sleepDuration), C.detailSleepLabel),
            (model.readinessNormal.map { "\($0)" }, C.detailNormalLabel),
            (model.readinessWeekAverage.map { "\($0)" }, C.detailWeekLabel),
        ].compactMap { value, caption in value.map { DSStatItem(value: $0, caption: caption) } }
    }

    private var isPreview: Bool { model.readinessStage == .preview }

    @ViewBuilder
    private var scoreCard: some View {
        let score = model.summary.readiness?.score ?? model.fallbackScore
        VStack(alignment: .leading, spacing: 14) {
            if let score {
                HStack(alignment: .center, spacing: 18) {
                    DSScoreGauge(score: score, size: sizeClass == .regular ? C.heroGaugeSize : C.compactGaugeSize, provisional: isPreview)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(isPreview ? ReadinessStageText.previewTitle(model.readinessPending) : C.verdictPhrases[model.summary.verdict ?? readinessVerdict(score: score)] ?? "")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(BrandColors.text)
                        if model.summary.readiness == nil {
                            Text(C.garminReadinessNote)
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.dim)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if isPreview {
                            Text(ReadinessStageText.previewNote(model.readinessPending, bodyBatteryMissing: model.summary.supporting.bodyBattery == nil))
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.text.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let reason = model.readinessReason, !reason.isEmpty {
                            Text(reason)
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.text.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if !isPreview { ReadinessRuler(score: score, showsLabels: true) }
            } else {
                Text(C.readinessEmpty)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    @ViewBuilder
    private var factors: some View {
        let rows = model.factorRows
        if !rows.isEmpty {
            section(C.detailFactorsTitle)
            let scale = ReadinessFactorScale.of(rows)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider().overlay(BrandColors.line) }
                    ReadinessFactorDetail(row: row, scale: scale)
                }
                if let stress = model.readinessDay.stress {
                    Text(String(format: C.stressContextFormat, stress)).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .brandCard()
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
        .brandCard()
    }
}
