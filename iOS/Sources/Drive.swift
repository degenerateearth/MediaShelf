#if os(iOS)
import SwiftUI
import AVKit

// Retained through scanning and the entire player presentation.
final class Access {
    let root: URL
    let cache = NSCache<NSString, UIImage>()
    let history: String
    init?(_ url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return nil }
        root = url
        cache.countLimit = 36
        history = "history." + url.path
    }
    deinit { root.stopAccessingSecurityScopedResource() }

    func scan() throws -> Scan {
        var error: NSError?
        var outcome: Result<Scan, Error>?
        NSFileCoordinator().coordinate(readingItemAt: root, options: [], error: &error) { url in
            outcome = Result { try Scan.read(url) }
        }
        if let error { throw error }
        guard let outcome else { throw CocoaError(.fileReadUnknown) }
        return try outcome.get()
    }
}

extension Shelf {
    func choose() {
        if !busy { picker = true }
    }
    func restore() {
        guard access == nil, let data = UserDefaults.standard.data(forKey: "folder") else { return }
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: data, options: [.withoutUI],
                              relativeTo: nil, bookmarkDataIsStale: &stale)
            connect(url)
        } catch { note = "Reconnect your drive and choose its folder again." }
    }
    func disconnect() {
        access = nil
        selected = nil
        films = []
        progress = [:]
        drive = ""
        note = ""
        busy = false
        UserDefaults.standard.removeObject(forKey: "folder")
    }
    func connect(_ url: URL) {
        guard let scope = Access(url) else {
            note = "Access expired. Choose the folder again in Files."
            return
        }
        access = scope
        drive = url.lastPathComponent
        selected = nil
        films = []
        filter = "All"
        loadProgress()
        refresh()
    }
    func loadProgress() {
        guard let access else { return }
        progress = UserDefaults.standard.dictionary(forKey: access.history) as? [String:Int] ?? [:]
        durations = UserDefaults.standard.dictionary(forKey: "duration." + access.history) as? [String:Int] ?? [:]
    }
    func refresh() {
        guard let scope = access, !busy else { return }
        busy = true
        selected = nil
        note = "Reading folder…"
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) {
                Result { try scope.scan() }
            }.value
            guard access === scope else { return }
            busy = false
            switch result {
            case .success(let scan):
                films = scan.files
                note = scan.incomplete ? "Some items were unreadable. Check the drive and refresh." : ""
                do {
                    let data = try scope.root.bookmarkData(options: .minimalBookmark,
                        includingResourceValuesForKeys: nil, relativeTo: nil)
                    UserDefaults.standard.set(data, forKey: "folder")
                } catch {
                    UserDefaults.standard.removeObject(forKey: "folder")
                    note = "Choose this folder again next time."
                }
            case .failure:
                films = []
                note = "Cannot read this folder. Reconnect and refresh or choose it again."
            }
        }
    }
    func play(_ film: Film) {
        guard let scope = access, !busy else { return }
        busy = true
        note = "Opening…"
        Task { @MainActor in
            defer { if access === scope { busy = false } }
            let url = scope.root.appendingPathComponent(film.id)
            let asset = AVURLAsset(url: url)
            do {
                guard try await asset.load(.isPlayable), !(try await asset.load(.hasProtectedContent))
                else { throw CocoaError(.fileReadUnknown) }
                guard access === scope, selected?.id == film.id else { return }
                note = ""
                player = Playback(scope: scope, film: film, asset: asset, resume: progress[film.id] ?? 0)
            } catch {
                if access === scope { note = "Cannot play this file. Check the drive, codec and file permissions." }
            }
        }
    }
}

final class Playback: Identifiable {
    let scope: Access
    let film: Film
    let engine: AVPlayer
    init(scope: Access, film: Film, asset: AVAsset, resume: Int) {
        self.scope = scope
        self.film = film
        engine = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        if resume > 0 { engine.seek(to: CMTime(seconds: Double(resume), preferredTimescale: 600)) }
    }
    func save(finished: Bool = false) {
        let time = engine.currentTime().seconds
        guard finished || (time.isFinite && time >= 1) else { return }
        let defaults = UserDefaults.standard
        if let duration = engine.currentItem?.duration.seconds, duration.isFinite, duration > 0 {
            let key = "duration." + scope.history
            var values = defaults.dictionary(forKey: key) as? [String:Int] ?? [:]
            values[film.id] = Int(duration)
            defaults.set(values, forKey: key)
        }
        var map = defaults.dictionary(forKey: scope.history) as? [String:Int] ?? [:]
        map[film.id] = finished ? nil : Int(time)
        defaults.set(map, forKey: scope.history)
    }
}

struct Cinema: View {
    let session: Playback
    @Environment(\.dismiss) var dismiss
    @State private var failed = false
    @State private var ended = false
    var body: some View {
        VStack {
            HStack {
                Button("Done") { dismiss() }
                Spacer()
                Text(session.film.title).lineLimit(1)
            }.padding()
            if failed {
                Text("Playback stopped. Reconnect the drive or try another codec.").padding()
            }
            VideoPlayer(player: session.engine)
        }
        .onAppear { session.engine.play() }
        .onDisappear {
            session.engine.pause()
            session.save(finished: ended)
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime,
                                                         object: session.engine.currentItem)) { _ in
            ended = true
            session.save(finished: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime,
                                                         object: session.engine.currentItem)) { _ in failed = true }
        .task {
            while !Task.isCancelled {
                if session.engine.currentItem?.status == .failed { failed = true; break }
                if session.engine.rate > 0 { ended = false; session.save() }
                do { try await Task.sleep(for: .seconds(3)) } catch { break }
            }
        }
    }
}
#endif
