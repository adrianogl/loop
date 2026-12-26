import SwiftUI

struct StrengthDonePage: View {
    let content: StrengthDoneContent
    let isWide: Bool
    let onOpen: (StrengthPageRow) -> Void
    var onCorrect: ((StrengthPageRow, Int) -> Void)?

    var body: some View {
        StrengthPageHeader(heading: content.heading)
        if !content.numbers.isEmpty {
            DSStatGrid(items: content.numbers, columns: isWide ? max(content.numbers.count, DSStatConstants.gridColumns) : content.compactColumns).dsRuled()
        }
        if isWide {
            StrengthColumnsLayout {
                exercises
                VStack(alignment: .leading, spacing: DSSpacing.s6) {
                    topics
                    next
                    muscles
                }
            }
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.s6) {
                topics
                exercises
                next
                muscles
            }
        }
    }

    @ViewBuilder private var topics: some View {
        if !content.topics.isEmpty { StrengthTopicsSection(topics: content.topics) }
    }

    @ViewBuilder private var next: some View {
        if !content.next.isEmpty { StrengthNextSection(title: content.nextTitle, rows: content.next) }
    }

    @ViewBuilder private var muscles: some View {
        if let muscles = content.muscles { StrengthMusclesOverviewSection(muscles: muscles) }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !content.groups.isEmpty {
                StrengthExercisesSection(
                    title: content.exercisesTitle, groups: content.groups, note: content.exercisesNote, showsFitLegend: content.showsFitLegend, onOpen: onOpen,
                    onCorrect: onCorrect
                )
            }
        }
    }
}
