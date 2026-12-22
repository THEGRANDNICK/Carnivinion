import GroupActivities
import LinkPresentation
import SwiftUI
import UIKit

/// "One kingdom on every iPhone" (#117). It carries the kingdom it starts with, so who joins sees it at once.
struct KingdomActivity: GroupActivity {
    static let activityIdentifier = "de.nicolasvogt.carnivinion.kingdom"
    let start: TableMessage
    /// The boxes' names, for the invitation.
    let boxes: String

    var metadata: GroupActivityMetadata {
        var metadata = GroupActivityMetadata()
        metadata.type = .generic
        metadata.title = "Carnivinion"
        metadata.subtitle = boxes
        metadata.previewImage = UIImage(named: "Logo")?.cgImage
        metadata.fallbackURL = URL(string: websiteURL + "#c=" + start.code)   // without the app: the website shows it once
        return metadata
    }
}

/// The kingdom shared live over SharePlay: a deal or a replaced card on one phone changes the table on all of them.
/// Everyone may change it. The rules are in `SharedTable`; this part talks to iOS and to the app's model.
@MainActor
@Observable
final class TableSession {
    /// How many phones share the table, this one included; 0 without a session.
    private(set) var players = 0
    /// Someone shares a kingdom while another one lies on this table: asks first.
    var asking = false

    private let model: AppModel
    @ObservationIgnored private let me = UUID()
    @ObservationIgnored private(set) var table: SharedTable?
    /// This phone's game that is the shared one; opening an older game from the history shares nothing.
    @ObservationIgnored private var shown: (id: UUID, date: Date)?
    @ObservationIgnored private var send: (TableMessage) -> Void = { _ in }
    @ObservationIgnored private var session: GroupSession<KingdomActivity>?
    @ObservationIgnored private var waiting: GroupSession<KingdomActivity>?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []

    init(model: AppModel) { self.model = model }

    /// Without the own cards: they exist on one phone only and would shift the numbers of the others.
    private var codes: ShareCode {
        ShareCode(cards: model.data.cards.keys.filter { !$0.hasPrefix("custom:") },
                  boxes: model.data.boxes.map(\.id).filter { $0 != "custom" }) { [data = model.data] in data.cards[$0]?.q ?? 0 }
    }

    private var activity: KingdomActivity? {
        guard let kingdom = model.currentGame?.kingdom else { return nil }
        let start = table?.latest ?? TableMessage(code: codes.encode(kingdom), round: UUID(), author: me)
        return KingdomActivity(start: start, boxes: kingdom.boxes.map(model.boxName).joined(separator: " + "))
    }

    // MARK: start and leave

    /// In a FaceTime call it starts at once; otherwise iOS asks whom to invite.
    func start() async {
        guard let activity else { return }
        if GroupStateObserver().isEligibleForGroupSession {
            if (try? await activity.activate()) != true { model.toast = t("spFail") }
        } else if let picker = try? GroupActivitySharingController(activity), let top = FairShare.top {
            top.present(picker, animated: true)
        } else {
            model.toast = t("spFail")
        }
    }

    /// Only this phone leaves; the others go on, and the kingdom stays on the table.
    func leave() {
        session?.leave()
        end()
    }

    private func end() {
        tasks.forEach { $0.cancel() }
        tasks = []
        session = nil
        table = nil
        shown = nil
        send = { _ in }
        players = 0
    }

    /// What two iPhones held together share (iOS 17): iOS looks for it on the window's root controller.
    func offerNearby() {
        let root = FairShare.root
        guard let activity else { root?.activityItemsConfiguration = nil; return }
        let provider = NSItemProvider()
        provider.registerGroupActivity(activity)
        let configuration = UIActivityItemsConfiguration(itemProviders: [provider])
        configuration.metadataProvider = { key in
            guard key == .linkPresentationMetadata else { return nil }
            let metadata = LPLinkMetadata()
            metadata.title = "Carnivinion – " + activity.boxes
            return metadata
        }
        root?.activityItemsConfiguration = configuration
    }

    // MARK: join

