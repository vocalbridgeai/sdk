# Vocal Bridge SDK - Integration Guide

## Installation

Vanilla JS/TS:
```bash
npm install @vocalbridgeai/sdk
```

React:
```bash
npm install @vocalbridgeai/sdk @vocalbridgeai/react
```

That's it. No other dependencies needed — everything is bundled inside the SDK.

---

## Quick Start — Vanilla JS/TS

```typescript
import { VocalBridge } from '@vocalbridgeai/sdk';

const vb = new VocalBridge({
  auth: { apiKey: 'vb_your_api_key', agentId: 'your-agent-uuid' },
});

vb.on('connectionStateChanged', (state) => console.log('State:', state));
vb.on('transcript', (entry) => console.log(`${entry.role}: ${entry.text}`));
vb.on('error', (err) => console.error(err.code, err.message));

await vb.connect();
// Agent audio plays automatically. Mic is live.

// When done:
await vb.disconnect();
```

## Quick Start — React

```tsx
// App.tsx
import { VocalBridgeProvider } from '@vocalbridgeai/react';
import { PhoneUI } from './PhoneUI';

export default function App() {
  return (
    <VocalBridgeProvider options={{ auth: { apiKey: 'vb_your_api_key', agentId: 'your-agent-uuid' } }}>
      <PhoneUI />
    </VocalBridgeProvider>
  );
}
```

```tsx
// PhoneUI.tsx
import { useEffect } from 'react';
import { useVocalBridge, useTranscript, useAgentActions, useAIAgent } from '@vocalbridgeai/react';

export function PhoneUI() {
  const { state, connect, disconnect, isMicrophoneEnabled, toggleMicrophone, error } = useVocalBridge();
  const { transcript } = useTranscript();

  return (
    <div>
      <p>Status: {state}</p>
      {error && <p style={{ color: 'red' }}>{error.message}</p>}

      <button onClick={state === 'connected' ? disconnect : connect}>
        {state === 'connected' ? 'Hang Up' : 'Call'}
      </button>

      <button onClick={toggleMicrophone} disabled={state !== 'connected'}>
        {isMicrophoneEnabled ? 'Mute' : 'Unmute'}
      </button>

      <div>
        {transcript.map((entry, i) => (
          <p key={i}><strong>{entry.role}:</strong> {entry.text}</p>
        ))}
      </div>
    </div>
  );
}
```

---

## Authentication

The SDK supports three auth strategies. Pick one.

### API Key (prototyping only)

Sends the key directly from the browser. **Do not use in production** — it exposes your API key.

```typescript
const vb = new VocalBridge({
  auth: {
    apiKey: 'vb_your_api_key',
    agentId: 'your-agent-uuid',  // required for account-scoped keys
  },
});
```

### Token URL (production)

Your backend has an endpoint that calls the Vocal Bridge API and returns connection credentials. The SDK calls your endpoint — your API key never leaves the server.

```typescript
const vb = new VocalBridge({
  auth: {
    tokenUrl: 'https://your-backend.com/api/voice-token',
    headers: { 'Authorization': 'Bearer user-session-token' },  // optional
    body: { agentId: 'your-agent-uuid' },                       // optional
  },
});
```

Your backend endpoint should return:
```json
{
  "url": "wss://...",
  "token": "...",
  "room_name": "...",
  "participant_identity": "...",
  "expires_in": 3600,
  "agent_mode": "inbound"
}
```

### Token Provider (maximum flexibility)

You provide an async function that returns the credentials however you want.

```typescript
const vb = new VocalBridge({
  auth: {
    tokenProvider: async () => {
      const res = await fetch('/my-custom-endpoint');
      return await res.json();
      // Must return: { url, token, room_name, participant_identity, expires_in }
    },
  },
});
```

---

## Core SDK API (`@vocalbridgeai/sdk`)

### `new VocalBridge(options)`

| Option | Type | Default | Description |
|---|---|---|---|
| `auth` | `AuthConfig` | *required* | Authentication config (see above) |
| `participantName` | `string` | `"User"` | Display name for the participant |
| `sessionId` | `string` | auto-generated | Custom session identifier |
| `autoAckHeartbeat` | `boolean` | `true` | Auto-acknowledge agent heartbeats |
| `autoPlayAudio` | `boolean` | `true` | Auto-play agent audio (no `<audio>` element needed) |
| `audioCaptureDefaults` | `object` | all `true` | `{ echoCancellation, noiseSuppression, autoGainControl }` |
| `maxReconnectAttempts` | `number` | `3` | Reconnection attempts before giving up |
| `reconnectDelay` | `number` | `2000` | Delay (ms) between reconnection attempts |
| `debug` | `boolean` | `false` | Log internal events to console |

