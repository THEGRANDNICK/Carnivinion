import AppIntents
import SwiftUI
import WidgetKit

/// One card on the home screen (#29): picked in the edit sheet, or a random one, from all cards or chosen expansions,
/// that changes at the chosen pace.
struct CardWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "card", intent: SelectCardIntent.self, provider: CardProvider()) { entry in
            CardWidgetView(card: entry.card)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.98, green: 0.96, blue: 0.91), Color(red: 0.95, green: 0.90, blue: 0.78)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .widgetURL(entry.card.flatMap { URL(string: "carnivinion://card?k=\($0.key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")") })
        }
        .configurationDisplayName(LocalizedStringResource("wCard"))
        .description(LocalizedStringResource("wCardDesc"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: the edit sheet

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

/// An expansion to draw the random card from.
struct EditionEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("wEditions"))
    static let defaultQuery = EditionQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ box: CardWidgetDeck.Box) { (id, name) = (box.id, box.name) }
}

struct EditionQuery: EntityQuery {
    private var boxes: [CardWidgetDeck.Box] { CardWidgetDeck.read()?.boxes ?? [] }

    func entities(for identifiers: [String]) async throws -> [EditionEntity] {
        identifiers.compactMap { id in boxes.first { $0.id == id } }.map(EditionEntity.init)
    }

    func suggestedEntities() async throws -> [EditionEntity] { boxes.map(EditionEntity.init) }
}

/// Where a random card comes from: every card, or only the chosen expansions.
enum CardSource: String, AppEnum {
    case all, editions

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("wFrom"))
    static let caseDisplayRepresentations: [CardSource: DisplayRepresentation] = [
        .all: DisplayRepresentation(title: LocalizedStringResource("wFromAll")),
        .editions: DisplayRepresentation(title: LocalizedStringResource("wFromEditions")),
    ]
}

enum CardPace: String, AppEnum {
    case hourly, threeHours, daily

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: LocalizedStringResource("wPace"))
    static let caseDisplayRepresentations: [CardPace: DisplayRepresentation] = [
        .hourly: DisplayRepresentation(title: LocalizedStringResource("paceHourly")),
        .threeHours: DisplayRepresentation(title: LocalizedStringResource("pace3h")),
        .daily: DisplayRepresentation(title: LocalizedStringResource("paceDaily")),
    ]

    var pace: CardWidgetDeck.Pace { CardWidgetDeck.Pace(rawValue: rawValue) ?? .daily }
}

struct SelectCardIntent: WidgetConfigurationIntent {
    static let title = LocalizedStringResource("wCard")
    static let description = IntentDescription(LocalizedStringResource("wCardDesc"))

    @Parameter(title: LocalizedStringResource("wRandom"), default: true) var random: Bool
    @Parameter(title: LocalizedStringResource("wCard")) var card: CardEntity?
    @Parameter(title: LocalizedStringResource("wPace"), default: .daily) var pace: CardPace
    @Parameter(title: LocalizedStringResource("wFrom"), default: .all) var source: CardSource
    @Parameter(title: LocalizedStringResource("wEditions")) var editions: [EditionEntity]?

    static var parameterSummary: some ParameterSummary {
        When(\SelectCardIntent.$random, .equalTo, true) {
            When(\SelectCardIntent.$source, .equalTo, CardSource.editions) {
                Summary { \.$random; \.$source; \.$editions; \.$pace }
            } otherwise: {
                Summary { \.$random; \.$source; \.$pace }
            }
        } otherwise: {
            Summary { \.$random; \.$card }
        }
    }
}

// MARK: the timeline

struct CardEntry: TimelineEntry {
    var date = Date()
    var card: CardWidgetDeck.Card?
}

struct CardProvider: AppIntentTimelineProvider {
    private static let sample = CardWidgetDeck.Card(key: "Village", name: "Dorf", names: ["Village", "Dorf"], cost: "3", potion: 0, debt: 0,
                                                    types: "Aktion", box: "dominion", text: "+1 Karte\n+2 Aktionen")

    func placeholder(in context: Context) -> CardEntry { CardEntry(card: Self.sample) }

    func snapshot(for configuration: SelectCardIntent, in context: Context) async -> CardEntry {
        entries(for: configuration, from: Date(), count: 1).first ?? CardEntry(card: Self.sample)
    }

    /// A random card fills a day ahead (a week when it changes daily), one entry per step: no reload needed in between.
    func timeline(for configuration: SelectCardIntent, in context: Context) async -> Timeline<CardEntry> {
        guard configuration.random else { return Timeline(entries: entries(for: configuration, from: Date(), count: 1), policy: .never) }
        let count = configuration.pace == .daily ? 7 : 24
        return Timeline(entries: entries(for: configuration, from: Date(), count: count), policy: .atEnd)
    }

    private func entries(for configuration: SelectCardIntent, from date: Date, count: Int) -> [CardEntry] {
        var deck = CardWidgetDeck.read() ?? CardWidgetDeck()
        guard configuration.random else {
            return [CardEntry(date: date, card: configuration.card.flatMap { deck.card($0.id) } ?? deck.random(step: 0))]
        }
        if configuration.source == .editions { deck = deck.only(boxes: (configuration.editions ?? []).map(\.id)) }
        let pace = configuration.pace.pace
        var entries = [CardEntry(date: date, card: deck.random(step: CardWidgetDeck.step(at: date, pace: pace)))]
        var next = CardWidgetDeck.nextChange(after: date, pace: pace)
        while entries.count < count {
            entries.append(CardEntry(date: next, card: deck.random(step: CardWidgetDeck.step(at: next, pace: pace))))
            next = CardWidgetDeck.nextChange(after: next, pace: pace)
        }
        return entries
    }
}

