import Foundation
import UniformTypeIdentifiers

public enum DirectoryLoader {
    private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .isHiddenKey, .isSymbolicLinkKey,
        .fileSizeKey, .contentModificationDateKey,
    ]

    /// Reads the direct contents of a folder. Safe to call off the main thread.
    public static func load(_ folder: URL, includeHidden: Bool) throws -> [FileItem] {
        // Resolve a symlinked folder so that listing it works, but keep child paths under the given URL.
        let urls = try FileManager.default.contentsOfDirectory(
            at: folder.resolvingSymlinksInPath(), includingPropertiesForKeys: keys, options: [])
        var typeNames: [String: String] = [:]

        return urls.compactMap { resolved in
            let name = resolved.lastPathComponent
            let values = try? resolved.resourceValues(forKeys: Set(keys))
            let isHidden = values?.isHidden ?? name.hasPrefix(".")
            if isHidden && !includeHidden { return nil }

            var isDirectory = values?.isDirectory ?? false
            if values?.isSymbolicLink == true {
                var target: ObjCBool = false
                if FileManager.default.fileExists(atPath: resolved.path, isDirectory: &target) {
                    isDirectory = target.boolValue
                }
            }
            let isFolder = isDirectory && !(values?.isPackage ?? false)

            let ext = resolved.pathExtension.lowercased()
            let type: String
            if isFolder {
                type = "File folder"
            } else if let cached = typeNames[ext] {
                type = cached
            } else {
                type = typeName(forExtension: ext)
                typeNames[ext] = type
            }

            return FileItem(
                url: folder.appendingPathComponent(name, isDirectory: isFolder),
                name: name,
                isFolder: isFolder,
                isHidden: isHidden,
                size: isFolder ? nil : values?.fileSize.map(Int64.init),
                modified: values?.contentModificationDate,
                type: type)
        }
    }

    static func typeName(forExtension ext: String) -> String {
        if ext.isEmpty { return "File" }
        if let type = UTType(filenameExtension: ext), !type.isDynamic,
           let description = type.localizedDescription {
            return description
        }
        return "\(ext.uppercased()) file"
    }
}
