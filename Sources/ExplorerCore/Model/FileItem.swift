import Foundation

/// One row in a folder listing.
public struct FileItem: Equatable, Sendable {
    public let url: URL
    public let name: String
    /// True for folders that can be browsed into. Packages such as `.app` count as files.
    public let isFolder: Bool
    public let isHidden: Bool
    /// Size in bytes; nil for folders.
    public let size: Int64?
    public let modified: Date?
    public let type: String

    public init(url: URL, name: String, isFolder: Bool, isHidden: Bool = false,
                size: Int64? = nil, modified: Date? = nil, type: String = "") {
        self.url = url
        self.name = name
        self.isFolder = isFolder
        self.isHidden = isHidden
        self.size = size
        self.modified = modified
        self.type = type
    }
}
