import SwiftUI
import UIKit

struct HorizontalDragGesture: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> HorizontalDragCoordinator {
        HorizontalDragCoordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onMove(context.converter.localLocation)
        default: break
        }
    }
}

final class HorizontalDragCoordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
        return Self.isHorizontal(pan.velocity(in: pan.view))
    }

    static func isHorizontal(_ velocity: CGPoint) -> Bool {
        abs(velocity.x) > abs(velocity.y)
    }
}
