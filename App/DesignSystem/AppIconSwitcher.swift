import UIKit

@MainActor
enum AppIconSwitcher {
    static func iconName(for style: AppIconStyle) -> String? {
        switch style {
        case .system: nil
        case .light: AppIconConstants.lightName
        case .dark: AppIconConstants.darkName
        }
    }

    static func apply(_ style: AppIconStyle) {
        let application = UIApplication.shared
        let wanted = iconName(for: style)
        guard application.supportsAlternateIcons, application.alternateIconName != wanted else { return }
        Task { try? await application.setAlternateIconName(wanted) }
    }
}
