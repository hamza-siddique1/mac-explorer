import Foundation

/// Back/forward history of one tab.
public struct NavigationHistory: Equatable, Sendable {
    public private(set) var current: URL
    private var backStack: [URL] = []
    private var forwardStack: [URL] = []

    public init(_ start: URL) {
        current = start.standardizedFileURL
    }

    public var canGoBack: Bool { !backStack.isEmpty }
    public var canGoForward: Bool { !forwardStack.isEmpty }
    public var canGoUp: Bool { current.path != "/" }

    public mutating func visit(_ url: URL) {
        let url = url.standardizedFileURL
        guard url.path != current.path else { return }
        backStack.append(current)
        forwardStack.removeAll()
        current = url
    }

    @discardableResult
    public mutating func goBack() -> Bool {
        guard let previous = backStack.popLast() else { return false }
        forwardStack.append(current)
        current = previous
        return true
    }

    @discardableResult
    public mutating func goForward() -> Bool {
        guard let next = forwardStack.popLast() else { return false }
        backStack.append(current)
        current = next
        return true
    }

    @discardableResult
    public mutating func goUp() -> Bool {
        guard canGoUp else { return false }
        visit(current.deletingLastPathComponent())
        return true
    }
}
