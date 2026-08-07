# Vocal Bridge SDK

Official JavaScript/TypeScript SDK for [Vocal Bridge](https://vocalbridgeai.com) voice agents. Connect your users to AI voice agents with a few lines of code.

## Packages

| Package | Description | npm |
|---------|-------------|-----|
| [`@vocalbridgeai/sdk`](packages/sdk) | Core SDK (vanilla JS/TS) | [![npm](https://img.shields.io/npm/v/@vocalbridgeai/sdk)](https://www.npmjs.com/package/@vocalbridgeai/sdk) |
| [`@vocalbridgeai/react`](packages/react) | React hooks & provider | [![npm](https://img.shields.io/npm/v/@vocalbridgeai/react)](https://www.npmjs.com/package/@vocalbridgeai/react) |
| [`VocalBridge`](packages/ios) | Native iOS Swift package | SwiftPM |

## Quick Start

### Vanilla JavaScript

```bash
npm install @vocalbridgeai/sdk
```

```js
import { VocalBridge } from '@vocalbridgeai/sdk';

const vb = new VocalBridge({
  auth: { tokenUrl: '/api/voice-token' },
});

vb.on('transcript', ({ role, text }) => {
  console.log(`[${role}] ${text}`);
});

await vb.connect();
```

### React

```bash
npm install @vocalbridgeai/sdk @vocalbridgeai/react
```

```tsx
import { VocalBridgeProvider } from '@vocalbridgeai/react';
import { useVocalBridge, useTranscript } from '@vocalbridgeai/react';

function App() {
  return (
    <VocalBridgeProvider options={{ auth: { tokenUrl: '/api/voice-token' } }}>
      <VoiceChat />
    </VocalBridgeProvider>
  );
}

function VoiceChat() {
  const { state, connect, disconnect, toggleMicrophone } = useVocalBridge();
  const { transcript } = useTranscript();

  return (
    <div>
      <button onClick={state === 'disconnected' ? connect : disconnect}>
        {state === 'disconnected' ? 'Start' : 'End'}
      </button>
      {transcript.map((e, i) => <p key={i}>{e.role}: {e.text}</p>)}
    </div>
  );
}
```

### iOS

Add the package URL in Xcode:

```text
https://github.com/vocalbridgeai/sdk.git
```

Until the first Swift package release is tagged, use the `main` branch:

```swift
.package(url: "https://github.com/vocalbridgeai/sdk.git", branch: "main")
```

```swift
import VocalBridge

let vb = VocalBridge(options: .init(
  auth: .tokenURL(URL(string: "https://example.com/api/voice-token")!)
))

let subscription = vb.onEvent { event in
  if case .transcript(let entry) = event {
    print("[\(entry.role.rawValue)] \(entry.text)")
  }
}

try await vb.connect()
try await vb.sendAction("user_clicked_buy", payload: ["productId": "123"])
await vb.disconnect()

subscription.cancel()
```

## Authentication

Three auth strategies supported:

```js
// 1. API Key (prototyping only - exposes key to browser)
{ auth: { apiKey: 'vb_xxx' } }

// 2. Token URL (production - your backend proxies the request)
{ auth: { tokenUrl: '/api/voice-token' } }

// 3. Custom provider (maximum flexibility)
{ auth: { tokenProvider: async () => ({ url, token, room_name, ... }) } }
```

**Backend token endpoint** (recommended for production):

```js
// Node.js/Express
app.post('/api/voice-token', async (req, res) => {
  const response = await fetch('https://vocalbridgeai.com/api/v1/token', {
    method: 'POST',
    headers: {
      'X-API-Key': process.env.VOCAL_BRIDGE_API_KEY,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ participant_name: req.user?.name || 'User' }),
  });
  res.json(await response.json());
});
```

## Client Actions

Send and receive custom actions between your app and the voice agent:

```js
// Receive actions from agent
vb.on('agentAction', ({ action, payload }) => {
  if (action === 'show_product') displayProduct(payload);
});

// Send actions to agent
vb.sendAction('user_clicked_buy', { productId: '123' });
```

React:
```tsx
const { sendAction, onAction } = useAgentActions();

useEffect(() => {
  return onAction('show_product', (payload) => setProduct(payload));
}, [onAction]);
```

## AI Agent Integration

Connect your existing AI agent to the Vocal Bridge voice agent:

```js
// Automatic mode - SDK handles the response flow
vb.onAIAgentQuery(async (query) => {
  return await myAgent.ask(query); // Return value auto-sent back
});
```

React:
```tsx
useAIAgent({
  onQuery: async (query) => await myAgent.ask(query),
});
```

## API Reference

See individual package READMEs:
- [`@vocalbridgeai/sdk` API](packages/sdk/README.md)
- [`@vocalbridgeai/react` API](packages/react/README.md)
- [`VocalBridge` iOS API](packages/ios/README.md)

## Examples

- [Vanilla JS](examples/vanilla/) - Basic HTML + JS integration
- [React Basic](examples/react-basic/) - React app with transcript and actions

## Development

```bash
npm install
npm run build
npm test
swift test
```

## License

Apache-2.0
