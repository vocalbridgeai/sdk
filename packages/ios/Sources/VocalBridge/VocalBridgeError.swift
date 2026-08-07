import Foundation

public enum VocalBridgeErrorCode: String, Codable, Equatable, Sendable {
    case tokenFetchFailed = "TOKEN_FETCH_FAILED"
    case connectionFailed = "CONNECTION_FAILED"
    case microphoneError = "MICROPHONE_ERROR"
    case dataChannelError = "DATA_CHANNEL_ERROR"
    case reconnectFailed = "RECONNECT_FAILED"
    case usageLimitExceeded = "USAGE_LIMIT_EXCEEDED"
    case agentNotFound = "AGENT_NOT_FOUND"
    case agentNotActive = "AGENT_NOT_ACTIVE"
    case invalidConfig = "INVALID_CONFIG"
}

public struct VocalBridgeError: Error, LocalizedError, Equatable, Sendable {
    public let message: String
    public let code: VocalBridgeErrorCode
    public let underlyingDescription: String?

    public init(_ message: String, code: VocalBridgeErrorCode, cause: Error? = nil) {
        self.message = message
        self.code = code
        self.underlyingDescription = cause.map { String(describing: $0) }
    }

    public var errorDescription: String? {
        message
    }
}
