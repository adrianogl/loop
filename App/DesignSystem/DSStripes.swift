import SwiftUI

struct DSStripes: Shape {
    var spacing: CGFloat = DSStripesConstants.spacing

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += spacing
        }
        return path
    }
}

extension Shape {
    func dsStriped(_ base: Color, stripe: Color) -> some View {
        fill(base).overlay {
            DSStripes().stroke(stripe, lineWidth: DSStripesConstants.lineWidth).clipShape(self)
        }
    }
}
