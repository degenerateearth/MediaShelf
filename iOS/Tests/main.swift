import Foundation

let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let fm = FileManager.default
defer { try? fm.removeItem(at: root) }
for path in ["Movies/Sundrift (2024).MOV", "TV/Estuary/Season 1/Estuary S01E10.mp4",
             "TV/Estuary/Season 1/Estuary S01E02 - Storm.m4v", "TV/Estuary/Estuary 2x01.mkv",
             ".hidden.mp4", "MediaShelf Data/cache.mp4", "ignored.txt"] {
    let url = root.appendingPathComponent(path)
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data([0]).write(to: url)
}
try fm.createSymbolicLink(at: root.appendingPathComponent("link.mp4"),
                          withDestinationURL: root.appendingPathComponent("Movies/Sundrift (2024).MOV"))
let scan = try Scan.read(root)
precondition(scan.files.count == 4)
precondition(scan.files.filter(\.tv).map(\.episode) == [2,10,1])
precondition(scan.files.first?.subtitle == "Storm")
precondition(scan.files[2].unsupported)
precondition(scan.files[3].info.contains("2024"))
precondition((try? Scan.read(root.appendingPathComponent("absent"))) == nil)
print("Scanner passed")
