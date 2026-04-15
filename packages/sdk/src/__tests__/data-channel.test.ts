import { describe, it, expect } from "vitest";
import { encodeAction, decodeMessage } from "../data-channel";

describe("encodeAction", () => {
  it("encodes an action with payload", () => {
    const encoded = encodeAction("user_clicked_buy", { productId: "123" });
    const decoded = JSON.parse(new TextDecoder().decode(encoded));

    expect(decoded).toEqual({
      type: "client_action",
      action: "user_clicked_buy",
      payload: { productId: "123" },
    });
  });

  it("encodes an action with empty payload by default", () => {
    const encoded = encodeAction("heartbeat_ack");
    const decoded = JSON.parse(new TextDecoder().decode(encoded));

    expect(decoded).toEqual({
      type: "client_action",
      action: "heartbeat_ack",
      payload: {},
    });
  });
});

describe("decodeMessage", () => {
  it("decodes a valid client_action message", () => {
    const message = {
      type: "client_action",
      action: "show_product",
      payload: { name: "Widget", price: 9.99 },
    };
    const encoded = new TextEncoder().encode(JSON.stringify(message));
    const result = decodeMessage(encoded);

    expect(result).toEqual(message);
  });

  it("returns null for invalid JSON", () => {
    const encoded = new TextEncoder().encode("not json");
    expect(decodeMessage(encoded)).toBeNull();
  });

  it("returns null for non-client_action type", () => {
    const encoded = new TextEncoder().encode(
      JSON.stringify({ type: "other", action: "test" }),
    );
    expect(decodeMessage(encoded)).toBeNull();
  });

  it("returns null for missing action field", () => {
    const encoded = new TextEncoder().encode(
      JSON.stringify({ type: "client_action" }),
    );
    expect(decodeMessage(encoded)).toBeNull();
  });

  it("defaults missing payload to empty object", () => {
    const encoded = new TextEncoder().encode(
      JSON.stringify({ type: "client_action", action: "ping" }),
    );
    const result = decodeMessage(encoded);

    expect(result).toEqual({
      type: "client_action",
      action: "ping",
      payload: {},
    });
  });
});
