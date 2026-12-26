import GarminAPI
import Insights
import SwiftUI

struct StrengthSetTile: Identifiable, Equatable {
    let id: Int
    let value: String
    let load: String
    let fit: StrengthSetFit?
    let label: String
}

struct StrengthPageRow: Identifiable, Equatable {
    let id: String
    let number: Int
    let name: String
    let captions: [String]
    let dose: String
    let load: String?
    let tiles: [StrengthSetTile]
    var emptySets: String?
    let detail: ExerciseDetailInput
}

struct StrengthPageGroup: Identifiable, Equatable {
    let id: String
    var header: String?
    let rows: [StrengthPageRow]
}

struct StrengthNextRow: Identifiable, Equatable {
    let id: String
    let name: String
    let value: String
    let label: String
}

struct StrengthPageHeading: Equatable {
    let title: String
    var subtitle: String?
    let origin: String
}

struct StrengthPlannedContent {
    let heading: StrengthPageHeading
    let compactNumbers: [DSStatItem]
    let wideNumbers: [DSStatItem]
    let groups: [StrengthPageGroup]
    let muscles: StrengthMuscleOverview
}

struct StrengthDoneInput {
    let session: StrengthSession
    let workout: StrengthWorkout?
    let state: StrengthSetsState
    var bodyweightKeys: Set<String> = []
    var previousBest: [String: Double] = [:]
    var showsNext = true
}

struct StrengthDoneContent {
    let heading: StrengthPageHeading
    let numbers: [DSStatItem]
    let compactColumns: Int
    let topics: [SummaryTopic]
    let exercisesTitle: String
    let exercisesNote: String?
    let showsFitLegend: Bool
    let groups: [StrengthPageGroup]
    let nextTitle: String
    let next: [StrengthNextRow]
    let muscles: StrengthMuscleOverview?
}

struct StrengthCorrection: Identifiable {
    var id: String { exercise.id }
    let exercise: LiveStrengthExercise
    let sets: [LiveStrengthSetResult]
    let index: Int
}

struct StrengthColumnsLayout: Layout {
    private typealias C = StrengthPageConstants

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? C.wideWidth
        let heights = zip(subviews, widths(width)).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(bounds.width)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: nil))
            x += width + C.columnSpacing
        }
    }

    private func widths(_ total: CGFloat) -> [CGFloat] {
        let available = max(total - C.columnSpacing, 0)
        return [available * C.leadingShare, available * (1 - C.leadingShare)]
    }
}
