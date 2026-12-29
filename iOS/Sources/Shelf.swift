import SwiftUI
#if os(iOS)
import AVKit
import UniformTypeIdentifiers
#endif


let teal = Color(red: 0.29, green: 0.82, blue: 0.76)
let panel = Color(red: 0.08, green: 0.09, blue: 0.12)

@main struct MediaShelf: App {
    var body: some Scene { WindowGroup { Shelf() } }
}

struct Poster: View {
    let film: Film
    let wide: Bool
    let revision: Int
    #if os(iOS)
    @State private var cover: UIImage?
    @Environment(\.driveAccess) private var access
    #endif
    var body: some View {
        #if os(iOS)
        let style = film.art
        #else
        let style = film.art + revision
        #endif
        let tint = [Color.blue, Color.orange, Color.purple, teal, Color.pink][style % 5]
        ZStack {
            LinearGradient(colors: [tint.opacity(0.45), tint, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color.white.opacity(0.75)).frame(width: wide ? 92 : 55, height: wide ? 92 : 55)
                .offset(x: wide ? 65 : 15, y: -25)
            Circle().fill(tint.opacity(0.8)).frame(width: wide ? 100 : 60, height: wide ? 100 : 60)
                .offset(x: wide ? 48 : 3, y: -18)
            GeometryReader { geo in
                let w = Double(geo.size.width)
                let h = Double(geo.size.height)
                ForEach(0..<3, id: \.self) { layer in
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: h))
                        for i in 0...24 {
                            let ridge = (i * (film.art + 3) + layer * 7) % 13
                            let base = 0.36 + Double(layer) * 0.12
                            let height = base + Double(abs(ridge - 6)) * 0.028
                            path.addLine(to: CGPoint(x: w * Double(i) / 24, y: h * height))
                        }
                        path.addLine(to: CGPoint(x: w, y: h))
                        path.closeSubpath()
                    }.fill(Color.black.opacity(0.34))
                }
            }.allowsHitTesting(false)
            #if os(iOS)
            if let cover {
                GeometryReader { geo in
                    Image(uiImage: cover).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height).clipped()
                }
            }
            #endif
            LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading) {
                Spacer()
                Text(film.title.uppercased()).font(wide ? .title.bold() : .headline).lineLimit(2)
                if wide { Text(film.label).font(.caption) }
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
        }.frame(height: wide ? 196 : 170).clipped().cornerRadius(12)
        #if os(iOS)
        .task(id: (access?.root.path ?? "") + film.id + String(revision)) {
            cover = nil
            if let access {
                let image = await Artwork.load(film, access)
                if !Task.isCancelled { cover = image }
            }
        }
        #endif
    }
}

struct Shelf: View {
    @State var choices: [String:Int] = [:]
    @State var films: [Film] = []
    @State var selected: Film?
    @State var filter = "All"
    @State var drive = ""
    @State var note = ""
    @State var progress: [String:Int] = [:]
    @State var query = ""
    @State var durations: [String:Int] = [:]
    @State var demoPlaying = false
    #if os(iOS)
    @State var picker = false
    @State var access: Access?
    @State var player: Playback?
    @State var busy = false
    #endif

