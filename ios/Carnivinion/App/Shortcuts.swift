import AppIntents

/// "Neues Königreich" from Siri or the Shortcuts app (#26): opens the app and does what the round Go does.
struct NewKingdomIntent: AppIntent {
    static let title = LocalizedStringResource("siriNew")
    static let description = IntentDescription(LocalizedStringResource("siriNewDesc"))
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        if let model = AppModel.live { Self.run(on: model) }
        return .result()
    }

    /// The Go in the tab bar: the Kingdom tab, then deal (or first ask who won the last game).
    @MainActor static func run(on model: AppModel) {
        model.tab = .kingdom
        model.goSure = true   // a kingdom for sure, also from the wheel (siriNewDesc promises one)
        model.goDeal = true
    }
}

/// "Who leads the podium?": Siri answers without opening the app (#116).
struct PodiumLeaderIntent: AppIntent {
    static let title = LocalizedStringResource("siriLeader")
    static let description = IntentDescription(LocalizedStringResource("siriLeaderDesc"))

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        // counted now: a snapshot written last season would still name its leader
        let model = AppModel.live
        return .result(dialog: "\(Self.answer(model?.podiumSnapshot ?? PodiumSnapshot(), played: model?.playedGames.isEmpty == false))")
    }

    /// `played`: there are results, only nobody has enough games this season yet.
    static func answer(_ podium: PodiumSnapshot, played: Bool) -> String {
        guard let first = podium.top.first else {
            return played ? t("podiumWaiting", ["n": "\(Podium.minGames)"]) : t("podiumEmpty")
        }
        let list = ListFormatter()
        list.locale = Locale(identifier: Lang.index == 0 ? "en" : "de")
        let leaders = podium.top.filter { $0.percent == first.percent && $0.wins == first.wins }.map(\.name)
        let others = podium.top.map(\.name).filter { !leaders.contains($0) }
        let lead = t(leaders.count > 1 ? "siriLeadTie" : "siriLead",
                     ["n": list.string(from: leaders) ?? first.name, "p": "\(first.percent)"])
        return lead + (others.isEmpty ? "" : " " + t("siriBehind", ["o": list.string(from: others) ?? ""]))
    }
}

/// Siri names the kingdom of the day and its cards.
struct DailyKingdomIntent: AppIntent {
    static let title = LocalizedStringResource("dailyT")
    static let description = IntentDescription(LocalizedStringResource("siriDailyDesc"))

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(AppModel.live.map { Self.answer($0) } ?? "")")
    }

    @MainActor static func answer(_ model: AppModel) -> String {
        guard let kingdom = model.dailyKingdom() else { return t("noOfficial") }
        return t("siriToday", ["n": kingdom.n, "c": (kingdom.s + kingdom.l).map(model.cardName).joined(separator: ", ")])
    }
}

/// Puts the kingdom of the day on the table, like "Play this" on its sign.
struct PlayDailyIntent: AppIntent {
    static let title = LocalizedStringResource("siriPlayDaily")
    static let description = IntentDescription(LocalizedStringResource("siriPlayDailyDesc"))
    static let openAppWhenRun = true

    @MainActor func perform() async throws -> some IntentResult {
        if let model = AppModel.live { Self.run(on: model) }
        return .result()
    }

    @MainActor static func run(on model: AppModel) {
        guard let kingdom = model.dailyKingdom() else { return }
        model.playRecommended(kingdom)
    }
}

/// "What does Village do?": Siri reads the card's text, hands on the cards.
struct ReadCardIntent: AppIntent {
    static let title = LocalizedStringResource("siriRead")
    static let description = IntentDescription(LocalizedStringResource("siriReadDesc"))

    @Parameter(title: LocalizedStringResource("wCard")) var card: CardEntity

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(card.name): \(CardWidgetDeck.read()?.card(card.id)?.text ?? "")")
    }
}

/// Opens a card's view, like a tap on the Card widget.
struct OpenCardIntent: AppIntent {
    static let title = LocalizedStringResource("siriOpen")
    static let description = IntentDescription(LocalizedStringResource("siriOpenDesc"))
    static let openAppWhenRun = true

    @Parameter(title: LocalizedStringResource("wCard")) var card: CardEntity

    @MainActor func perform() async throws -> some IntentResult {
        if let model = AppModel.live { Self.run(card.id, on: model) }
        return .result()
    }

    @MainActor static func run(_ key: String, on model: AppModel) {
        model.tab = .kingdom
        model.cardRequested = key
    }
}

/// The German phrases are in AppShortcuts.xcstrings. Only one phrase names a card: each card counts as its own phrase,
/// an app has 1000 and there are about 500 cards. Opening a card asks which one.
struct CarnivinionShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewKingdomIntent(),
                    phrases: ["New kingdom in \(.applicationName)", "Deal a kingdom with \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriNew"), systemImageName: "crown")
        AppShortcut(intent: PodiumLeaderIntent(),
                    phrases: ["Who leads in \(.applicationName)", "Who is winning in \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriLeader"), systemImageName: "trophy")
        AppShortcut(intent: DailyKingdomIntent(),
                    phrases: ["Kingdom of the day in \(.applicationName)", "What is today's kingdom in \(.applicationName)"],
                    shortTitle: LocalizedStringResource("dailyT"), systemImageName: "calendar")
        AppShortcut(intent: PlayDailyIntent(),
                    phrases: ["Play the kingdom of the day in \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriPlayDaily"), systemImageName: "play")
        AppShortcut(intent: ReadCardIntent(),
                    phrases: ["What does \(\.$card) do in \(.applicationName)", "Read a card in \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriRead"), systemImageName: "text.bubble")
        AppShortcut(intent: OpenCardIntent(),
                    phrases: ["Open a card in \(.applicationName)", "Show a card in \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriOpen"), systemImageName: "rectangle.portrait")
    }
}
