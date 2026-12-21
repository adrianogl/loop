import EventKit
import SwiftUI
import UIKit

struct WatchCalendarRow: View {
    private typealias C = WatchCalendarConstants
    @State private var status = WatchCalendar.status

    var body: some View {
        switch status {
        case .fullAccess:
            DSLane(title: C.rowTitle) { DSStateBadge(tone: .good, text: C.badgeOn) }
        case .notDetermined:
            Button {
                Task {
                    _ = await WatchCalendar.requestAccess()
                    status = WatchCalendar.status
                }
            } label: {
                DSLane(title: C.rowTitle, detail: C.rowEnable, showsChevron: true) { DSStateBadge(tone: .neutral, text: C.badgeOff) }
            }
            .buttonStyle(.plain)
        default:
            Button {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            } label: {
                DSLane(title: C.rowTitle, detail: C.rowDenied, showsChevron: true) { DSStateBadge(tone: .attention, text: C.badgeDenied) }
            }
            .buttonStyle(.plain)
        }
    }
}
