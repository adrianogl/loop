import Foundation
import Insights

enum WeeklyReportText {
    private typealias C = WeeklyReportConstants

    static func splitDecimal(_ value: Double) -> (whole: String, fraction: String) {
        let text = TodayText.decimal(value, fractionDigits: 1)
        guard let comma = text.lastIndex(of: ",") else { return (text, "") }
        return (String(text[..<comma]), String(text[comma...]))
    }

    static func volumeCaption(_ report: WeeklyReport) -> [String] {
        var lines: [String] = []
        if let planned = report.plannedKm {
            lines.append(String(format: C.volumeOfFormat, TodayText.decimal(planned, fractionDigits: 1)))
        } else {
            lines.append(C.volumeUnit)
        }
        if let count = report.runCount {
            lines.append(String(format: C.workoutsCountFormat, count.done, count.planned))
        } else if report.runs > 0 {
            lines.append(String(format: report.runs == 1 ? C.runsSingularFormat : C.runsPluralFormat, report.runs))
        }
        return lines
    }

    static func groupTitle(_ report: WeeklyReport, isClosed: Bool) -> String {
        String(format: C.groupTitleFormat, WeeklyReportBuilder.shortTitle(report.start), isClosed ? C.closedState : C.openState)
    }

    static func answer(display: WeekScoreDisplay?, report: WeeklyReport) -> String {
        let headline = display?.headline ?? report.headline
        guard let last = headline.last, !last.isPunctuation else { return headline }
        return String(format: C.answerFormat, headline)
    }

    static func scoreBarsTitle(_ bars: [PlanScoreBar]) -> String {
        String(format: WeekScoreBarsConstants.titleFormat, bars.count)
    }

    static func scoreBarsLegend(_ bars: [PlanScoreBar]) -> String? {
        bars.contains(where: \.isAboveExpected) ? WeekScoreBarsConstants.legend : nil
    }

    static func scoreBarsAccessibility(_ bars: [PlanScoreBar]) -> String {
        bars.map { bar in
            String(format: bar.isAboveExpected ? WeekScoreBarsConstants.accessibilityAboveFormat : WeekScoreBarsConstants.accessibilityItemFormat, bar.value)
        }
        .joined(separator: WeekScoreBarsConstants.accessibilityJoin)
    }
}
