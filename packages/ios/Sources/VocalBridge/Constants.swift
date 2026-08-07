import Foundation

public enum VocalBridgeConstants {
    public static let dataChannelTopic = "client_actions"
    public static let defaultAPIBaseURL = URL(string: "https://vocalbridgeai.com")!
    public static let maxProtocolTextLength = 50_000
}

public enum VocalBridgeProtocolAction: String, Codable, CaseIterable, Sendable {
    case heartbeat
    case heartbeatAck = "heartbeat_ack"
    case sendTranscript = "send_transcript"
    case queryAgent = "query_agent"
    case agentResponse = "agent_response"
}