// MARK: the look

/// The card like a pile on the table: name on top, the expansion's emblem, cost coin and type line; medium also the text.
struct CardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let card: CardWidgetDeck.Card?

    var body: some View {
        if let card, let photo = photo(card) {
            // the player's own picture is the whole card already (#36): shown whole, beside its text in the medium size
            if family == .systemSmall {
                picture(photo, of: card)
            } else {
                HStack(spacing: 12) {
                    picture(photo, of: card)
                    Text(card.text)
                        .font(.custom("Alegreya Sans", size: 13).bold())
                        .foregroundStyle(ink)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
        } else if let card {
            if family == .systemSmall {
                face(card)
            } else {
                HStack(spacing: 12) {
                    face(card).frame(maxWidth: 140)
                    Text(card.text)
                        .font(.custom("Alegreya Sans", size: 13).bold())
                        .foregroundStyle(ink)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
        } else {
            Text(LocalizedStringResource("wCardEmpty"))
                .font(.custom("Alegreya Sans", size: 14).bold()).foregroundStyle(muted).multilineTextAlignment(.center)
        }
    }

    private func face(_ card: CardWidgetDeck.Card) -> some View {
        VStack(spacing: 4) {
            Text(card.name)
                .font(.custom("Grenze Gotisch", size: 20).weight(.heavy))
                .foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.5)
            emblem(card.box)
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                cost(card)
                Text(card.types)
                    .font(.custom("Alegreya Sans", size: 12).bold())
                    .foregroundStyle(muted)
                    .lineLimit(2).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Only the top of the player's own picture: the card's title and its art, without the rules text below.
    private func photo(_ card: CardWidgetDeck.Card) -> UIImage? {
        guard let folder = CardWidgetDeck.pictures,
              let whole = UIImage(contentsOfFile: CardWidgetDeck.pictureFile(card.key, in: folder).path),
              let cg = whole.cgImage,
              let top = cg.cropping(to: CGRect(x: 0, y: 0, width: cg.width, height: Int(Double(cg.height) * 0.54)))
        else { return nil }
        return UIImage(cgImage: top)
    }

    private func picture(_ photo: UIImage, of card: CardWidgetDeck.Card) -> some View {
        Image(uiImage: photo).resizable().scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
            .overlay(alignment: .topTrailing) { emblem(card.box, size: 22).padding(4) }
            .overlay(alignment: .bottomLeading) {
                // cost and type sit lower on the card, cut off above: shown on the picture instead
                HStack(spacing: 4) {
                    cost(card)
                    Text(card.types)
                        .font(.custom("Alegreya Sans", size: 12).bold())
                        .foregroundStyle(ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.white.opacity(0.85), in: Capsule())
                }
                .padding(5)
            }
            .accessibilityLabel(card.name)
    }

    @ViewBuilder private func emblem(_ box: String, size: CGFloat = 56) -> some View {
        if let folder = CardWidgetDeck.pictures, let own = UIImage(contentsOfFile: CardWidgetDeck.emblemFile(box, in: folder).path) {
            // the emblem the app draws from the player's box pictures, as on the table
            Image(uiImage: own).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        } else if UIImage(named: "emblem-\(box)") != nil {
            Image("emblem-\(box)").resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        } else {
            Image(systemName: "crown.fill").font(.system(size: size * 0.6)).foregroundStyle(gold).frame(height: size).accessibilityHidden(true)
        }
    }

    /// Coins, then debt, then potion, as on the table.
    @ViewBuilder private func cost(_ card: CardWidgetDeck.Card) -> some View {
        HStack(spacing: 2) {
            if !card.cost.isEmpty, card.cost != "0" || (card.debt == 0 && card.potion == 0) {
                badge(card.cost, fill: gold, text: ink)
            }
            if card.debt > 0 { badge("\(card.debt)", fill: red, text: .white) }
            if card.potion > 0 {
                Image(systemName: "flask.fill").font(.system(size: 13)).foregroundStyle(blue).accessibilityHidden(true)
            }
        }
    }

    private func badge(_ value: String, fill: Color, text: Color) -> some View {
        Text(value)
            .font(.custom("Grenze Gotisch", size: 14).weight(.heavy))
            .foregroundStyle(text)
            .minimumScaleFactor(0.6)
            .frame(width: 24, height: 24)
            .background {
                if fill == gold {   // the coin as metal, as in the app's CostCoin
                    Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.886, blue: 0.541), gold, Color(red: 0.788, green: 0.557, blue: 0.071)],
                                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 14))
                        .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center))
                            .padding(2.5))
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [Color(red: 1, green: 0.945, blue: 0.722),
                                                                               Color(red: 0.659, green: 0.455, blue: 0.047)],
                                                                      startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                } else {
                    Circle().fill(fill).overlay(Circle().strokeBorder(ink.opacity(0.4), lineWidth: 1))
                }
            }
    }
}
