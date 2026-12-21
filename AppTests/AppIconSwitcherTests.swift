import Foundation
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct AppIconSwitcherTests {
    @Test func iconNamePerStyle() {
        #expect(AppIconSwitcher.iconName(for: .system) == nil)
        #expect(AppIconSwitcher.iconName(for: .light) == "AppIconPistaLight")
        #expect(AppIconSwitcher.iconName(for: .dark) == "AppIconPistaDark")
    }

    @Test func storedStyleFallsBackToSystem() {
        #expect(AppIconStyle.stored("dark") == .dark)
        #expect(AppIconStyle.stored("x") == .system)
    }

    @Test func everyIconAndPreviewIsInTheBundle() throws {
        let alternates = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])["CFBundleAlternateIcons"] as? [String: Any]
        for style in AppIconStyle.allCases {
            if let name = AppIconSwitcher.iconName(for: style) {
                #expect(alternates?[name] != nil, "\(name)")
            }
        }
        #expect(alternates?.count == 2)
        #expect(UIImage(named: AppIconConstants.lightPreview) != nil)
        #expect(UIImage(named: AppIconConstants.darkPreview) != nil)
    }

    @Test func iconPickerRenders() throws {
        let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
        for scheme in [ColorScheme.light, .dark] {
            let content = AppIconStylePicker(selection: .constant(AppIconStyle.system.rawValue))
                .padding(16)
                .frame(width: 390)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            if let output, let data = image.pngData() {
                try data.write(to: output.appending(path: "icon-picker-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
    }
}
