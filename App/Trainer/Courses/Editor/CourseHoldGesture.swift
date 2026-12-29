import SwiftUI
import UIKit

struct CourseHoldGesture: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let onHold: (CGPoint) -> Void
    let onDrag: (CGPoint) -> Void
    let onEnd: (Bool) -> Void

    final class Coordinator {
        var start: CGPoint?
        var isDragging = false
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = CourseEditorConstants.holdSeconds
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        if recognizer.isEnabled != isEnabled { recognizer.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let location = context.converter.localLocation
        let coordinator = context.coordinator
        switch recognizer.state {
        case .began:
            coordinator.start = location
            coordinator.isDragging = false
            onHold(location)
        case .changed:
            guard let start = coordinator.start else { return }
            if hypot(location.x - start.x, location.y - start.y) >= CourseEditorConstants.dragStart { coordinator.isDragging = true }
            if coordinator.isDragging { onDrag(location) }
        case .ended: onEnd(true)
        case .cancelled, .failed: onEnd(false)
        default: break
        }
    }
}
