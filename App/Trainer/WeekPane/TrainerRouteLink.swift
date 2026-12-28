import SwiftUI

extension EnvironmentValues {
    @Entry var openTrainerRoute: TrainerRouteOpener?
}

struct TrainerRouteLink<Label: View>: View {
    let route: TrainerRoute
    @ViewBuilder let label: Label
    @Environment(\.openTrainerRoute) private var opener

    var body: some View {
        if let opener {
            Button { opener.open(route) } label: { label }.buttonStyle(.cardLink)
        } else {
            NavigationLink(value: route) { label }.buttonStyle(.cardLink)
        }
    }
}
