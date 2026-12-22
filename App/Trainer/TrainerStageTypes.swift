import Insights
import LoopCore
import Metrics

struct TrainerStageRow: Identifiable, Equatable {
    let id: Int
    let kind: TrainerStepKind
    var title: String
    var detail: String?
    var value: String?
    var valueDetail: String?
    var zone: Int?
    var course: CourseSegmentKind?
    var isHeader = false
    var isNested = false
    var isTurn = false
}
