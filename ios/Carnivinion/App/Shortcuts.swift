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

struct CarnivinionShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewKingdomIntent(),
                    phrases: ["New kingdom in \(.applicationName)", "Deal a kingdom with \(.applicationName)"],
                    shortTitle: LocalizedStringResource("siriNew"), systemImageName: "crown")
    }
}
