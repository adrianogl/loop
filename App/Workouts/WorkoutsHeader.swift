import SwiftUI

struct WorkoutsHeader: View {
    let showsMonth: Bool
    let onToggleMonth: () -> Void

    var body: some View {
        DSScreenHeader(title: WorkoutConstants.listTitle) {
            SyncStatusPill()
        } trailing: {
            Button(action: onToggleMonth) {
                Image(systemName: showsMonth ? WorkoutCalendarConstants.weekSymbol : WorkoutCalendarConstants.monthSymbol)
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityLabel(showsMonth ? WorkoutCalendarConstants.showWeek : WorkoutCalendarConstants.showMonth)
            .buttonStyle(.bordered)
            .tint(BrandColors.accent)
            .controlSize(.small)
        }
    }
}
