import Foundation

/// Saves one value to a file. A missing or damaged file reads as nil.
public struct JSONStore<Value: Codable> {
    public let file: URL

    public init(file: URL) { self.file = file }

    public func load() -> Value? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    public func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: file, options: .atomic)
    }
}
