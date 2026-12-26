import SwiftUI

extension EnvironmentValues {
    @Entry var isInWeekSplit = false
}

struct TrainerHeaderActionsKey: PreferenceKey {
    static var defaultValue: TrainerHeaderActions? { nil }

    static func reduce(value: inout TrainerHeaderActions?, nextValue: () -> TrainerHeaderActions?) {
        value = value ?? nextValue()
    }
}

struct TrainerHidesNavigationBarKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

struct TrainerHeaderActionsModifier<Actions: View>: ViewModifier {
    let id: AnyHashable
    let isVisible: Bool
    @ViewBuilder let actions: Actions
    @Environment(\.isInWeekSplit) private var isInWeekSplit

    func body(content: Content) -> some View {
        content
            .toolbar {
                if isVisible && !isInWeekSplit { ToolbarItem(placement: .topBarTrailing) { actions } }
            }
            .preference(key: TrainerHeaderActionsKey.self, value: isInWeekSplit ? headerActions : nil)
    }

    private var headerActions: TrainerHeaderActions {
        isVisible ? TrainerHeaderActions(id: id, view: AnyView(actions)) : TrainerHeaderActions(id: nil, view: AnyView(EmptyView()))
    }
}

extension View {
    func trainerHeaderActions(id: some Hashable, isVisible: Bool, @ViewBuilder actions: () -> some View) -> some View {
        modifier(TrainerHeaderActionsModifier(id: AnyHashable(id), isVisible: isVisible, actions: actions))
    }
}
