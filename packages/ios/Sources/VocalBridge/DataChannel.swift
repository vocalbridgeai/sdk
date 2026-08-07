import Foundation

public struct DataChannelMessage: Codable, Equatable, Sendable {
    public var type: String
    public var action: String
    public var payload: [String: JSONValue]

    public init(action: String, payload: [String: JSONValue] = [:], type: String = "client_action") {
        self.type = type
        self.action = action
        self.payload = payload
    }

    enum CodingKeys: String, CodingKey {
        case type
        case action
        case payload
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""
        action = try container.decodeIfPresent(String.self, forKey: .action) ?? ""

        if let rawPayload = try container.decodeIfPresent(JSONValue.self, forKey: .payload),
           case .object(let object) = rawPayload {
            payload = object
        } else {
            payload = [:]
        }
    }
}

public enum VocalBridgeDataChannel {
    public static func encodeAction(
        _ action: String,
        payload: [String: JSONValue] = [:]
    ) throws -> Data {
        let message = DataChannelMessage(action: action, payload: payload)
        return try JSONEncoder().encode(message)
    }

    public static func decodeMessage(_ data: Data) -> DataChannelMessage? {
        do {
            let message = try JSONDecoder().decode(DataChannelMessage.self, from: data)
            guard message.type == "client_action",
                  !message.action.isEmpty,
                  message.action.count <= 1024
            else {
                return nil
            }
            return message
        } catch {
            return nil
        }
    }
}
