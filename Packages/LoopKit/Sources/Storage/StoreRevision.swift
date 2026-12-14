import Foundation
import SwiftData
import Synchronization

private let revisionCounter = Mutex(0)

private let didSaveObservation: Void = {
    _ = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { _ in
        revisionCounter.withLock { $0 += 1 }
    }
}()

public enum StoreRevision {
    public static var current: Int {
        didSaveObservation
        return revisionCounter.withLock { $0 }
    }
}
