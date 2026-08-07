import XCTest
@testable import VocalBridge

final class ModelTests: XCTestCase {
    func testTokenResponseDecodesModernAndLegacyURLFields() throws {
        let data = """
        {
          "token": "token",
          "room_name": "room",
          "participant_identity": "participant",
          "expires_in": 3600,
          "agent_mode": "voice",
          "livekit_url": "wss://legacy.example"
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(TokenResponse.self, from: data)

        XCTAssertEqual(response.connectionURL, "wss://legacy.example")
        XCTAssertEqual(response.roomName, "room")
        XCTAssertEqual(response.participantIdentity, "participant")
        XCTAssertEqual(response.agentMode, "voice")
    }

    func testTranscriptAccumulatorEvictsOldEntries() {
        let accumulator = TranscriptAccumulator(maxEntries: 2)
        accumulator.add(TranscriptEntry(role: .user, text: "one"))
        accumulator.add(TranscriptEntry(role: .agent, text: "two"))
        accumulator.add(TranscriptEntry(role: .user, text: "three"))

        XCTAssertEqual(accumulator.getAll().map(\.text), ["two", "three"])

        accumulator.clear()
        XCTAssertEqual(accumulator.getAll(), [])
    }

    func testJSONValueRoundTrip() throws {
        let value: JSONValue = [
            "name": "Widget",
            "price": 9.99,
            "available": true,
            "tags": ["featured", "voice"],
        ]

        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)

        XCTAssertEqual(decoded, value)
    }
}
