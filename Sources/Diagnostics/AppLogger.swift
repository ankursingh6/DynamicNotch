import OSLog

/// Centralised, privacy-conscious structured logger for DynamicNotch.
/// Every module gets its own subsystem category so logs can be filtered
/// in Console.app with `subsystem:com.dynamicnotch`.
public struct AppLogger: Sendable {
    private let logger: Logger

    public init(category: String) {
        self.logger = Logger(subsystem: "com.dynamicnotch", category: category)
    }

    // MARK: – Log levels

    public func debug(_ message: String, file: String = #fileID, line: Int = #line) {
        logger.debug("[\(file):\(line)] \(message)")
    }

    public func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    public func notice(_ message: String) {
        logger.notice("\(message, privacy: .public)")
    }

    public func warning(_ message: String) {
        logger.warning("\(message, privacy: .public)")
    }

    public func error(_ message: String, file: String = #fileID, line: Int = #line) {
        logger.error("[\(file):\(line)] \(message)")
    }

    public func fault(_ message: String, file: String = #fileID, line: Int = #line) {
        logger.fault("[\(file):\(line)] \(message)")
    }
}
