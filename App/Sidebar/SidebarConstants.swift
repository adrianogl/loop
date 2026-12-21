import Foundation
import Insights

enum SidebarConstants {
    static let wordmarkSize: CGFloat = 24
    static let cornerWordmarkSize: CGFloat = 22
    static let cornerHeight: CGFloat = 44
    static let cornerTop: CGFloat = 10
    static let planTitle = "Plano"
    static let weekTitle = "Esta semana"
    static let shortcuts = [
        SidebarShortcut(title: "Semana", systemImage: "calendar.day.timeline.left", url: "loop://treinador"),
        SidebarShortcut(title: "Força", systemImage: "dumbbell", url: DeepLinkConstants.trainerStrength),
        SidebarShortcut(title: "Percursos", systemImage: "map", url: DeepLinkConstants.moreCourses),
    ]
    static let progressHeight: CGFloat = 6
    static let doneKinds: Set<TrainerDayStatus> = [.done, .partial, .offTarget]
}
