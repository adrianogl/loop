import SwiftUI

struct TrainerWeekStrengthBar: Shape {
    let sets: TrainerWeekStrengthSets

    func path(in rect: CGRect) -> Path {
        Path { path in
            for segment in sets.segments(in: rect.size) {
                let radius = min(TrainerWeekStrengthSetsConstants.cornerRadius, segment.width / 2)
                path.addRoundedRect(in: segment.offsetBy(dx: rect.minX, dy: rect.minY), cornerSize: CGSize(width: radius, height: radius))
            }
        }
    }
}
