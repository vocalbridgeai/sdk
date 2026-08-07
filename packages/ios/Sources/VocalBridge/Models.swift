import Foundation

public enum ConnectionState: String, Codable, Equatable, Sendable {
    case disconnected
    case connecting
    case waitingForAgent = "waiting_for_agent"
    case connected
    case reconnecting
    case disconnecting
}

public struct TokenResponse: Codable, Equatable, Sendable {
    public var url: String?
    public var token: String
    public var roomName: String
    public var participantIdentity: String
    public var expiresIn: Int
    public var agentMode: String?
    public var liveKitURL: String?

    public init(
        url: String? = nil,
        token: String,
        roomName: String,
        participantIdentity: String,
        expiresIn: Int,
        agentMode: String? = nil,
        liveKitURL: String? = nil
    ) {
        self.url = url
        self.token = token
        self.roomName = roomName
        self.participantIdentity = participantIdentity
        self.expiresIn = expiresIn
        self.agentMode = agentMode
        self.liveKitURL = liveKitURL
    }

    public var connectionURL: String? {
        url ?? liveKitURL
    }

    enum CodingKeys: String, CodingKey {
        case url
        case token
        case roomName = "room_name"
        case participantIdentity = "participant_identity"
        case expiresIn = "expires_in"
        case agentMode = "agent_mode"
        case liveKitURL = "livekit_url"
    }
}

public struct AgentAction: Equatable, Sendable {
    public var action: String
    public var payload: [String: JSONValue]

    public init(action: String, payload: [String: JSONValue] = [:]) {
        self.action = action
        self.payload = payload
    }
}

public struct AIAgentQuery: Equatable, Identifiable, Sendable {
    public var query: String
    public var turnID: String

    public init(query: String, turnID: String) {
        self.query = query
        self.turnID = turnID
    }

    public var id: String {
        turnID
    }
}

public struct HeartbeatPayload: Equatable, Sendable {
    public var timestamp: Double
    public var agentIdentity: String

    public init(timestamp: Double, agentIdentity: String) {
        self.timestamp = timestamp
        self.agentIdentity = agentIdentity
    }
}

public struct TranscriptEntry: Equatable, Identifiable, Sendable {
    public enum Role: String, Codable, Equatable, Sendable {
        case user
        case agent
    }

    public var id: UUID
    public var role: Role
    public var text: String
    public var timestamp: Date

    public init(id: UUID = UUID(), role: Role, text: String, timestamp: Date = Date()) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
    }
}

public enum VocalBridgeEvent: Sendable {
    case connectionStateChanged(ConnectionState)
    case transcript(TranscriptEntry)
    case agentAction(AgentAction)
    case heartbeat(HeartbeatPayload)
    case aiAgentQuery(AIAgentQuery)
    case microphoneChanged(Bool)
    case error(VocalBridgeError)
}
