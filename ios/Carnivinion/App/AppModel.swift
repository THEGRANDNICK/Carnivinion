import Foundation
import Observation

enum AppTab: Hashable {
    case kingdom, podium, scan, settings
}

/// The app's state: card data, settings and history. Everything stays on the device.
@Observable
final class AppModel {
    let data: CardData
    var settings: Settings
    var history: [Game]
    var currentGameID: UUID? = nil
    var tab = AppTab.kingdom

    private let directory: URL

    init(data: CardData = .load(), directory: URL = AppModel.defaultDirectory) {
        self.data = data
        self.directory = directory
        settings = Self.read(Settings.self, from: directory.appendingPathComponent("settings.json")) ?? Settings()
        let games = Self.read([Game].self, from: directory.appendingPathComponent("history.json")) ?? []
        history = games
        currentGameID = games.first?.id
    }

    var randomizer: Randomizer { Randomizer(data: data) }
    var playableBoxes: [String] { randomizer.playableBoxes(owned: settings.owned) }
    var currentGame: Game? { history.first { $0.id == currentGameID } }

    func drawKingdom() {
        var rng = SystemRandomNumberGenerator()
        guard let kingdom = randomizer.draw(settings: settings, using: &rng) else { return }
        let game = Game(kingdom: kingdom)
        history.insert(game, at: 0)
        currentGameID = game.id
    }

    func open(_ game: Game) {
        currentGameID = game.id
        tab = .kingdom
    }

    func cardName(_ key: String) -> String { data.cards[key].map { Lang.pick($0.n) } ?? key }
    func boxName(_ id: String) -> String { data.boxes.first { $0.id == id }.map { Lang.pick($0.n) } ?? id }
    func typeName(_ type: String) -> String { Lang.index == 0 ? type : data.types[type] ?? type }

    // MARK: storage

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    func save() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        try? encoder.encode(settings).write(to: directory.appendingPathComponent("settings.json"), options: .atomic)
        try? encoder.encode(history).write(to: directory.appendingPathComponent("history.json"), options: .atomic)
    }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let json = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: json)
    }
}
