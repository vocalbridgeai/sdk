import Foundation

public final class TranscriptAccumulator: @unchecked Sendable {
    private var entries: [TranscriptEntry] = []
    private let maxEntries: Int

    public init(maxEntries: Int = 5_000) {
        self.maxEntries = max(1, maxEntries)
    }

    public func add(_ entry: TranscriptEntry) {
        entries.append(entry)
        if entries.count > maxEntries {
            entries = Array(entries.suffix(maxEntries))
        }
    }

    public func getAll() -> [TranscriptEntry] {
        entries
    }

    public func clear() {
        entries.removeAll()
    }
}
