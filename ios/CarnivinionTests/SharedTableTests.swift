import Foundation
import Testing
@testable import Carnivinion

/// The live table over SharePlay (#117), without SharePlay itself: which message counts, and two phones wired together.
@MainActor
struct SharedTableTests {
    private let supply = ["Village", "Smithy", "Moat", "Cellar", "Militia", "Market", "Mine", "Workshop", "Remodel", "Chapel"]
    private var kingdom: Kingdom { Kingdom(boxes: ["dominion"], supply: supply, landscapes: []) }
    private let codes = ShareCode(data: RandomizerTests.data)

    private func phone(_ kingdom: Kingdom? = nil) -> (model: AppModel, table: TableSession) {
        let model = AppModel(data: RandomizerTests.data,
                             directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        model.settings.owned = ["dominion"]
        if let kingdom {
            let game = Game(kingdom: kingdom)
            model.history = [game]
            model.currentGameID = game.id
        }
        return (model, TableSession(model: model))
    }

    private func start(_ kingdom: Kingdom) -> TableMessage {
        TableMessage(code: codes.encode(kingdom), round: UUID(), author: UUID())
    }

    // MARK: rules

    @Test func oldAndUnreadableMessagesAreIgnored() {
        var table = SharedTable(me: UUID(), start: start(kingdom))
        let first = table.change(to: "one", newRound: false)
        let second = table.change(to: "two", newRound: false)
        #expect(first?.version == 1 && second?.version == 2 && first?.round == second?.round)
        let read = { (_: String) -> Kingdom? in kingdom }
        #expect(table.take(first!, read: read) == nil)
        #expect(table.take(second!, read: read) == nil)   // the same again
        var bad = second!
        bad.version = 3
        #expect(table.take(bad, read: { _ in nil }) == nil)
        bad.version = .max
        #expect(table.take(bad, read: read) == nil)
        #expect(table.latest == second)
    }

    /// Two phones change at the same moment: both end with the same kingdom.
    @Test func changesAtTheSameTimeEndTheSame() {
        let begin = start(kingdom)
        var a = SharedTable(me: UUID(), start: begin), b = SharedTable(me: UUID(), start: begin)
        let fromA = a.change(to: "a", newRound: false)!, fromB = b.change(to: "b", newRound: true)!
        let read = { (_: String) -> Kingdom? in kingdom }
        #expect((a.take(fromB, read: read) == nil) != (b.take(fromA, read: read) == nil))
        #expect(a.latest == b.latest)
    }

    // MARK: two phones

    @Test func aReplacedCardAndANewDealChangeOnBothPhones() throws {
        let a = phone(kingdom), b = phone()
        let begin = start(kingdom)
        var sent = 0
        #expect(a.table.begin(begin) { sent += 1; b.table.receive($0) })
        #expect(b.table.begin(begin) { sent += 1; a.table.receive($0) })
        #expect(b.model.currentGame?.kingdom.supply == supply)
        let gameB = b.model.currentGameID

        a.model.replace("Village")
        a.table.tableChanged()
        b.table.tableChanged()   // the app calls it after every change of the table, also a received one
        #expect(sent == 1, "a received change was sent back")
        #expect(b.model.currentGame?.kingdom.supply == a.model.currentGame?.kingdom.supply)
        #expect(b.model.currentGame?.kingdom.supply.contains("Village") == false)
        #expect(b.model.currentGameID == gameB, "a replaced card made a new game")

        b.model.toggleLock("Smithy")
        b.table.tableChanged()
        #expect(sent == 1, "a lock is this phone's own")
        a.model.replace("Moat")
        a.table.tableChanged()
        #expect(b.model.currentGame?.kingdom.locked == ["Smithy"])

        #expect(b.model.deal(boxes: ["dominion"]))
        b.table.tableChanged()
        a.table.tableChanged()
        #expect(sent == 3)
        let dealt = try #require(b.model.currentGame?.kingdom)
        #expect(codes.encode(try #require(a.model.currentGame?.kingdom)) == codes.encode(dealt))
        #expect(a.model.history.count == 1, "the unplayed kingdom stayed in the history")
    }

    /// Who joins late starts with the first kingdom and is then sent the current one.
    @Test func aLateJoinerGetsTheCurrentKingdomAndKeepsTheirOwn() throws {
        let own = Kingdom(boxes: ["dominion"], supply: supply.reversed(), landscapes: [])
        let a = phone(kingdom), late = phone(own)
        let begin = start(kingdom)
        #expect(a.table.begin(begin) { _ in })
        a.model.replace("Village")
        a.table.tableChanged()
        #expect(late.table.begin(begin) { _ in })
        late.table.receive(try #require(a.table.table?.latest))
        #expect(late.model.currentGame?.kingdom.supply == a.model.currentGame?.kingdom.supply)
        #expect(late.model.history.contains { $0.kingdom == own }, "the kingdom that lay there is gone")
    }

    /// Looking at an old game in the history changes nobody else's table.
    @Test func openingAnOldGameSharesNothing() {
        let a = phone(kingdom)
        let old = Game(date: .distantPast, kingdom: Kingdom(boxes: ["dominion"], supply: supply.reversed(), landscapes: []))
        a.model.history.append(old)
        var sent = 0
        #expect(a.table.begin(start(kingdom)) { _ in sent += 1 })
        a.model.open(old)
        a.table.tableChanged()
        #expect(sent == 0)
    }

    /// Own cards exist on one phone only: they must not turn into other cards elsewhere.
    @Test func ownCardsDoNotShiftTheOthers() {
        let a = phone(), b = phone()
        b.model.saveCustom(CustomCard(id: "1", n: "Mine", c: "3", t: ["Action"], d: ""))
        var arcana = kingdom
        arcana.supply[0] = "Lab Rats"
        #expect(a.table.begin(start(arcana)) { _ in } && b.table.begin(start(arcana)) { _ in })
        #expect(b.model.currentGame?.kingdom.supply == arcana.supply)
        #expect(a.model.currentGame?.kingdom.supply == arcana.supply)
    }

    @Test func anUnreadableKingdomIsRefused() {
        let a = phone(kingdom)
        #expect(!a.table.begin(TableMessage(code: "gAAA", round: UUID(), author: UUID())) { _ in })
        #expect(a.model.currentGame?.kingdom == kingdom)
    }
}
