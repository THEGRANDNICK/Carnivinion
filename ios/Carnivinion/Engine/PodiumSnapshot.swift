import Foundation

/// What the home-screen widget shows: the podium's top three, in the app's language. The app writes it into the
/// shared app group whenever the results change; the widget only reads it.
struct PodiumSnapshot: Codable, Equatable {
    struct Place: Codable, Equatable {
        var name: String
        /// Performance in percent, as on the podium.
        var percent: Int
        var wins: Int
    }

    var top: [Place] = []
    var title = "Podium"
    var empty = ""
    /// "Siege" / "wins", next to the number.
    var winsWord = ""

    static let group = "group.de.nicolasvogt.carnivinion"
    static let file = "podium.json"

    /// The ranked players' first three, like the podium (web `renderPodium`).
    init(games: [PlayedGame], title: String, empty: String, winsWord: String) {
        top = Podium.standings(Podium.games(games, in: Podium.Season(.now))).filter { $0.games >= Podium.minGames }.prefix(3)
            .map { Place(name: $0.name, percent: Int(($0.score * 100).rounded()), wins: $0.wins) }
        (self.title, self.empty, self.winsWord) = (title, empty, winsWord)
    }

    init() {}

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent(file)
    }

    static func read() -> PodiumSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PodiumSnapshot.self, from: data)
    }
}
