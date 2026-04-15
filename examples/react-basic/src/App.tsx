import React, { useEffect, useState } from "react";
import { ConnectionState } from "@vocalbridgeai/sdk";
import {
  useVocalBridge,
  useTranscript,
  useAgentActions,
  useAIAgent,
} from "@vocalbridgeai/react";

export function App() {
  const {
    state,
    connect,
    disconnect,
    isMicrophoneEnabled,
    toggleMicrophone,
    error,
  } = useVocalBridge();

  const { transcript } = useTranscript();
  const { onAction, sendAction } = useAgentActions();
  const [product, setProduct] = useState<Record<string, unknown> | null>(null);

  // Handle custom agent actions
  useEffect(() => {
    return onAction("show_product", (payload) => {
      setProduct(payload);
    });
  }, [onAction]);

  // AI Agent integration (automatic mode)
  useAIAgent({
    onQuery: async (query) => {
      // Replace with your actual AI agent call
      console.log("AI Agent query:", query);
      return `Mock response for: ${query}`;
    },
  });

  const isDisconnected = state === ConnectionState.Disconnected;

  return (
    <div style={{ maxWidth: 640, margin: "0 auto", padding: "2rem", fontFamily: "system-ui" }}>
      <h1>Vocal Bridge React Example</h1>

      {/* Status */}
      <p style={{ marginBottom: "1rem", color: "#6b7280" }}>
        Status: <strong>{state}</strong>
      </p>

      {/* Error */}
      {error && (
        <p style={{ color: "#dc2626", marginBottom: "1rem" }}>
          Error: {error.message}
        </p>
      )}

      {/* Controls */}
      <div style={{ display: "flex", gap: "0.5rem", marginBottom: "1.5rem" }}>
        {isDisconnected ? (
          <button onClick={connect} style={btnStyle("#16a34a")}>
            Start Conversation
          </button>
        ) : (
          <>
            <button onClick={disconnect} style={btnStyle("#dc2626")}>
              End
            </button>
            <button onClick={toggleMicrophone} style={btnStyle("#6b7280")}>
              {isMicrophoneEnabled ? "Mute" : "Unmute"}
            </button>
          </>
        )}
      </div>

      {/* Product card (from agent action) */}
      {product && (
        <div style={{ border: "1px solid #e5e7eb", borderRadius: 8, padding: "1rem", marginBottom: "1rem" }}>
          <h3>{String(product.name || "Product")}</h3>
          <button
            onClick={() => sendAction("user_clicked_buy", { productId: product.id })}
            style={btnStyle("#4f46e5")}
          >
            Buy Now
          </button>
        </div>
      )}

      {/* Transcript */}
      <div style={{ border: "1px solid #e5e7eb", borderRadius: 8, padding: "1rem", minHeight: 200 }}>
        <h2 style={{ fontSize: "1rem", marginBottom: "0.75rem" }}>Transcript</h2>
        {transcript.map((entry, i) => (
          <p
            key={i}
            style={{
              textAlign: entry.role === "user" ? "right" : "left",
              color: entry.role === "user" ? "#2563eb" : "#374151",
              fontSize: "0.875rem",
              padding: "0.25rem 0",
            }}
          >
            <strong>{entry.role === "user" ? "You" : "Agent"}:</strong>{" "}
            {entry.text}
          </p>
        ))}
      </div>
    </div>
  );
}

function btnStyle(bg: string): React.CSSProperties {
  return {
    padding: "0.625rem 1.25rem",
    borderRadius: 8,
    border: "none",
    background: bg,
    color: "white",
    cursor: "pointer",
    fontWeight: 500,
    fontSize: "0.875rem",
  };
}
