import CoreGraphics
import Foundation
import ImageIO
import Metrics

extension ReliefImage {
    private typealias C = ReliefImageConstants

    init?(png: Data) {
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let channels = Self.channelOffsets(image),
              let data = image.dataProvider?.data as Data? else { return nil }
        let bytesPerPixel = image.bitsPerPixel / C.bitsPerChannel
        guard image.width > 0, image.height > 0,
              data.count >= image.bytesPerRow * (image.height - 1) + bytesPerPixel * image.width else { return nil }
        let bytes = [UInt8](data)
        var pixels: [UInt8] = []
        pixels.reserveCapacity(image.width * image.height * C.channels)
        for row in 0..<image.height {
            for column in 0..<image.width {
                let start = row * image.bytesPerRow + column * bytesPerPixel
                for channel in channels { pixels.append(bytes[start + channel]) }
            }
        }
        self.init(width: image.width, height: image.height, pixels: pixels)
    }

    func meters(column: Int, row: Int) -> Double {
        let start = (row * width + column) * C.channels
        return ReliefTile.meters(red: pixels[start], green: pixels[start + 1], blue: pixels[start + 2])
    }

    private static func channelOffsets(_ image: CGImage) -> [Int]? {
        guard image.bitsPerComponent == C.bitsPerChannel, image.colorSpace?.model == .rgb else { return nil }
        let offsets: [Int]
        switch (image.alphaInfo, image.bitsPerPixel) {
        case (.none, 24), (.noneSkipLast, 32), (.last, 32): offsets = [0, 1, 2]
        case (.noneSkipFirst, 32), (.first, 32): offsets = [1, 2, 3]
        default: return nil
        }
        switch image.byteOrderInfo {
        case .orderDefault, .order32Big: return offsets
        case .order32Little: return offsets.map { C.channels - $0 }
        default: return nil
        }
    }
}
