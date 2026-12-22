import SwiftUI
import UIKit

struct WorkoutCalendarDragGesture: UIGestureRecognizerRepresentable {
    let onBegin: (CGPoint) -> Void
    let onMove: (CGPoint) -> Void
    let onEnd: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> WorkoutCalendarDragCoordinator {
        WorkoutCalendarDragCoordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = WorkoutCalendarConstants.pressDuration
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.localLocation
        switch recognizer.state {
        case .began: onBegin(point)
        case .changed: onMove(point)
        case .ended, .cancelled, .failed: onEnd()
        default: break
        }
    }
}

final class WorkoutCalendarDragCoordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        !(other is UIPanGestureRecognizer)
    }
}
