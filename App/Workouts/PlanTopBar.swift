import Insights
import SwiftUI

struct PlanTopBar: View {
    let screen: WorkoutsScreen
    let onSelect: (WorkoutsScreen) -> Void
    let onRoute: (TrainerRoute) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass

    @Environment(\.sidebarPanelShown) private var sidebarPanelShown

    private typealias C = PlanTopBarConstants
    private var clearsCorners: Bool { sidebarPanelShown || UIDevice.current.userInterfaceIdiom == .phone }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if sizeClass == .regular {
                if clearsCorners { Color.clear.frame(height: C.tapSize) }
                HStack(spacing: DSSpacing.s1) {
                    modes
                    PlanMoreMenu(onRoute: onRoute)
                }
            } else {
                HStack(spacing: DSSpacing.s1) {
                    TabWordmark().padding(.leading, C.wordmarkLeading)
                    Spacer(minLength: 0)
                    NoticeBellButton()
                    PlanMoreMenu(onRoute: onRoute)
                }
                modes
            }
        }
        .padding(.top, sizeClass == .regular ? 0 : C.compactTop)
        .padding(.bottom, DSSpacing.s2)
    }

    private var modes: some View {
        DSSegmentBar(options: C.modes, selection: Binding(get: { screen }, set: onSelect))
    }
}

struct PlanMoreMenu: View {
    let onRoute: (TrainerRoute) -> Void
    @Environment(AppModel.self) private var app
    @State private var sheet: TrainerPlanSheet?

    private typealias C = PlanTopBarConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        Menu {
            if model.plan != nil {
                if !model.cycleEnded {
                    item(C.adjust, nil) { sheet = .adjust(TrainerAdjustEntry()) }
                }
                item(C.settings, nil) { onRoute(.planSettings) }
                item(C.send, nil) { sheet = .send }
                item(C.history, nil) { onRoute(.history) }
                Section {
                    item(C.newPlan, nil) { sheet = .newPlan }
                }
            } else {
                item(C.createPlan, nil) { sheet = .newPlan }
                links
                item(C.send, nil) { sheet = .send }
                previousCycles
            }
        } label: {
            Image(systemName: C.menuSymbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(BrandColors.text)
                .frame(width: C.tapSize, height: C.tapSize)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(C.menuLabel)
        .dsModal(item: $sheet) { TrainerPlanSheetContent(sheet: $0) }
    }

    @ViewBuilder
    private var links: some View {
        let entries = PlanMenuModel.links(
            strengthPlan: model.strengthPlan, strengthEnded: model.isStrengthPlanEnded,
            strengthSessions: model.strengthSessions, courses: model.courseLibrary
        )
        ForEach(entries, id: \.title) { link in
            item(link.title, link.subtitle) { onRoute(link.route) }
        }
    }

    @ViewBuilder
    private var previousCycles: some View {
        if let link = PlanMenuModel.previousCycles(model.cycleSummaries.count) {
            item(link.title, link.subtitle) { onRoute(link.route) }
        }
    }

    private func item(_ title: String, _ subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
            if let subtitle { Text(subtitle) }
        }
    }
}
