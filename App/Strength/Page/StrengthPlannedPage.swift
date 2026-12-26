import SwiftUI

struct StrengthPlannedPage<Notices: View, Actions: View>: View {
    let content: StrengthPlannedContent
    let isWide: Bool
    let onOpen: (StrengthPageRow) -> Void
    var onSwap: ((StrengthPageRow) -> Void)?
    @ViewBuilder let notices: Notices
    @ViewBuilder let actions: Actions

    var body: some View {
        let numbers = isWide ? content.wideNumbers : content.compactNumbers
        StrengthPageHeader(heading: content.heading)
        DSStatGrid(items: numbers, columns: numbers.count).dsRuled()
        if isWide {
            StrengthColumnsLayout {
                exercises
                VStack(alignment: .leading, spacing: DSSpacing.s6) {
                    notices
                    StrengthMusclesOverviewSection(muscles: content.muscles)
                    actions
                }
            }
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.s6) {
                notices
                exercises
                actions
                StrengthMusclesOverviewSection(muscles: content.muscles)
            }
        }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !content.groups.isEmpty {
                StrengthExercisesSection(title: StrengthPageText.exercisesTitle, groups: content.groups, onOpen: onOpen, onSwap: onSwap)
            }
        }
    }
}

extension StrengthPlannedPage where Notices == EmptyView, Actions == EmptyView {
    init(content: StrengthPlannedContent, isWide: Bool, onOpen: @escaping (StrengthPageRow) -> Void) {
        self.init(content: content, isWide: isWide, onOpen: onOpen, notices: { EmptyView() }, actions: { EmptyView() })
    }
}
