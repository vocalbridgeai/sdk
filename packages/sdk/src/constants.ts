/** Data channel topic used for all Vocal Bridge messages */
export const DATA_CHANNEL_TOPIC = "client_actions";

/** Default Vocal Bridge API base URL */
export const DEFAULT_API_BASE_URL = "https://vocalbridgeai.com";

/** Built-in protocol action names (handled internally by the SDK) */
export const PROTOCOL_ACTIONS = {
  HEARTBEAT: "heartbeat",
  HEARTBEAT_ACK: "heartbeat_ack",
  SEND_TRANSCRIPT: "send_transcript",
  QUERY_AGENT: "query_agent",
  AGENT_RESPONSE: "agent_response",
} as const;
