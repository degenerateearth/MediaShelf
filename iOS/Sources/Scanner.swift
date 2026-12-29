#if os(iOS) || SCAN_TEST
import Foundation

struct Scan {
    var files: [Film] = []
    var incomplete = false

    static func read(_ root: URL) throws -> Scan {
        let manager = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .isReadableKey]
        let parser = FilenameParser()
        var result = Scan()
        _ = try manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        guard let paths = manager.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                            options: [.skipsHiddenFiles, .skipsPackageDescendants],
                                            errorHandler: { _, _ in result.incomplete = true; return true })
        else { throw CocoaError(.fileReadUnknown) }
        for case let url as URL in paths {
            do {
                let values = try url.resourceValues(forKeys: keys)
                if values.isSymbolicLink == true || url.lastPathComponent == "MediaShelf Data" {
                    paths.skipDescendants()
                    continue
                }
                let ext = url.pathExtension.lowercased()
                guard values.isRegularFile == true, ["mp4","m4v","mov","mkv"].contains(ext) else { continue }
                guard values.isReadable != false else { result.incomplete = true; continue }
                let parsed = parser.parse(url: url)
                let path = url.pathComponents.dropFirst(root.pathComponents.count).joined(separator: "/")
                let title = parsed.title.isEmpty ? url.deletingPathExtension().lastPathComponent : parsed.title
                let size = ByteCountFormatter.string(fromByteCount: Int64(values.fileSize ?? 0), countStyle: .file)
                result.files.append(Film(id: path, title: title,
                    info: ext.uppercased() + " · " + size + (parsed.year.map { " · \($0)" } ?? ""),
                    season: parsed.seasonNumber ?? 0, episode: parsed.episodeNumber ?? 0,
                    art: title.utf8.reduce(0) { ($0 + Int($1)) % 5 }, subtitle: parsed.episodeTitle))
            } catch { result.incomplete = true }
        }
        result.files.sort { ($0.title, $0.season, $0.episode, $0.id) < ($1.title, $1.season, $1.episode, $1.id) }
        return result
    }
}
#endif
