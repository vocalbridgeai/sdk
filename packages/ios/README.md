# VocalBridge iOS SDK

Native Swift SDK for connecting iOS apps to Vocal Bridge voice agents.

## Installation

Add the package URL in Xcode:

```text
https://github.com/vocalbridgeai/sdk.git
```

Select the `VocalBridge` product.

Until the first Swift package release is tagged, use the `main` branch in `Package.swift`:

```swift
.package(url: "https://github.com/vocalbridgeai/sdk.git", branch: "main")
```

## Permissions

Add a microphone usage description to your app target:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Voice conversations require microphone access.</string>
```

## Quick Start

```swift
import VocalBridge

let vb = VocalBridge(options: .init(
    auth: .tokenURL(URL(string: "https://example.com/api/voice-token")!),
    participantName: "User",
    debug: true
))

let subscription = vb.onEvent { event in
    switch event {
    case .transcript(let entry):
        print("[\(entry.role.rawValue)] \(entry.text)")
    case .agentAction(let action):
        print("Action:", action.action, action.payload)
    default:
        break
    }
}

try await vb.connect()
try await vb.sendAction("user_clicked_buy", payload: ["productId": "123"])
try await vb.toggleMicrophone()
await vb.disconnect()

subscription.cancel()
```

## SwiftUI

`VocalBridgeModel` mirrors the React SDK's ergonomic surface for app state.

```swift
import SwiftUI
import VocalBridge

struct VoiceView: View {
    @StateObject private var voice = VocalBridgeModel(options: .init(
        auth: .tokenURL(URL(string: "https://example.com/api/voice-token")!)
    ))

    var body: some View {
        VStack {
            Button(voice.state == .disconnected ? "Start" : "End") {
                Task {
                    if voice.state == .disconnected {
                        try await voice.connect()
                    } else {
                        await voice.disconnect()
                    }
                }
            }

            List(voice.transcript) { entry in
                Text("\(entry.role.rawValue): \(entry.text)")
            }
        }
    }
}
```

## Authentication

The iOS SDK supports the same auth strategies as the JavaScript SDK:

```swift
// API key auth, useful for prototypes only.
.apiKey("vb_xxx", agentID: "optional-agent-id")

// Recommended: your backend proxies token creation.
.tokenURL(URL(string: "https://example.com/api/voice-token")!)

// Maximum flexibility.
.tokenProvider {
    TokenResponse(
        url: liveKitURL,
        token: liveKitToken,
        roomName: roomName,
        participantIdentity: identity,
        expiresIn: 3600
    )
}
```

## API Surface

Core client:

- `connect()` / `disconnect()`
- `setMicrophoneEnabled(_:)` / `toggleMicrophone()`
- `sendAction(_:payload:)`
- `sendAIAgentResponse(turnID:response:)`
- `onAIAgentQuery(_:)`
- `onEvent(_:)` and `events()`
- `clearTranscript()`

Readable state:

- `state`
- `isMicrophoneEnabled`
- `transcript`
- `agentMode`
- `roomName`
- `participantIdentity`
- `room`

Events:

- `connectionStateChanged`
- `transcript`
- `agentAction`
- `heartbeat`
- `aiAgentQuery`
- `microphoneChanged`
- `error`

## Validation

Run the Swift tests from the repository root:

```bash
swift test
```
