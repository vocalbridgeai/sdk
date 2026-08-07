import AVFoundation
import Foundation
@preconcurrency import LiveKit

public final class VocalBridge: NSObject, @unchecked Sendable {
    public typealias EventHandler = @Sendable (VocalBridgeEvent) -> Void
    public typealias AIAgentQueryHandler = @Sendable (_ query: String) async throws -> String

    private let options: VocalBridgeOptions
    private let tokenFetcher: TokenFetcher
    private let lock = NSRecursiveLock()
    private let transcriptAccumulator = TranscriptAccumulator()

    private var _room: Room?
    private var _state: ConnectionState = .disconnected
    private var _agentMode: String?
    private var _roomName: String?
    private var _participantIdentity: String?
    private var _isMicrophoneEnabled = false
    private var reconnectAttempts = 0
    private var eventHandlers: [UUID: EventHandler] = [:]
    private var aiAgentQueryHandler: (id: UUID, handler: AIAgentQueryHandler)?

    public init(options: VocalBridgeOptions, urlSession: URLSession = .shared) {
        self.options = options
        self.tokenFetcher = TokenFetcher(
            auth: options.auth,
            participantName: options.participantName,
            sessionID: options.sessionID,
            urlSession: urlSession
        )
        super.init()
    }

    public var state: ConnectionState {
        read { _state }
    }

    public var isMicrophoneEnabled: Bool {
        read { _isMicrophoneEnabled }
    }

    public var transcript: [TranscriptEntry] {
        read { transcriptAccumulator.getAll() }
    }

    public var agentMode: String? {
        read { _agentMode }
    }

    public var roomName: String? {
        read { _roomName }
    }

    public var participantIdentity: String? {
        read { _participantIdentity }
    }

    public var room: Room? {
        read { _room }
    }

    public func connect() async throws {
        let currentState = state
        guard currentState == .disconnected || currentState == .reconnecting else {
            log("Already connected or connecting")
            return
        }

        try await performConnect()
    }

    public func disconnect() async {
        guard state != .disconnected else { return }
        setState(.disconnecting)

        let existingRoom = write { () -> Room? in
            let room = _room
            _room = nil
            return room
        }

        if let existingRoom {
            await existingRoom.disconnect()
        }

        setMicrophoneState(false)
        setState(.disconnected)
    }

    public func setMicrophoneEnabled(_ enabled: Bool) async throws {
        guard let room else {
            throw VocalBridgeError("Not connected", code: .connectionFailed)
        }

        if enabled {
            let granted = await LiveKitSDK.ensureDeviceAccess(for: [.audio])
            guard granted else {
                let error = VocalBridgeError("Microphone access denied", code: .microphoneError)
                emit(.error(error))
                throw error
            }
        }

        do {
            _ = try await room.localParticipant.setMicrophone(enabled: enabled)
            setMicrophoneState(enabled)
        } catch {
            let wrapped = VocalBridgeError("Microphone update failed", code: .microphoneError, cause: error)
            emit(.error(wrapped))
            throw wrapped
        }
    }

    public func toggleMicrophone() async throws {
        try await setMicrophoneEnabled(!isMicrophoneEnabled)
    }

    public func sendAction(_ action: String, payload: [String: JSONValue] = [:]) async throws {
        guard let room else {
            throw VocalBridgeError("Not connected - cannot send action", code: .dataChannelError)
        }

        do {
            let data = try VocalBridgeDataChannel.encodeAction(action, payload: payload)
            let options = DataPublishOptions(
                name: nil,
                destinationIdentities: [Participant.Identity](),
                topic: VocalBridgeConstants.dataChannelTopic,
                reliable: true
            )
            try await room.localParticipant.publish(data: data, options: options)
        } catch let error as VocalBridgeError {
            emit(.error(error))
            throw error
        } catch {
            let wrapped = VocalBridgeError("Failed to send data channel action", code: .dataChannelError, cause: error)
            emit(.error(wrapped))
            throw wrapped
        }
    }

    public func sendAIAgentResponse(turnID: String, response: String) async throws {
        try await sendAction(
            VocalBridgeProtocolAction.agentResponse.rawValue,
            payload: [
                "response": .string(response.vb_limited(to: VocalBridgeConstants.maxProtocolTextLength)),
                "turn_id": .string(turnID),
            ]
        )
    }

    @discardableResult
    public func onAIAgentQuery(_ handler: @escaping AIAgentQueryHandler) -> VocalBridgeSubscription {
        let id = UUID()
        write {
            aiAgentQueryHandler = (id, handler)
        }
        return VocalBridgeSubscription { [weak self] in
            self?.write {
                if self?.aiAgentQueryHandler?.id == id {
                    self?.aiAgentQueryHandler = nil
                }
            }
        }
    }

