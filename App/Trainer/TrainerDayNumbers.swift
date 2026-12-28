import Insights
import SwiftUI

struct TrainerDayNumbers: View {
    let difficulty: TrainerWorkoutDifficulty?
    let items: [DSStatItem]
    let isWide: Bool
    var loadZone: Int?
    var explanation: TrainerLoadExplanation?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = TrainerDayScreenConstants

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if let difficulty { TrainerPlannedLoad(difficulty: difficulty) }
                if let explanation { TrainerLoadExplanationText(explanation: explanation) }
                ForEach(items) { DSStatNumber(item: $0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .dsRuled()
        } else if isWide {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                ViewThatFits(in: .horizontal) {
                    wideRow
                    compactRows
                }
                if let explanation { TrainerLoadExplanationText(explanation: explanation) }
            }
        } else {
            compactRows
        }
    }

    private var wideRow: some View {
        HStack(alignment: .top, spacing: C.numbersSpacing) {
            if let difficulty {
                if let loadZone {
                    TrainerPlannedLoad(difficulty: difficulty, zone: loadZone).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    TrainerPlannedLoad(difficulty: difficulty).frame(width: C.wideLoadWidth, alignment: .leading)
                }
            }
            ForEach(items) { stat($0).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .dsRuled()
    }

    private var compactRows: some View {
        VStack(spacing: 0) {
            if let difficulty {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    TrainerPlannedLoad(difficulty: difficulty)
                    if !isWide, let explanation { TrainerLoadExplanationText(explanation: explanation) }
                }
                .dsRuled()
            }
            if !items.isEmpty { compactItems.dsRuled(top: difficulty == nil) }
        }
    }

    @ViewBuilder
    private var compactItems: some View {
        if items.count == C.singleRowItems {
            HStack(alignment: .top, spacing: DSSpacing.s2) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { Spacer(minLength: 0) }
                    stat(item)
                }
            }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DSSpacing.s3, alignment: .topLeading), count: C.pairColumns), alignment: .leading, spacing: DSSpacing.s3) {
                ForEach(items) { stat($0) }
            }
        }
    }

    private func stat(_ item: DSStatItem) -> some View {
        DSStatNumber(item: item).fixedSize()
    }
}
