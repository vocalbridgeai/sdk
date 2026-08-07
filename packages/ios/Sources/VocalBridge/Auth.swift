import Foundation

public enum VocalBridgeAuth: Sendable {
    case apiKey(String, agentID: String? = nil)
    case tokenURL(URL, headers: [String: String] = [:], body: [String: JSONValue] = [:])
    case tokenProvider(@Sendable () async throws -> TokenResponse)
}

public struct AudioCaptureDefaults: Equatable, Sendable {
    public var echoCancellation: Bool?
    public var noiseSuppression: Bool?
    public var autoGainControl: Bool?

    public init(
        echoCancellation: Bool? = nil,
        noiseSuppression: Bool? = nil,
        autoGainControl: Bool? = nil
    ) {
        self.echoCancellation = echoCancellation
        self.noiseSuppression = noiseSuppression
        self.autoGainControl = autoGainControl
    }
}

public struct VocalBridgeOptions: Sendable {
    public var auth: VocalBridgeAuth
    public var participantName: String
    public var sessionID: String?
    public var autoAckHeartbeat: Bool
    public var autoPlayAudio: Bool
    public var audioCaptureDefaults: AudioCaptureDefaults?
    public var maxReconnectAttempts: Int
    public var reconnectDelay: TimeInterval
    public var debug: Bool

    public init(
        auth: VocalBridgeAuth,
        participantName: String = "User",
        sessionID: String? = nil,
        autoAckHeartbeat: Bool = true,
        autoPlayAudio: Bool = true,
        audioCaptureDefaults: AudioCaptureDefaults? = nil,
        maxReconnectAttempts: Int = 3,
        reconnectDelay: TimeInterval = 2,
        debug: Bool = false
    ) {
        self.auth = auth
        self.participantName = participantName
        self.sessionID = sessionID
        self.autoAckHeartbeat = autoAckHeartbeat
        self.autoPlayAudio = autoPlayAudio
        self.audioCaptureDefaults = audioCaptureDefaults
        self.maxReconnectAttempts = maxReconnectAttempts
        self.reconnectDelay = reconnectDelay
        self.debug = debug
    }
}

final class TokenFetcher: @unchecked Sendable {
    private let auth: VocalBridgeAuth
    private let participantName: String
    private let sessionID: String?
    private let urlSession: URLSession
    private let apiBaseURL: URL
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(
        auth: VocalBridgeAuth,
        participantName: String,
        sessionID: String?,
        urlSession: URLSession,
        apiBaseURL: URL = VocalBridgeConstants.defaultAPIBaseURL
    ) {
        self.auth = auth
        self.participantName = participantName
        self.sessionID = sessionID
        self.urlSession = urlSession
        self.apiBaseURL = apiBaseURL
    }

    func fetch() async throws -> TokenResponse {
        switch auth {
        case .tokenProvider(let provider):
            do {
                return try await provider()
            } catch {
                throw VocalBridgeError("Token provider failed", code: .tokenFetchFailed, cause: error)
            }

        case .tokenURL(let url, let headers, let body):
            var requestBody: [String: JSONValue] = ["participant_name": .string(participantName)]
            body.forEach { requestBody[$0.key] = $0.value }
            if let sessionID {
                requestBody["session_id"] = .string(sessionID)
            }
            return try await requestToken(
                url: url,
                headers: headers,
                body: requestBody,
                failureMessage: "Failed to fetch token from URL"
            )

        case .apiKey(let apiKey, let agentID):
            var headers = [
                "Content-Type": "application/json",
                "X-API-Key": apiKey,
            ]
            if let agentID {
                headers["X-Agent-Id"] = agentID
            }

            var requestBody: [String: JSONValue] = ["participant_name": .string(participantName)]
            if let sessionID {
                requestBody["session_id"] = .string(sessionID)
            }

            return try await requestToken(
                url: apiBaseURL.appendingPathComponent("api/v1/token"),
                headers: headers,
                body: requestBody,
                failureMessage: "Failed to fetch token with API key"
            )
        }
    }

    private func requestToken(
        url: URL,
        headers: [String: String],
        body: [String: JSONValue],
        failureMessage: String
    ) async throws -> TokenResponse {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        request.httpBody = try encoder.encode(JSONValue.object(body))
        request.timeoutInterval = 15

        do {
            let (data, response) = try await urlSession.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else {
                throw mapTokenError(status: status, data: data)
            }
            return try decoder.decode(TokenResponse.self, from: data)
        } catch let error as VocalBridgeError {
            throw error
        } catch {
            throw VocalBridgeError(failureMessage, code: .tokenFetchFailed, cause: error)
        }
    }

    private func mapTokenError(status: Int, data: Data) -> VocalBridgeError {
        let detail = Self.errorMessage(from: data)
        switch status {
        case 401:
            return VocalBridgeError(detail ?? "Invalid API key", code: .tokenFetchFailed)
        case 403:
            return VocalBridgeError(detail ?? "Usage limit exceeded", code: .usageLimitExceeded)
        case 404:
            return VocalBridgeError(detail ?? "Agent not found", code: .agentNotFound)
        default:
            return VocalBridgeError(detail ?? "Token request failed (\(status))", code: .tokenFetchFailed)
        }
    }

    private static func errorMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let body = try? JSONDecoder().decode(TokenErrorBody.self, from: data) {
            return body.detail?.description ?? body.message
        }
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return text?.isEmpty == false ? text : nil
    }
}

private struct TokenErrorBody: Decodable {
    var detail: JSONValue?
    var message: String?
}

extension JSONValue: CustomStringConvertible {
    public var description: String {
        switch self {
        case .string(let value):
            return value
        case .number(let value):
            return String(value)
        case .bool(let value):
            return String(value)
        case .object(let value):
            return String(describing: value)
        case .array(let value):
            return String(describing: value)
        case .null:
            return "null"
        }
    }
}
