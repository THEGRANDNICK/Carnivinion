import SwiftUI

enum Appearance: String, Codable, CaseIterable {
    case auto, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum CardSort: String, Codable, CaseIterable {
    case cost, name, box
}

/// Stored as settings.json. Add fields, never rename or remove them.
struct Settings: Codable, Equatable {
    var owned: Set<String> = []
    var players = 3
    var minBoxes = 1
    var maxBoxes = 3
    var maxLandscapes = 2
    var appearance = Appearance.auto
    var sort = CardSort.cost
}

/// A drawn kingdom: the boxes it came from, ten supply cards and the landscapes.
struct Kingdom: Codable, Equatable {
    var boxes: [String]
    var supply: [String]
    var landscapes: [String]
}

/// Stored in history.json, newest first.
struct Game: Codable, Equatable, Identifiable {
    var id = UUID()
    var date = Date()
    var kingdom: Kingdom
    var favorite = false
}
