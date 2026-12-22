import SwiftUI
import UIKit

struct SidebarEdgeGesture: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let onOpen: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> SidebarEdgeCoordinator {
        SidebarEdgeCoordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIScreenEdgePanGestureRecognizer {
        let recognizer = UIScreenEdgePanGestureRecognizer()
        recognizer.edges = .left
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        if recognizer.state == .began { onOpen() }
    }
}

final class SidebarEdgeCoordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard let root = recognizer.view?.window?.rootViewController else { return false }
        return !Self.showsPushedPage(root)
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        other is UIPanGestureRecognizer
    }

    static func showsPushedPage(_ controller: UIViewController) -> Bool {
        if let navigation = controller as? UINavigationController, navigation.viewControllers.count > 1 { return true }
        if let tabs = controller as? UITabBarController {
            return tabs.selectedViewController.map(showsPushedPage) ?? false
        }
        return controller.children.contains(where: showsPushedPage)
    }
}
