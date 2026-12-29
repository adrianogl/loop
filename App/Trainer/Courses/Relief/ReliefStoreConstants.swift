import Foundation

enum ReliefStoreConstants {
    static let endpoint = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"
    static let fileExtension = "png"
    static let folderName = "relief"
    static let userAgent = "loop"
    static let anyLanguage = "*"
    static let requestTimeout: TimeInterval = 20
    static let okStatus = 200
    static let tilesInMemory = 16
}
