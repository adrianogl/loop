import Foundation

private typealias C = ReliefConstants

extension ReliefTile {
    public static let zoom = ReliefConstants.zoom
    public static let pixels = ReliefConstants.tilePixels

    public static func pixel(lat: Double, lon: Double) -> (x: Double, y: Double) {
        let world = Double(C.worldPixels)
        let mercator = asinh(tan(lat * .pi / 180)) / .pi
        return ((lon + 180) / 360 * world, (1 - mercator) / 2 * world)
    }

    public static func meters(red: UInt8, green: UInt8, blue: UInt8) -> Double {
        Double(red) * C.redMeters + Double(green) + Double(blue) / C.blueShare - C.seaLevelOffset
    }

    public static func neighbors(lat: Double, lon: Double) -> [ReliefPixel] {
        let position = pixel(lat: lat, lon: lon)
        let x = position.x - C.pixelCenter
        let y = position.y - C.pixelCenter
        guard x.isFinite, y.isFinite else { return [] }
        let left = x.rounded(.down)
        let top = y.rounded(.down)
        let columns = [(Int(left), 1 - (x - left)), (Int(left) + 1, x - left)]
        let rows = [(Int(top), 1 - (y - top)), (Int(top) + 1, y - top)]
        return rows.flatMap { row, rowWeight in
            columns.compactMap { column, columnWeight in
                let weight = rowWeight * columnWeight
                return weight > 0 ? pixel(column: column, row: row, weight: weight) : nil
            }
        }
    }

    private static func pixel(column: Int, row: Int, weight: Double) -> ReliefPixel {
        let wrapped = (column % C.worldPixels + C.worldPixels) % C.worldPixels
        let clamped = min(max(row, 0), C.worldPixels - 1)
        return ReliefPixel(
            tile: ReliefTile(x: wrapped / C.tilePixels, y: clamped / C.tilePixels),
            column: wrapped % C.tilePixels, row: clamped % C.tilePixels, weight: weight
        )
    }
}