    var body: some View {
        ZStack {
            Color(red: 0.018, green: 0.022, blue: 0.030).ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    Text("MediaShelf").font(.title2.bold())
                    Spacer()
                    Button(drive.isEmpty ? "Add Folder" : "Change Folder") { choose() }.foregroundColor(teal)
                }
                if drive != "" {
                    HStack {
                        Text(drive).lineLimit(1)
                        Spacer()
                        Button("Refresh") { refresh() }
                        Button("Disconnect") { disconnect() }
                    }.font(.caption).foregroundColor(teal)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if note != "" { Text(note).font(.subheadline).foregroundColor(.orange) }
                        if drive.isEmpty {
                            Text("My Library").font(.largeTitle.bold())
                            Text("Connect your USB-C drive, then choose its media folder in Files.")
                            action("Choose Folder") { choose() }
                            #if !os(iOS)
                            Text("Preview uses a fictional drive.").font(.caption)
                            #endif
                        } else if let film = selected {
                            Button("‹  My Library") { selected = nil; demoPlaying = false; note = "" }.foregroundColor(teal)
                            Poster(film: film, wide: true, revision: choices[film.coverKey] ?? 0)
                            if let subtitle = film.subtitle { Text(subtitle).font(.headline) }
                            Text(film.id).font(.subheadline)
                            Text(film.info).foregroundColor(.gray)
                            if film.unsupported {
                                Text("MKV playback is unavailable on iPhone. Try an H.264 MP4 file.")
                            } else {
                                action(demoPlaying ? "Pause sample" : playTitle(film)) { play(film) }
                            }
                            CoverPicker(film: film, choices: $choices).id(film.id)
                            if film.tv {
                                if let next = nextEpisode(film) {
                                    Button("Next episode  ·  " + next.label) { open(next) }.foregroundColor(teal)
                                }
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack {
                                        ForEach(seasons(film)) { start in
                                            Button("Season " + String(start.season)) { open(start) }
                                                .padding(10).background(panel).cornerRadius(8)
                                                .foregroundColor(start.season == film.season ? teal : .white)
                                        }
                                    }
                                }
                                Text("Episodes").font(.title2.bold())
                                ForEach(films.filter { $0.tv && $0.title == film.title && $0.season == film.season }) { item in
                                    Button {
                                        selected = item
                                        demoPlaying = false
                                        note = ""
                                    } label: {
                                        HStack {
                                            Text(item.label)
                                            Spacer()
                                            Text(item.info).font(.caption)
                                        }.padding(12).background(panel).cornerRadius(8)
                                    }.foregroundColor(item.id == film.id ? teal : .white)
                                }
                            }
                        } else {
                            HStack {
                                ForEach(["All","Movies","TV Shows","Search"], id: \.self) { name in
                                    Button(name) { filter = name; query = "" }
                                        .font(.subheadline).padding(8).background(filter == name ? teal : panel)
                                        .foregroundColor(filter == name ? .black : .white).cornerRadius(20)
                                }
                            }
                            if filter == "Search" {
                                TextField("Search titles", text: $query).padding(12).background(panel).cornerRadius(10)
                            }
                            if let first = visible.first {
                                Button { open(first) } label: { Poster(film: first, wide: true, revision: choices[first.coverKey] ?? 0) }
                                row("Continue Watching", visible.filter { progress[$0.id] != nil })
                                row("Movies", visible.filter { !$0.tv })
                                row("TV Shows", shows)
                            } else { Text("No titles here. Check the folder or switch filters.") }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }.padding(16)
        }.foregroundColor(.white).buttonStyle(.plain)
        #if os(iOS)
        .environment(\.driveAccess, access)
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $picker, allowedContentTypes: [.folder]) { result in
            do { connect(try result.get()) } catch { note = "Choose a readable folder in Files." }
        }
        .task { restore() }
        .fullScreenCover(item: $player, onDismiss: { loadProgress() }) { session in
            Cinema(session: session)
        }
        #else
        .onAppear { choose() }
        #endif
    }

    var visible: [Film] {
        if filter == "Search" {
            return films.filter { query.isEmpty || $0.title.lowercased().contains(query.lowercased()) }
        }
        return films.filter { filter == "All" || ($0.tv ? "TV Shows" : "Movies") == filter }
    }
    var shows: [Film] {
        var names = Set<String>()
        return visible.filter { $0.tv && names.insert($0.title).inserted }
    }
    func seasons(_ film: Film) -> [Film] {
        var seen = Set<Int>()
        return films.filter { $0.tv && $0.title == film.title && seen.insert($0.season).inserted }
    }
    func nextEpisode(_ film: Film) -> Film? {
        films.drop(while: { $0.id != film.id }).dropFirst().first { $0.tv && $0.title == film.title }
    }
    func open(_ film: Film) { demoPlaying = false; selected = film; note = "" }
    func playTitle(_ film: Film) -> String {
        if let seconds = progress[film.id] { return "▶  Resume at \(seconds / 60)m \(seconds % 60)s" }
        return "▶  Play"
    }
    func action(_ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(name).bold().frame(maxWidth: .infinity).padding(14).background(Color.white).foregroundColor(.black).cornerRadius(10)
        }
    }
    func row(_ name: String, _ items: [Film]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !items.isEmpty {
                Text(name).font(.title3.bold())
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { film in
                            Button { open(film) } label: {
                                VStack(alignment: .leading) {
                                    Poster(film: film, wide: false, revision: choices[film.coverKey] ?? 0)
                                    if let elapsed = progress[film.id], let total = durations[film.id], total > 0 {
                                        ZStack(alignment: .leading) {
                                            Color.gray.opacity(0.35).frame(width: 122, height: 4)
                                            teal.frame(width: 122 * min(1, Double(elapsed) / Double(total)), height: 4)
                                        }
                                    }
                                    Text(film.title).font(.subheadline.bold()).lineLimit(1)
                                    Text(film.tv ? film.label : film.info).font(.caption).foregroundColor(.gray)
                                }.frame(width: 122)
                            }
                        }
                    }
                }
            }
        }
    }

    #if !os(iOS)
    func choose() {
        drive = "USB • Sample"
        films = [
            Film(id:"Movies/Blue Meridian.mp4", title:"Blue Meridian", info:"MP4 · 1.4 GB", season:0, episode:0, art:0),
            Film(id:"Movies/Sundrift.mov", title:"Sundrift", info:"MOV · 805 MB", season:0, episode:0, art:1),
            Film(id:"Movies/Night Signal.mkv", title:"Night Signal", info:"MKV · 2 GB", season:0, episode:0, art:2),
            Film(id:"TV/Estuary/Estuary S01E01.mp4", title:"Estuary", info:"MP4 · 320 MB", season:1, episode:1, art:3),
            Film(id:"TV/Estuary/Estuary S01E02.m4v", title:"Estuary", info:"M4V · 315 MB", season:1, episode:2, art:3),
            Film(id:"TV/Estuary/Estuary S02E01.mp4", title:"Estuary", info:"MP4 · 416 MB", season:2, episode:1, art:3),
            Film(id:"TV/Afterlight S02E01.mov", title:"Afterlight", info:"MOV · 500 MB", season:2, episode:1, art:4)
        ]
        progress = [films[0].id: 743, films[3].id: 320]
        for item in films { durations[item.id] = 2100 }
        selected = nil
        filter = "All"
        note = ""
        demoPlaying = false
    }
    func refresh() { note = "7 sample files • No drive connected" }
    func disconnect() { drive = ""; films = []; note = ""; selected = nil }
    func play(_ film: Film) {
        demoPlaying.toggle()
        progress[film.id] = (progress[film.id] ?? 0) + 10
        note = "Simulated playback • 10 seconds per tap"
    }
    #endif
}
