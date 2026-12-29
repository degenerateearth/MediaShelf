#if os(iOS)
import SwiftUI
import AVFoundation
import ImageIO

private struct DriveKey: EnvironmentKey {
    static let defaultValue: Access? = nil
}

extension EnvironmentValues {
    var driveAccess: Access? {
        get { self[DriveKey.self] }
        set { self[DriveKey.self] = newValue }
    }
}

enum Artwork {
    static func load(_ film: Film, _ scope: Access) async -> UIImage? {
        if let saved = SavedCover.read(scope, film), let image = UIImage(data: saved.bytes) { return image }
        let file = scope.root.appendingPathComponent(film.id)
        let cacheKey = film.id as NSString
        if let image = scope.cache.object(forKey: cacheKey) { return image }
        let image = await Task.detached(priority: .utility) { () -> UIImage? in
            let directory = file.deletingLastPathComponent()
            let names = ["poster.jpg", "poster.jpeg", "poster.png", "folder.jpg", "cover.jpg"]
            var urls = ["jpg","png","jpeg"].map { file.deletingPathExtension().appendingPathExtension($0) }
            urls += names.map { directory.appendingPathComponent($0) }
            if film.tv && directory.pathComponents.count > scope.root.pathComponents.count {
                urls += names.map { directory.deletingLastPathComponent().appendingPathComponent($0) }
            }
            for url in urls {
                guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey]),
                      values.isRegularFile == true, values.isSymbolicLink != true else { continue }
                if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                   let poster = thumbnail(source) { return poster }
            }
            if !film.unsupported, let items = try? await AVURLAsset(url: file).load(.commonMetadata) {
                for item in items where item.commonKey == .commonKeyArtwork {
                    if let data = try? await item.load(.dataValue),
                       let source = CGImageSourceCreateWithData(data as CFData, nil),
                       let poster = thumbnail(source) { return poster }
                }
            }
            return nil
        }.value
        if let image { scope.cache.setObject(image, forKey: cacheKey) }
        return image
    }

    static func thumbnail(_ source: CGImageSource) -> UIImage? {
        let settings: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 720]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }
}
#endif
