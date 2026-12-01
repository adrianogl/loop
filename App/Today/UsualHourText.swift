import Foundation
import Insights
import Storage

enum UsualHourText {
    static func usualRuns(_ records: [ActivityRecord]) -> [UsualHourRun] {
        records.map { UsualHourRun(start: $0.start, meters: $0.distance ?? 0, seconds: $0.duration ?? 0) }
    }
}
