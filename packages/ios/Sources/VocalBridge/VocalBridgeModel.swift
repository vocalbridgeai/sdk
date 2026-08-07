#if canImport(Combine)
import Combine
import Foundation

@MainActor
public final class VocalBridgeModel: ObservableObject {
    @Published public private(set) var state: ConnectionState
    @Published public private(set) var isMicrophoneEnabled: Bool
    @Published public private(set) var transcript: [TranscriptEntry]
    @Published public private(set) var agentMode: String?
    @Published public private(set) var error: VocalBridgeError?
    @Published public private(set) var lastAction: AgentAction?
    @Published public private(set) var pendingQuery: AIAgentQuery?

    public let client: VocalBridge

    private var eventSubscription: VocalBridgeSubscription?
    private var actionHandlers: [String: [UUID: @MainActor @Sendable ([String: JSONValue]) -> Void]] = [:]

    public init(options: VocalBridgeOptions) {
        let client = VocalBridge(options: options)
        self.client = client
        self.state = client.state
        self.isMicrophoneEnabled = client.isMicrophoneEnabled
        self.transcript = client.transcript
        self.agentMode = client.agentMode

        self.eventSubscription = client.onEvent { [weak self] event in
            Task { @MainActor in
                self?.apply(event)
            }
        }
    }

    deinit {
        eventSubscription?.cancel()
    }

    public func connect() async throws {
        error = nil
        try await client.connect()
    }

    public func disconnect() async {
        await client.disconnect()
    }

    public func setMicrophoneEnabled(_ enabled: Bool) async throws {
        try await client.setMicrophoneEnabled(enabled)
    }

    public func toggleMicrophone() async throws {
        try await client.toggleMicrophone()
    }

    public func sendAction(_ action: String, payload: [String: JSONValue] = [:]) async throws {
        try await client.sendAction(action, payload: payload)
    }

    public func respondToAIQuery(turnID: String, response: String) async throws {
        try await client.sendAIAgentResponse(turnID: turnID, response: response)
        if pendingQuery?.turnID == turnID {
            pendingQuery = nil
        }
    }

    @discardableResult
    public func onAction(
        _ actionName: String,
        handler: @escaping @MainActor @Sendable ([String: JSONValue]) -> Void
    ) -> VocalBridgeSubscription {
        let id = UUID()
        var handlers = actionHandlers[actionName] ?? [:]
        handlers[id] = handler
        actionHandlers[actionName] = handlers

        return VocalBridgeSubscription { [weak self] in
            Task { @MainActor in
                self?.actionHandlers[actionName]?[id] = nil
            }
        }
    }

    @discardableResult
    public func onAIAgentQuery(
        _ handler: @escaping @Sendable (_ query: String) async throws -> String
    ) -> VocalBridgeSubscription {
        client.onAIAgentQuery(handler)
    }

    public func clearTranscript() {
        client.clearTranscript()
        transcript = []
    }

    private func apply(_ event: VocalBridgeEvent) {
        switch event {
        case .connectionStateChanged(let nextState):
            state = nextState
            agentMode = client.agentMode
        case .transcript(let entry):
            transcript.append(entry)
        case .agentAction(let action):
            lastAction = action
            let handlers = actionHandlers[action.action].map { Array($0.values) } ?? []
            for handler in handlers {
                handler(action.payload)
            }
        case .heartbeat:
            break
        case .aiAgentQuery(let query):
            pendingQuery = query
        case .microphoneChanged(let enabled):
            isMicrophoneEnabled = enabled
        case .error(let nextError):
            error = nextError
        }
    }
}
#endif