    public func clearTranscript() {
        write {
            transcriptAccumulator.clear()
        }
    }

    @discardableResult
    public func onEvent(_ handler: @escaping EventHandler) -> VocalBridgeSubscription {
        let id = UUID()
        write {
            eventHandlers[id] = handler
        }
        return VocalBridgeSubscription { [weak self] in
            self?.write {
                self?.eventHandlers[id] = nil
            }
        }
    }

    public func events() -> AsyncStream<VocalBridgeEvent> {
        AsyncStream { continuation in
            let subscription = onEvent { event in
                continuation.yield(event)
            }
            continuation.onTermination = { _ in
                subscription.cancel()
            }
        }
    }

    private func performConnect() async throws {
        setState(.connecting)

        do {
            log("Fetching token...")
            let token = try await tokenFetcher.fetch()
            guard let connectionURL = token.connectionURL else {
                throw VocalBridgeError("Token response missing connection URL", code: .tokenFetchFailed)
            }

            write {
                _agentMode = token.agentMode
                _roomName = token.roomName
                _participantIdentity = token.participantIdentity
            }

            let nextRoom = makeRoom()
            write {
                _room = nextRoom
            }

            log("Connecting...")
            try await nextRoom.connect(url: connectionURL, token: token.token)
            setState(.waitingForAgent)

            if nextRoom.remoteParticipants.values.contains(where: { self.isAgentParticipant($0) }) {
                setState(.connected)
            }

            log("Starting microphone...")
            try await setMicrophoneEnabled(true)

            write {
                reconnectAttempts = 0
            }
            log("Connected successfully")
        } catch let error as VocalBridgeError {
            await cleanupAfterFailedConnect()
            emit(.error(error))
            throw error
        } catch {
            await cleanupAfterFailedConnect()
            let wrapped = VocalBridgeError("Connection failed", code: .connectionFailed, cause: error)
            emit(.error(wrapped))
            throw wrapped
        }
    }

    private func makeRoom() -> Room {
        let roomOptions = RoomOptions(
            defaultAudioCaptureOptions: makeAudioCaptureOptions(),
            adaptiveStream: true,
            dynacast: true
        )
        return Room(delegate: self, roomOptions: roomOptions)
    }

    private func makeAudioCaptureOptions() -> AudioCaptureOptions {
        let defaults = options.audioCaptureDefaults
        return AudioCaptureOptions(
            echoCancellation: defaults?.echoCancellation ?? AudioCaptureOptions.defaultEchoCancellation,
            autoGainControl: defaults?.autoGainControl ?? AudioCaptureOptions.defaultAutoGainControl,
            noiseSuppression: defaults?.noiseSuppression ?? AudioCaptureOptions.defaultNoiseSuppression
        )
    }

    private func cleanupAfterFailedConnect() async {
        let failedRoom = write { () -> Room? in
            let room = _room
            _room = nil
            return room
        }
        if let failedRoom {
            await failedRoom.disconnect()
        }
        setMicrophoneState(false)
        setState(.disconnected)
    }

    private func handleDataChannelMessage(_ data: Data) {
        guard let message = VocalBridgeDataChannel.decodeMessage(data) else { return }

        switch message.action {
        case VocalBridgeProtocolAction.heartbeat.rawValue:
            let heartbeat = HeartbeatPayload(
                timestamp: message.payload["timestamp"]?.numberValue ?? Date().timeIntervalSince1970 * 1000,
                agentIdentity: message.payload["agent_identity"]?.stringValue ?? "unknown"
            )
            emit(.heartbeat(heartbeat))

            if options.autoAckHeartbeat {
                Task { [weak self] in
                    try? await self?.sendAction(
                        VocalBridgeProtocolAction.heartbeatAck.rawValue,
                        payload: ["timestamp": .number(heartbeat.timestamp)]
                    )
                }
            }

        case VocalBridgeProtocolAction.sendTranscript.rawValue:
            guard let roleValue = message.payload["role"]?.stringValue,
                  let role = TranscriptEntry.Role(rawValue: roleValue),
                  let text = message.payload["text"]?.stringValue
            else {
                return
            }

            let timestamp = Date(
                timeIntervalSince1970: (message.payload["timestamp"]?.numberValue ?? Date().timeIntervalSince1970 * 1000) / 1000
            )
            let entry = TranscriptEntry(
                role: role,
                text: text.vb_limited(to: VocalBridgeConstants.maxProtocolTextLength),
                timestamp: timestamp
            )
            write {
                transcriptAccumulator.add(entry)
            }
            emit(.transcript(entry))

        case VocalBridgeProtocolAction.queryAgent.rawValue:
            guard let rawQuery = message.payload["query"]?.stringValue,
                  let turnID = message.payload["turn_id"]?.stringValue
            else {
                return
            }

            let query = rawQuery.vb_limited(to: VocalBridgeConstants.maxProtocolTextLength)
            let aiQuery = AIAgentQuery(query: query, turnID: turnID)
            let handler = read { aiAgentQueryHandler?.handler }

            if let handler {
                Task { [weak self] in
                    do {
                        let response = try await handler(query)
                        try await self?.sendAIAgentResponse(turnID: turnID, response: response)
                    } catch {
                        let wrapped = VocalBridgeError(
                            "AI Agent query handler failed",
                            code: .dataChannelError,
                            cause: error
                        )
                        self?.emit(.error(wrapped))
                    }
                }
            }

            emit(.aiAgentQuery(aiQuery))

        case VocalBridgeProtocolAction.heartbeatAck.rawValue,
            VocalBridgeProtocolAction.agentResponse.rawValue:
            break

        default:
            emit(.agentAction(AgentAction(action: message.action, payload: message.payload)))
        }
    }

