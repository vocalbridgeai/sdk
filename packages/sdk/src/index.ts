// Main class
export { VocalBridge } from "./VocalBridge";

// Types
export {
  ConnectionState,
  type VocalBridgeOptions,
  type VocalBridgeEventMap,
  type AuthConfig,
  type ApiKeyAuth,
  type TokenUrlAuth,
  type TokenProviderAuth,
  type TokenResponse,
  type TranscriptEntry,
  type AgentAction,
  type DataChannelMessage,
  type AIAgentQuery,
  type HeartbeatPayload,
} from "./types";

// Errors
export { VocalBridgeError, VocalBridgeErrorCode } from "./errors";

// Data channel utilities (for advanced use)
export { encodeAction, decodeMessage } from "./data-channel";

// Constants
export { DATA_CHANNEL_TOPIC, PROTOCOL_ACTIONS } from "./constants";
