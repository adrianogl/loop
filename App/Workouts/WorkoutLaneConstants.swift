import CoreGraphics

enum WorkoutLaneConstants {
    static let spacing: CGFloat = 12
    static let lineSpacing: CGFloat = 2
    static let chipSpacing: CGFloat = 6
    static let horizontalPadding: CGFloat = 2
    static let minHeight: CGFloat = 52
    static let dayWidth: CGFloat = 30
    static let scoreSize: CGFloat = 24
    static let chatSymbol = "sparkles"
    static let space = " "
    static let comma = ", "
    static let period = "."
    static let kilometerSuffix = " km"
    static let emptyTitle = "Nenhum treino ainda."
    static let emptyText = "Eles aparecem aqui depois da sincronização com o Garmin."
    static let filterEmptyTitle = "Nenhum treino desse tipo."
    static let filterEmptyText = "Troque o filtro para ver os outros."
    static let weekFormat = "%@ km nesta semana."
    static let oneRun = "1 corrida"
    static let runsFormat = "%d corridas"
    static let lastWithScoreFormat = ", a última com nota %d."
    static let lastFormat = "Último treino: %@."
    static let lastScoreFormat = "Nota %d."
    static let monthFormat = "%@: %@ km em %@."
    static let monthEmptyFormat = "%@ sem corrida."
    static let oneWorkout = "1 treino"
    static let workoutsFormat = "%d treinos"
    static let oneStrength = "E 1 sessão de força."
    static let strengthFormat = "E %d sessões de força."
    static let showFilter = "Mostrar"
}