### Methods

| Method | Description |
|---|---|
| `connect()` | Connect to the voice agent. Fetches token, opens WebRTC connection, publishes mic. |
| `disconnect()` | Disconnect and clean up all resources. |
| `setMicrophoneEnabled(enabled)` | Mute (`false`) or unmute (`true`) the microphone. |
| `toggleMicrophone()` | Toggle mic mute state. |
| `sendAction(action, payload?)` | Send a custom action to the agent. `payload` defaults to `{}`. |
| `sendAIAgentResponse(turnId, response)` | Manually respond to an AI agent query. |
| `onAIAgentQuery(handler)` | Register an auto-response handler. Returns an unsubscribe function. |
| `on(event, handler)` | Subscribe to an event. |
| `off(event, handler)` | Unsubscribe from an event. |
| `once(event, handler)` | Subscribe to an event once. |

### Properties (read-only)

| Property | Type | Description |
|---|---|---|
| `state` | `ConnectionState` | Current connection state |
| `isMicrophoneEnabled` | `boolean` | Mic mute state |
| `transcript` | `TranscriptEntry[]` | Full accumulated transcript |
| `agentMode` | `string \| undefined` | Agent mode from token response |
| `roomName` | `string \| undefined` | Current room name |
| `participantIdentity` | `string \| undefined` | Your participant identity |
| `room` | `Room \| null` | Underlying Room instance (escape hatch for advanced usage) |

### Events

Subscribe with `vb.on('eventName', handler)`.

| Event | Payload | Description |
|---|---|---|
| `connectionStateChanged` | `ConnectionState` | State transition occurred |
| `transcript` | `TranscriptEntry` | New transcript entry (user or agent speech) |
| `agentAction` | `AgentAction` | Agent sent a custom action |
| `heartbeat` | `HeartbeatPayload` | Agent heartbeat received |
| `aiAgentQuery` | `AIAgentQuery` | Agent is requesting data from the client |
| `microphoneChanged` | `boolean` | Mic mute state changed |
| `error` | `VocalBridgeError` | An error occurred |

### Connection States

```
Disconnected → Connecting → WaitingForAgent → Connected
                                                  ↓
                                             Reconnecting → (retries) → Connected
                                                  ↓ (max retries exceeded)
                                             Disconnected
```

| State | Value | Description |
|---|---|---|
| `Disconnected` | `"disconnected"` | Not connected |
| `Connecting` | `"connecting"` | Fetching token / establishing connection |
| `WaitingForAgent` | `"waiting_for_agent"` | In room, waiting for agent to join |
| `Connected` | `"connected"` | Agent is present and ready |
| `Reconnecting` | `"reconnecting"` | Connection lost, retrying |
| `Disconnecting` | `"disconnecting"` | Cleanup in progress |

### Error Codes

| Code | When |
|---|---|
| `TOKEN_FETCH_FAILED` | Token request failed (network, 401, etc.) |
| `CONNECTION_FAILED` | WebRTC connection failed |
| `MICROPHONE_ERROR` | Mic access denied or unavailable |
| `DATA_CHANNEL_ERROR` | Failed to send data to agent |
| `RECONNECT_FAILED` | All reconnection attempts exhausted |
| `USAGE_LIMIT_EXCEEDED` | 403 from token endpoint |
| `AGENT_NOT_FOUND` | 404 — agent ID doesn't exist |
| `AGENT_NOT_ACTIVE` | Agent exists but isn't active |
| `INVALID_CONFIG` | Bad configuration |

### Types

```typescript
import {
  ConnectionState,
  VocalBridgeOptions,
  AuthConfig,
  ApiKeyAuth,
  TokenUrlAuth,
  TokenProviderAuth,
  TokenResponse,
  TranscriptEntry,
  AgentAction,
  AIAgentQuery,
  HeartbeatPayload,
  VocalBridgeError,
  VocalBridgeErrorCode,
} from '@vocalbridgeai/sdk';
```

---

## React API (`@vocalbridgeai/react`)

All hooks must be used inside a `<VocalBridgeProvider>`.

### `<VocalBridgeProvider>`

Wraps your app and manages the SDK lifecycle. Disconnects automatically on unmount.

```tsx
<VocalBridgeProvider options={{ auth: { tokenUrl: '/api/voice-token' } }}>
  <App />
</VocalBridgeProvider>
```

