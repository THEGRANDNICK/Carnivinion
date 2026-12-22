import AppIntents

/// A kingdom card for Siri, Shortcuts and the Card widget's edit sheet, from the deck the app writes for the widget.
struct CardEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("wCard"))
    static let defaultQuery = CardQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ card: CardWidgetDeck.Card) { (id, name) = (card.key, card.name) }
}

/// Searches the deck by German and English name.
struct CardQuery: EntityStringQuery {
    private var deck: CardWidgetDeck { CardWidgetDeck.read() ?? CardWidgetDeck() }

    func entities(for identifiers: [String]) async throws -> [CardEntity] {
        identifiers.compactMap { deck.card($0) }.map(CardEntity.init)
    }

    func entities(matching string: String) async throws -> [CardEntity] { deck.search(string).map(CardEntity.init) }

    func suggestedEntities() async throws -> [CardEntity] { deck.cards.map(CardEntity.init) }
}
