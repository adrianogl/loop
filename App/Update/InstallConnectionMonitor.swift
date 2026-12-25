import Network

enum InstallConnectionMonitor {
    static func updates() -> AsyncStream<InstallConnection> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { continuation.yield(connection(for: $0)) }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: InstallExpiryConstants.monitorQueue))
        }
    }

    private static func connection(for path: NWPath) -> InstallConnection {
        guard path.status == .satisfied else { return .offline }
        if path.usesInterfaceType(.wifi) { return .wifi }
        return path.usesInterfaceType(.cellular) ? .cellular : .offline
    }
}
