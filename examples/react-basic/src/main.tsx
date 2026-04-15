import React from "react";
import ReactDOM from "react-dom/client";
import { VocalBridgeProvider } from "@vocalbridgeai/react";
import { App } from "./App";

ReactDOM.createRoot(document.getElementById("root")!).render(
  <VocalBridgeProvider
    options={{
      // Option 1: API key (prototyping only)
      auth: { apiKey: "vb_your_api_key_here" },

      // Option 2: Token URL (production — recommended)
      // auth: { tokenUrl: "/api/voice-token" },

      participantName: "React User",
      debug: true,
    }}
  >
    <App />
  </VocalBridgeProvider>,
);
