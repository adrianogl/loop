import LoopCore
import SwiftUI

struct UpNextAccessoryModifier: ViewModifier {
    let upNext: TrainerUpNext?
    let today: Day
    let open: (TrainerDayRow) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: upNext != nil) {
                if let upNext {
                    TrainerUpNextAccessory(upNext: upNext, today: today, open: open)
                }
            }
        } else {
            content
        }
    }
}
