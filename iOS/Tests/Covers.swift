import Foundation

@main struct CoverTests {
    static func main() throws {
        let series = Data(#"""
        [
          {"show":{"name":"Estuary","premiered":"2021-01-01","language":"English","url":"https://www.tvmaze.com/shows/1","image":{"medium":"https://static.tvmaze.com/1.jpg"}}},
          {"show":{"name":"Estuary","premiered":"2024-01-01","url":"https://www.tvmaze.com/shows/2","image":{"medium":"https://static.tvmaze.com/2.jpg"}}},
          {"show":{"name":"Estuary","url":"https://www.tvmaze.com/shows/3","image":null}},
          {"show":{"name":"Estuary","url":"https://www.tvmaze.com/shows/4","image":{"medium":"https://example.org/x.jpg"}}}
        ]
        """#.utf8)
        let results = try CoverService.decode(series, tv: true)
        precondition(results.count == 2 && results[1].title.contains("2024"))
        let film = Data(#"""
        {"query":{"pages":[
          {"title":"File:Sundrift.jpg","imageinfo":[{"descriptionurl":"https://commons.wikimedia.org/wiki/File:Sundrift.jpg","thumburl":"https://upload.wikimedia.org/art.jpg","extmetadata":{"LicenseShortName":{"value":"Public domain"}}}]},
          {"title":"File:Other.jpg","imageinfo":[{"descriptionurl":"https://commons.wikimedia.org/wiki/File:Other.jpg","thumburl":"https://upload.wikimedia.org/art2.jpg","extmetadata":{"LicenseShortName":{"value":"Unknown"}}}]}
        ]}}
        """#.utf8)
        let posters = try CoverService.decode(film, tv: false)
        precondition(posters.count == 1 && posters[0].title == "File:Sundrift.jpg")
        let term = "Estuary + 2024 & test"
        let url = CoverService.endpoint(term, tv: true)
        let fields = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        precondition(fields == [URLQueryItem(name:"q",value:term)])
        precondition(!CoverService.safe(URL(string:"http://static.tvmaze.com/art")!, "static.tvmaze.com"))
        print("Mock cover responses passed")
    }
}
