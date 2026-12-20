import SwiftUI
import UserNotifications

@main
struct LoopApp: App {
    @State private var session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppConstants.appearanceDefaultsKey) private var appearance = AppearanceOption.system.rawValue
    @AppStorage(AccentThemeConstants.defaultsKey) private var accentTheme = AccentTheme.pista.rawValue
    @AppStorage(AppIconConstants.defaultsKey) private var iconStyle = AppIconStyle.system.rawValue

    init() {
        let reference = AppSessionReference()
        BackgroundSync.register { reference.session?.model }
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        let session = AppSession.live()
        reference.session = session
        _session = State(initialValue: session)
        WatchLink.shared.start()
        UITabBarItem.appearance().badgeColor = UIColor(BrandColors.attention)
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: BrandFonts.navigationLargeTitle]
    }

    var body: some Scene {
        WindowGroup {
            SessionRootView(session: session)
                .preferredColorScheme(AppearanceOption(rawValue: appearance)?.colorScheme)
                .environment(\.accentTheme, AccentTheme.stored(accentTheme))
                .task { AppIconSwitcher.apply(AccentTheme.stored(accentTheme), style: AppIconStyle.stored(iconStyle)) }
                .tint(BrandColors.accent)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                session.model?.activate()
                StrengthLiveModel.shared.appBecameActive()
            case .background:
                session.model?.enteredBackground()
            default:
                break
            }
        }
    }
}
