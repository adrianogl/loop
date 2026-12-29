enum ReliefConstants {
    static let filterWindow = 11
    static let shortestFilterWindow = 3
    static let windowsPerCourse = 3
    static let zoom = 12
    static let tilePixels = 256
    static let tilesPerSide = 1 << zoom
    static let worldPixels = tilesPerSide * tilePixels
    static let pixelCenter = 0.5
    static let redMeters = 256.0
    static let blueShare = 256.0
    static let seaLevelOffset = 32_768.0
}