| Prop | Type | Description |
|---|---|---|
| `options` | `VocalBridgeOptions` | Same options as `new VocalBridge(options)` |
| `children` | `ReactNode` | Your app |

### `useVocalBridge()`

Primary hook for connection lifecycle, mic control, and sending actions.

```tsx
const {
  state,                // ConnectionState — current state
  connect,              // () => Promise<void>
  disconnect,           // () => Promise<void>
  isMicrophoneEnabled,  // boolean
  toggleMicrophone,     // () => Promise<void>
  setMicrophoneEnabled, // (enabled: boolean) => Promise<void>
  sendAction,           // (action: string, payload?: object) => Promise<void>
  agentMode,            // string | undefined
  error,                // VocalBridgeError | null
  client,               // VocalBridge — underlying SDK instance
} = useVocalBridge();
```

### `useTranscript()`

Reactive transcript that updates on every new entry.

```tsx
const {
  transcript, // ReadonlyArray<TranscriptEntry>
  clear,      // () => void — clear transcript history
} = useTranscript();
```

Each `TranscriptEntry`:
```typescript
{ role: 'user' | 'agent', text: string, timestamp: number }
```

### `useAgentActions()`

Handle custom actions sent by the agent, and send actions back.

```tsx
const {
  lastAction, // AgentAction | null — most recent action
  sendAction, // (action: string, payload?: object) => Promise<void>
  onAction,   // (actionName: string, handler: (payload) => void) => unsubscribe
} = useAgentActions();

// Register a handler for a specific action
useEffect(() => {
  const unsub = onAction('show_product', (payload) => {
    setProduct(payload);
  });
  return unsub;
}, [onAction]);
```

### `useAIAgent()`

Handle queries from the voice agent that need data from your app.

**Automatic mode** — provide a callback, SDK responds automatically:
```tsx
useAIAgent({
  onQuery: async (query) => {
    const answer = await lookUpAnswer(query);
    return answer; // string sent back to agent
  },
});
```

**Manual mode** — respond at your own pace:
```tsx
const {
  pendingQuery, // AIAgentQuery | null — { query: string, turnId: string }
  respond,      // (turnId: string, response: string) => Promise<void>
} = useAIAgent();

useEffect(() => {
  if (pendingQuery) {
    myLookup(pendingQuery.query).then((answer) => {
      respond(pendingQuery.turnId, answer);
    });
  }
}, [pendingQuery]);
```

---

## Common Patterns

### Show connection status with a colored indicator

```tsx
const STATUS_COLORS: Record<string, string> = {
  disconnected: 'gray',
  connecting: 'yellow',
  waiting_for_agent: 'orange',
  connected: 'green',
  reconnecting: 'yellow',
  disconnecting: 'gray',
};

function StatusDot() {
  const { state } = useVocalBridge();
  return <span style={{ color: STATUS_COLORS[state] }}>●</span>;
}
```

### Send a button press to the agent

```typescript
// Vanilla
await vb.sendAction('button_click', { buttonId: 'checkout' });

// React
const { sendAction } = useVocalBridge();
<button onClick={() => sendAction('button_click', { buttonId: 'checkout' })}>
  Checkout
</button>
```

### Handle errors

```typescript
// Vanilla
vb.on('error', (err) => {
  switch (err.code) {
    case 'MICROPHONE_ERROR':
      alert('Please allow microphone access');
      break;
    case 'AGENT_NOT_FOUND':
      alert('Agent not found — check your agent ID');
      break;
    default:
      console.error(err.code, err.message);
  }
});

// React
const { error } = useVocalBridge();
if (error) {
  return <div className="error">{error.message}</div>;
}
```

### Debug mode

```typescript
const vb = new VocalBridge({
  auth: { apiKey: 'vb_...', agentId: '...' },
  debug: true, // Logs all internal events to console
});
```

### Access the underlying Room (escape hatch)

```typescript
const room = vb.room; // Room instance, or null if not connected
```

---

## Testing Checklist

After integrating, verify the following:

- [ ] `npm install` completes without errors (no extra dependencies needed)
- [ ] Connection lifecycle: state goes `disconnected → connecting → waiting_for_agent → connected`
- [ ] Agent audio plays automatically (no `<audio>` element in your code)
- [ ] Transcript events fire with `role` and `text`
- [ ] Mute/unmute toggles work
- [ ] `disconnect()` cleanly returns to `disconnected` state
- [ ] Errors surface via the `error` event / `error` property
