import Foundation

/// The moves that reverse one operation, applied in order.
public struct UndoRecord: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let current: URL
        public let original: URL
    }

    public let name: String
    public let steps: [Step]
}

public struct UndoHistory {
    private var records: [UndoRecord] = []
    private let limit = 50

    public init() {}

    public var nextName: String? { records.last?.name }

    public mutating func push(_ record: UndoRecord) {
        records.append(record)
        if records.count > limit { records.removeFirst() }
    }

    public mutating func pop() -> UndoRecord? { records.popLast() }
}
