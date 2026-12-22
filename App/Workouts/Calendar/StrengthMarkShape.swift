import SwiftUI

struct StrengthMarkShape: Shape {
    private typealias C = WorkoutCalendarConstants

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(C.strengthMarkBar)
        for plate in C.strengthMarkPlates {
            path.addRoundedRect(in: plate, cornerSize: CGSize(width: C.strengthMarkRadius, height: C.strengthMarkRadius))
        }
        let scale = CGAffineTransform(scaleX: rect.width / C.strengthMarkSize.width, y: rect.height / C.strengthMarkSize.height)
        return path.applying(scale.concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
}
