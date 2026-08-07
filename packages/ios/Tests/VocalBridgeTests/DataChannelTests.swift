import XCTest
@testable import VocalBridge

final class DataChannelTests: XCTestCase {
    func testEncodesActionWithPayload() throws {
        let data = try VocalBridgeDataChannel.encodeAction(
            "user_clicked_buy",
            payload: ["productId": "123"]
        )
        let decoded = try JSONDecoder().decode(DataChannelMessage.self, from: data)

        XCTAssertEqual(decoded.type, "client_action")
        XCTAssertEqual(decoded.action, "user_clicked_buy")
        XCTAssertEqual(decoded.payload, ["productId": "123"])
    }

    func testDecodesValidClientAction() throws {
        let data = """
        {"type":"client_action","action":"show_product","payload":{"name":"Widget","price":9.99}}
        """.data(using: .utf8)!

        let message = try XCTUnwrap(VocalBridgeDataChannel.decodeMessage(data))

        XCTAssertEqual(message.action, "show_product")
        XCTAssertEqual(message.payload["name"], "Widget")
        XCTAssertEqual(message.payload["price"], 9.99)
    }

    func testDefaultsNonObjectPayloadToEmptyObject() throws {
        let data = """
        {"type":"client_action","action":"ping","payload":["invalid"]}
        """.data(using: .utf8)!

        let message = try XCTUnwrap(VocalBridgeDataChannel.decodeMessage(data))

        XCTAssertEqual(message.action, "ping")
        XCTAssertEqual(message.payload, [:])
    }

    func testRejectsInvalidMessages() {
        XCTAssertNil(VocalBridgeDataChannel.decodeMessage(Data("not json".utf8)))
        XCTAssertNil(VocalBridgeDataChannel.decodeMessage(Data(#"{"type":"other","action":"ping"}"#.utf8)))
        XCTAssertNil(VocalBridgeDataChannel.decodeMessage(Data(#"{"type":"client_action"}"#.utf8)))

        let longAction = String(repeating: "x", count: 1_025)
        let data = Data(#"{"type":"client_action","action":"\#(longAction)"}"#.utf8)
        XCTAssertNil(VocalBridgeDataChannel.decodeMessage(data))
    }
}