    private func isAgentParticipant(_ participant: RemoteParticipant) -> Bool {
        if participant.isAgent {
            return true
        }
        guard let identity = participant.identity?.stringValue else {
            return false
        }
        return identity != participantIdentity &&
            (identity.hasPrefix("agent-") || identity.hasPrefix("vb-agent-"))
    }

    private func handleUnexpectedDisconnect() async {
        let shouldReconnect = write { () -> Bool in
            guard reconnectAttempts < options.maxReconnectAttempts else {
                return false
            }
            reconnectAttempts += 1
            return true
        }

        guard shouldReconnect else {
            setMicrophoneState(false)
            write {
                _room = nil
            }
            setState(.disconnected)
            emit(.error(VocalBridgeError("Reconnection failed after max attempts", code: .reconnectFailed)))
            return
        }

        setState(.reconnecting)
        log("Reconnecting...")

        let delay = UInt64(max(0, options.reconnectDelay) * 1_000_000_000)
        try? await Task.sleep(nanoseconds: delay)
        try? await connect()
    }

    private func setState(_ nextState: ConnectionState) {
        let changed = write { () -> Bool in
            guard _state != nextState else { return false }
            _state = nextState
            return true
        }
        guard changed else { return }
        log("State: \(nextState.rawValue)")
        emit(.connectionStateChanged(nextState))
    }

    private func setMicrophoneState(_ enabled: Bool) {
        let changed = write { () -> Bool in
            guard _isMicrophoneEnabled != enabled else { return false }
            _isMicrophoneEnabled = enabled
            return true
        }
        if changed {
            emit(.microphoneChanged(enabled))
        }
    }

    private func emit(_ event: VocalBridgeEvent) {
        let handlers = read { Array(eventHandlers.values) }
        for handler in handlers {
            handler(event)
        }
    }

    @discardableResult
    private func read<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    @discardableResult
    private func write<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private func log(_ message: String) {
        guard options.debug else { return }
        print("[VocalBridge] \(message)")
    }
}

extension VocalBridge: RoomDelegate {
    public func roomDidConnect(_ room: Room) {
        log("LiveKit room connected")
    }

    public func room(_ room: Room, participantDidConnect participant: RemoteParticipant) {
        if state == .waitingForAgent && isAgentParticipant(participant) {
            setState(.connected)
        }
    }

    public func room(_: Room, didStartReconnectWithMode _: ReconnectMode) {
        setState(.reconnecting)
    }

    public func roomDidReconnect(_: Room) {
        setState(.connected)
    }

    public func room(_ room: Room, didDisconnectWithError error: LiveKitError?) {
        guard read({ _room.map { $0 === room } ?? false }) else { return }
        setMicrophoneState(false)
        guard state != .disconnecting else { return }
        if let error {
            emit(.error(VocalBridgeError("Room disconnected", code: .connectionFailed, cause: error)))
        }
        Task { [weak self] in
            await self?.handleUnexpectedDisconnect()
        }
    }

    public func room(_ room: Room, didFailToConnectWithError error: LiveKitError?) {
        let wrapped = VocalBridgeError(
            "Failed to connect to voice session",
            code: .connectionFailed,
            cause: error
        )
        emit(.error(wrapped))
    }

    public func room(
        _ room: Room,
        participant: RemoteParticipant?,
        didReceiveData data: Data,
        forTopic topic: String,
        encryptionType: EncryptionType
    ) {
        guard topic == VocalBridgeConstants.dataChannelTopic else { return }
        handleDataChannelMessage(data)
    }
}

private extension String {
    func vb_limited(to maxLength: Int) -> String {
        guard count > maxLength else { return self }
        return String(prefix(maxLength))
    }
}
