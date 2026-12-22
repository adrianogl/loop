import Foundation
import Insights

enum SidebarConstants {
    static let panelWidth: CGFloat = 308
    static let panelInset: CGFloat = 12
    static let panelPadding: CGFloat = 14
    static let panelRadius = DSRadius.card
    static let rowRadius = DSRadius.card - panelPadding
    static let rowHeight: CGFloat = 44
    static let rowSpacing: CGFloat = 2
    static let rowPadding: CGFloat = 12
    static let rowIconWidth: CGFloat = 24
    static let groupSpacing: CGFloat = 20
    static let cardOpacity = 0.7
    static let sectionTitleBottom: CGFloat = 6
    static let scrimOpacity = 0.15
    static let closeDragDistance: CGFloat = 40
    static let pushMinWidth: CGFloat = 1000
    static let iconSize: CGFloat = 32
    static let logoSpacing: CGFloat = 10
    static let wordmarkSize: CGFloat = 24
    static let toggleSize: CGFloat = 44
    static let toggleImage = "sidebar.left"
    static let toggleShortcut: Character = "s"
    static let cornerWordmarkSize: CGFloat = 22
    static let cornerHeight: CGFloat = 44
    static let cornerTop: CGFloat = 10
    static let planTitle = "Plano"
    static let weekTitle = "Esta semana"
    static let panelLabel = "Barra lateral"
    static let showPanel = "Mostrar barra lateral"
    static let hidePanel = "Ocultar barra lateral"
    static let openKey = "sidebarOpen"
    static let shortcuts = [
        SidebarShortcut(title: "Semana", systemImage: "calendar.day.timeline.left", url: "loop://treinador"),
        SidebarShortcut(title: "Força", systemImage: "dumbbell", url: DeepLinkConstants.trainerStrength),
        SidebarShortcut(title: "Percursos", systemImage: "map", url: DeepLinkConstants.moreCourses),
    ]
    static let sections: [AppSection] = [.today, .workouts, .evolution, .races]
    static let progressHeight: CGFloat = 6
    static let doneKinds: Set<TrainerDayStatus> = [.done, .partial, .offTarget]
}
