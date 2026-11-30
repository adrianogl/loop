import SwiftUI

struct WorkoutsHeader: View {
    let showsMonth: Bool
    let onToggleMonth: () -> Void
    let onPlan: () -> Void

    var body: some View {
        DSScreenHeader(title: WorkoutConstants.listTitle) {
            SyncStatusPill()
        } trailing: {
            HStack(spacing: DSSpacing.s2) {
                Button(action: onToggleMonth) {
                    Image(systemName: showsMonth ? WorkoutCalendarConstants.weekSymbol : WorkoutCalendarConstants.monthSymbol)
                        .font(.subheadline.weight(.semibold))
                }
                .accessibilityLabel(showsMonth ? WorkoutCalendarConstants.showWeek : WorkoutCalendarConstants.showMonth)
                Button(action: onPlan) {
                    Label(WorkoutCalendarConstants.planButton, systemImage: "list.bullet.clipboard")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .buttonStyle(.bordered)
            .tint(BrandColors.accent)
            .controlSize(.small)
        }
    }
}
