import Foundation

extension FileOperations {
    /// What dropping `sources` on `folder` should do, or nil if the drop is not allowed.
    /// Moves within a drive and copies between drives; `forceCopy` is the Option key.
    public func dropMode(for sources: [URL], to folder: URL, forceCopy: Bool) -> TransferMode? {
        guard !sources.isEmpty else { return nil }
        if sources.contains(where: { FileSystem.isDirectory($0) && FileSystem.isFolder(folder, inside: $0) }) {
            return nil
        }
        if forceCopy || !sources.allSatisfy({ isSameVolume($0, folder) }) { return .copy }
        // Moving items to where they already are does nothing.
        let allThere = sources.allSatisfy { FileSystem.isSameItem($0.deletingLastPathComponent(), folder) }
        return allThere ? nil : .move
    }
}