    /// Sessions this phone started or was invited to, for as long as the app runs.
    func listen() async {
        for await session in KingdomActivity.sessions() {
            // nothing to lose: no kingdom, one already played to its result, or the very same one (also who started it)
            let game = model.currentGame
            if game == nil || game?.result != nil || game.map({ codes.encode($0.kingdom) }) == session.activity.start.code {
                join(session)
            } else {
                waiting = session
                asking = true
            }
        }
    }

    func answer(_ yes: Bool) {
        if let waiting { if yes { join(waiting) } else { waiting.leave() } }
        waiting = nil
    }

    private func join(_ session: GroupSession<KingdomActivity>) {
        leave()
        let messenger = GroupSessionMessenger(session: session)
        guard begin(session.activity.start, send: { message in Task { try? await messenger.send(message) } }) else {
            model.toast = t("scanFail")   // from a newer app with cards this one does not know
            session.leave()
            return
        }
        self.session = session
        tasks = [
            Task { [weak self] in
                for await (message, _) in messenger.messages(of: TableMessage.self) { self?.receive(message) }
            },
            Task { [weak self] in
                var known: Set<Participant> = [session.localParticipant]
                for await all in session.$activeParticipants.values {
                    // who comes later gets the kingdom as it is now
                    let new = all.subtracting(known)
                    known = all.union([session.localParticipant])
                    self?.players = all.count
                    if !new.isEmpty, let latest = self?.table?.latest { try? await messenger.send(latest, to: .only(new)) }
                }
            },
            Task { [weak self] in
                for await state in session.$state.values {
                    if case .invalidated = state { self?.end(); return }
                }
            }
        ]
        session.join()
    }

    // MARK: the table

    /// Puts the session's kingdom on the table; one that lay there stays in the history. False if it cannot be read.
    func begin(_ start: TableMessage, send: @escaping (TableMessage) -> Void) -> Bool {
        guard let kingdom = codes.decode(start.code) else { return false }
        self.send = send
        table = SharedTable(me: me, start: start)
        if let game = model.currentGame, codes.encode(game.kingdom) == start.code {
            shown = (game.id, game.date)
        } else {
            show(kingdom, in: nil)
            if let game = model.currentGame { model.open(game) }
        }
        return true
    }

    func receive(_ message: TableMessage) {
        let round = table?.latest.round
        guard let kingdom = table?.take(message, read: codes.decode) else { return }
        if message.round == round {
            show(kingdom, in: shown?.id)
        } else {
            model.dropUnplayed()
            show(kingdom, in: nil)
            model.toast = t("spNew")
        }
    }

    private func show(_ kingdom: Kingdom, in id: UUID?) {
        let game = model.takeShared(kingdom, into: id)
        shown = (game.id, game.date)
        table?.settle(codes.encode(game.kingdom))
    }

    /// The table changed on this phone: a replaced card, or a newer game than the shared one.
    func tableChanged() {
        guard table != nil, let game = model.currentGame else { return }
        let new = game.id != shown?.id
        if new, game.syncID != nil || game.date <= shown?.date ?? .distantPast { return }
        shown = (game.id, game.date)
        if let message = table?.change(to: codes.encode(game.kingdom), newRound: new) { send(message) }
    }
}

/// Connects the app's window with SharePlay: listens for sessions, passes on changes and asks before a kingdom is replaced.
struct SharedTableHost: ViewModifier {
    @Environment(\.scenePhase) private var phase
    let model: AppModel
    @Bindable var table: TableSession

    func body(content: Content) -> some View {
        content
            .task { await table.listen() }
            .onChange(of: model.currentGame, initial: true) {
                table.tableChanged()
                table.offerNearby()
            }
            .onChange(of: phase) { if phase == .active { table.offerNearby() } }   // at the first change there may be no window yet
            .fairMenu($table.asking, title: t("spAsk")) {
                [FairChoice(id: "spYes", title: t("spYes")) { table.answer(true) },
                 FairChoice(id: "cancel", title: t("cancel")) { table.answer(false) }]
            }
    }
}
