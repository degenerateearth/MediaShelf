import SwiftUI
#if os(iOS)
import UniformTypeIdentifiers
#endif

struct CoverPicker: View {
    let film: Film
    @Binding var choices: [String:Int]
    @State private var expanded = false
    @State private var text = ""
    @State private var status = ""
    @State private var samples: [String] = []
    #if os(iOS)
    @Environment(\.driveAccess) private var access
    @State private var matches: [Match] = []
    @State private var candidate: SavedCover?
    @State private var saved: SavedCover?
    @State private var importing = false
    @State private var operation: Task<Void, Never>?
    @State private var working = false
    #endif

    var provider: String { film.tv ? "TVmaze" : "Wikimedia Commons" }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(expanded ? "Close cover search" : "Find cover art") {
                expanded.toggle()
                if expanded {
                    text = film.title + (film.tv ? "" : " film poster")
                    samples = []
                    status = ""
                }
                #if os(iOS)
                operation?.cancel()
                working = false
                matches = []
                candidate = nil
                #endif
            }.foregroundColor(teal)
            #if os(iOS)
            if let match = saved?.match { attribution(match) }
            #endif
            if expanded {
                Text(film.tv ? "One cover for this series" : "Movie cover").font(.headline)
                #if os(iOS)
                Text("Only the text below goes to " + provider + " when you tap Search. Edit the title or add a year. No file, path or viewing history is attached.").font(.caption)
                #else
                Text("Offline demo • Fictional results only").font(.caption)
                #endif
                TextField("Public title", text: $text).padding(10).background(Color.black).cornerRadius(8)
                Button("Search " + provider) { search() }.foregroundColor(teal)
                if !status.isEmpty { Text(status).font(.caption) }
                #if os(iOS)
                nativeControls
                #else
                ForEach(samples, id: \.self) { item in
                    Button(item) {
                        choices[film.coverKey] = item == samples.first ? 1 : 2
                        status = "Sample cover applied"
                    }.foregroundColor(teal)
                }
                if choices[film.coverKey] != nil {
                    Button("Restore local art") {
                        choices[film.coverKey] = nil
                        status = "Local art restored"
                    }
                }
                #endif
            }
        }.padding(12).background(panel).cornerRadius(12)
        #if os(iOS)
        .onAppear { if let access { saved = SavedCover.read(access, film) } }
        .onDisappear { operation?.cancel() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            do {
                let url = try result.get()
                guard url.startAccessingSecurityScopedResource() else { throw CoverNetwork.Failure.invalid }
                defer { url.stopAccessingSecurityScopedResource() }
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                guard let data = try handle.read(upToCount: 20_000_001), data.count <= 20_000_000
                else { throw CoverNetwork.Failure.invalid }
                candidate = SavedCover(bytes: try SavedCover.prepare(data), match: nil)
                status = "Review your image below."
            } catch { status = "Choose a readable image under 20 MB." }
        }
        #endif
    }

    func search() {
        samples = []
        guard !text.isEmpty, text.count <= 160, !text.contains("/"), !text.contains("\\") else {
            status = "Enter a short title without a path."
            return
        }
        #if os(iOS)
        let request = CoverService.endpoint(text, tv: film.tv)
        matches = []
        candidate = nil
        run {
            let data = try await CoverNetwork.fetch(request)
            try Task.checkCancellation()
            matches = try CoverService.decode(data, tv: film.tv)
            status = matches.isEmpty ? "No eligible covers. Try a different title or Files." : "Tap a match to download its preview."
        }
        #else
        samples = [text + " (2018)", text + " (2024)"]
        status = "Choose a sample match"
        #endif
    }

    #if os(iOS)
    func attribution(_ match: Match) -> some View {
        VStack(alignment: .leading) {
            Link(match.credit + " ↗", destination: match.source)
            if film.tv {
                Link("Data license • Poster rights remain with their owners",
                     destination: URL(string:"https://creativecommons.org/licenses/by-sa/4.0/")!)
            }
        }.font(.caption).foregroundColor(teal)
    }
    var nativeControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            if working {
                Button("Cancel") { operation?.cancel(); working = false; status = "" }
            } else {
                Button("Choose image from Files") { importing = true; candidate = nil }.foregroundColor(teal)
                if let candidate, let image = UIImage(data: candidate.bytes) {
                    Image(uiImage: image).resizable().scaledToFit().frame(height: 180)
                    if let match = candidate.match { attribution(match) }
                    Button("Use this cover") { apply(candidate) }.foregroundColor(teal)
                }
                if saved != nil { Button("Restore local art") { apply(nil) } }
                if film.tv {
                    Link("TVmaze • CC BY-SA 4.0 data", destination: URL(string:"https://www.tvmaze.com/api")!)
                } else { Text("Only public domain or CC0 labels are shown. Check the source before use.") }
                ForEach(matches) { match in
                    Button(match.title) {
                        candidate = nil
                        run {
                            let data = try await CoverNetwork.fetch(match.image)
                            try Task.checkCancellation()
                            candidate = SavedCover(bytes: try SavedCover.prepare(data), match: match)
                            status = "Review the image before saving."
                        }
                    }.foregroundColor(teal)
                }
            }
        }.font(.subheadline)
    }

    func apply(_ value: SavedCover?) {
        guard let access else { return }
        do {
            if let value { try value.save(access, film) }
            else { try FileManager.default.removeItem(at: SavedCover.file(access, film)) }
            saved = value
            candidate = nil
            matches = []
            choices[film.coverKey, default: 0] += 1
            status = value == nil ? "Local art restored" : "Cover saved on this phone"
        } catch { status = "Cannot update this phone’s cover cache." }
    }

    func run(_ work: @escaping @MainActor () async throws -> Void) {
        operation?.cancel()
        status = "Loading…"
        working = true
        operation = Task { @MainActor in
            defer { if !Task.isCancelled { working = false } }
            do { try await work() }
            catch {
                guard !Task.isCancelled else { return }
                status = error is CoverNetwork.Failure && (error as? CoverNetwork.Failure) == .limited
                    ? "Too many requests. Wait a minute before trying again."
                    : "Unable to load. Try later or choose a local image."
            }
        }
    }
    #endif
}
