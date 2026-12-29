struct Film: Identifiable {

    let id: String
    let title: String
    let info: String
    let season: Int
    let episode: Int
    let art: Int
    var subtitle: String? = nil
    var coverKey: String { tv ? "series/" + title : "film/" + id }
    var tv: Bool { episode > 0 || season > 0 }
    var label: String { tv ? "S\(season)  ·  E\(episode)" : "Movie" }
    var unsupported: Bool { id.lowercased().hasSuffix(".mkv") }
}
