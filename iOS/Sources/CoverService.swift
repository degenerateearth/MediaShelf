#if os(iOS) || COVER_TEST
import Foundation

struct Match: Identifiable, Codable {
    let title: String
    let image: URL
    let source: URL
    let credit: String
    var id: String { image.absoluteString }
}

enum CoverService {
    struct Hit: Decodable {
        struct Show: Decodable {
            struct Image: Decodable { let medium: URL? }
            let name: String
            let premiered: String?
            let language: String?
            let url: URL
            let image: Image?
        }
        let show: Show
    }
    struct Commons: Decodable {
        struct Query: Decodable {
            struct Page: Decodable {
                struct Info: Decodable {
                    struct Meta: Decodable { let value: String }
                    let thumburl: URL?
                    let descriptionurl: URL?
                    let extmetadata: [String:Meta]?
                }
                let title: String
                let imageinfo: [Info]?
            }
            let pages: [Page]?
        }
        let query: Query?
    }

    static func safe(_ url: URL, _ domain: String) -> Bool {
        url.scheme == "https" && url.host == domain && url.user == nil && url.password == nil && url.port == nil
    }

    static func endpoint(_ text: String, tv: Bool) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = tv ? "api.tvmaze.com" : "commons.wikimedia.org"
        parts.path = tv ? "/search/shows" : "/w/api.php"
        let fields = tv ? ["q":text] : [
            "action":"query", "format":"json", "formatversion":"2", "generator":"search",
            "gsrnamespace":"6", "gsrsearch":text, "gsrlimit":"12", "prop":"imageinfo",
            "iiprop":"url|extmetadata", "iiurlwidth":"500", "iiextmetadatafilter":"LicenseShortName"
        ]
        parts.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }

    static func decode(_ data: Data, tv: Bool) throws -> [Match] {
        let decoder = JSONDecoder()
        if tv {
            return try decoder.decode([Hit].self, from: data).compactMap { hit in
                let show = hit.show
                guard let image = show.image?.medium, safe(image, "static.tvmaze.com"),
                      safe(show.url, "www.tvmaze.com") else { return nil }
                let year = show.premiered.map { String($0.prefix(4)) } ?? "Undated"
                return Match(title: [show.name, year, show.language ?? ""].joined(separator: " · "),
                             image: image, source: show.url, credit: "TVmaze · CC BY-SA 4.0 data")
            }
        }
        let pages = try decoder.decode(Commons.self, from: data).query?.pages ?? []
        return pages.compactMap { page in
            guard let info = page.imageinfo?.first, let url = info.thumburl,
                  let source = info.descriptionurl, safe(source, "commons.wikimedia.org"),
                  safe(url, "upload.wikimedia.org"),
                  let license = info.extmetadata?["LicenseShortName"]?.value,
                  ["Public domain","CC0","CC0 1.0"].contains(license) else { return nil }
            return Match(title: page.title, image: url, source: source, credit: "Wikimedia Commons · " + license)
        }
    }
}
#endif

#if os(iOS)
import CryptoKit
import UIKit
import ImageIO

final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

enum CoverNetwork {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }()
    enum Failure: Error { case limited, invalid }
    static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.setValue("MediaShelf/0.2 (https://github.com/degenerateearth/MediaShelf)", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await session.bytes(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 429 { throw Failure.limited }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.invalid }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 5_000_000 else { throw Failure.invalid }
            data.append(byte)
        }
        return data
    }
}

struct SavedCover: Codable {
    let bytes: Data
    let match: Match?

    static func file(_ scope: Access, _ film: Film) -> URL {
        let key = scope.root.path + "\u{0}" + film.coverKey
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return URL.cachesDirectory.appendingPathComponent("cover-" + name)
    }
    static func read(_ scope: Access, _ film: Film) -> SavedCover? {
        guard let data = try? Data(contentsOf: file(scope, film)) else { return nil }
        return try? PropertyListDecoder().decode(Self.self, from: data)
    }
    func save(_ scope: Access, _ film: Film) throws {
        try PropertyListEncoder().encode(self).write(to: Self.file(scope, film),
                                                    options: [.atomic, .completeFileProtection])
    }
    static func prepare(_ data: Data) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = Artwork.thumbnail(source), let jpeg = image.jpegData(compressionQuality: 0.9)
        else { throw CoverNetwork.Failure.invalid }
        return jpeg
    }
}
#endif
