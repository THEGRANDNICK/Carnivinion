import Foundation
import Testing
@testable import Carnivinion

/// The live table over SharePlay (#117), without SharePlay itself: which message counts, and two phones wired together.
@MainActor
struct SharedTableTests {
    private let supply = ["Village", "Smithy", "Moat", "Cellar", "Militia", "Market", "Mine", "Workshop", "Remodel", "Chapel"]
    private var kingdom: Kingdom { Kingdom(boxes: ["dominion"], supply: supply, landscapes: []) }
    private let codes = ShareCode(data: RandomizerTests.data)

    private func phone(_ kingdom: Kingdom? = nil) -> (model: AppModel, table: TableSession, flow: DrawFlow) {
        let model = AppModel(data: RandomizerTests.data,
                             directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        model.settings.owned = ["dominion"]
        if let kingdom {
            let game = Game(kingdom: kingdom)
            model.history = [game]
            model.currentGameID = game.id
        }
        let flow = DrawFlow(model: model)
        return (model, TableSession(model: model, flow: flow), flow)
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
        // an older one shows that its sender missed something
        #expect(table.answer(to: first!) == second)
        #expect(table.answer(to: second!) == nil)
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

    /// One phone was locked and missed a change: after its next one both show the same again.
    @Test func aMissedChangeIsRepaired() {
        for _ in 0..<8 {   // the random ids decide which phone wins
            let a = phone(kingdom), b = phone(kingdom)
            let begin = start(kingdom)
            var locked = true
            #expect(a.table.begin(begin) { if !locked { b.table.receive($0) } })
            #expect(b.table.begin(begin) { a.table.receive($0) })
            a.model.replace("Village")
            a.table.tableChanged()
            #expect(b.model.currentGame?.kingdom.supply == supply)
            locked = false
            b.model.replace("Moat")
            b.table.tableChanged()
            #expect(a.model.currentGame?.kingdom.supply == b.model.currentGame?.kingdom.supply)
        }
    }

    @Test func comingBackCatchesUp() {
        let a = phone(kingdom), b = phone(kingdom)
        let begin = start(kingdom)
        #expect(a.table.begin(begin) { b.table.receive($0) })
        #expect(b.table.begin(begin) { _ in })
        b.model.replace("Village")   // this one did not get out
        b.table.tableChanged()
        a.table.catchUp()
        #expect(a.model.currentGame?.kingdom.supply == supply)
        #expect(b.table.begin(b.table.table!.latest) { a.table.receive($0) })
        a.table.catchUp()
        #expect(a.model.currentGame?.kingdom.supply == b.model.currentGame?.kingdom.supply)
    }

    @Test func asksOnlyBeforeAnotherUnfinishedKingdom() {
        let begin = start(kingdom)
        #expect(!phone().table.asks(before: begin))
        #expect(!phone(kingdom).table.asks(before: begin))
        let other = phone(Kingdom(boxes: ["dominion"], supply: supply.reversed(), landscapes: []))
        #expect(other.table.asks(before: begin))
        other.model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: other.model.currentGameID!)
        #expect(!other.table.asks(before: begin))
    }

    /// The kingdom that lay there stays, also when a new one is dealt right after it was opened again.
    @Test func aNewDealNeverDeletesTheOwnKingdom() throws {
        let own = Kingdom(boxes: ["dominion"], supply: supply.reversed(), landscapes: [])
        let b = phone(own)
        let ownGame = try #require(b.model.currentGame)
        #expect(b.table.begin(start(kingdom)) { _ in })
        b.model.open(ownGame)
        var dealt = kingdom
        dealt.supply[0] = "Witch"
        b.table.receive(TableMessage(code: codes.encode(dealt), round: UUID(), version: 1, author: UUID()))
        #expect(b.model.currentGame?.kingdom.supply == dealt.supply)
        #expect(b.model.history.contains { $0.id == ownGame.id })
    }

    @Test func aFinishedGameKeepsItsCardsAndOwnCardsStay() throws {
        let begin = start(kingdom)
        var changed = kingdom
        changed.supply[0] = "Witch"
        let message = TableMessage(code: codes.encode(changed), round: begin.round, version: 1, author: UUID())
        let a = phone(kingdom)
        #expect(a.table.begin(begin) { _ in })
        let played = try #require(a.model.currentGameID)
        a.model.saveResult(GameResult(p: ["Ann", "Ben"], w: ["Ann"]), for: played)
        a.table.receive(message)
        #expect(a.model.history.first { $0.id == played }?.kingdom.supply == supply)
        #expect(a.model.currentGame?.kingdom.supply == changed.supply)

        var withOwn = kingdom
        withOwn.supply.append("custom:1")
        let b = phone(withOwn)
        b.model.saveCustom(CustomCard(id: "1", n: "Mine", c: "3", t: ["Action"], d: ""))
        #expect(b.table.begin(begin) { _ in })
        b.table.receive(message)
        #expect(b.model.currentGame?.kingdom.supply == changed.supply + ["custom:1"])
    }

    /// Joined while the boxes are being tossed: the shared kingdom is shown, and the toss deals nothing over it.
    @Test func joiningDuringATossDealsNothing() async throws {
        let a = phone()
        let flow = a.flow
        flow.toWheel()
        flow.count = 1
        flow.stage = .boxes
        let toss = Task { await flow.tossBoxes() }
        while !flow.busy { await Task.yield() }
        #expect(a.table.begin(start(kingdom)) { _ in })
        flow.showCurrent()
        await toss.value
        try await Task.sleep(for: .seconds(0.8))
        #expect(a.model.currentGame?.kingdom.supply == supply)
        #expect(flow.stage == .kingdom && !flow.busy && !flow.pending)
    }

    /// A friend deals while this phone tosses its boxes: the friend's kingdom stays, here and for everyone.
    @Test func aFriendsDealDuringATossStays() async throws {
        let a = phone(kingdom)
        #expect(a.table.begin(start(kingdom)) { _ in })
        a.flow.toWheel()
        a.flow.count = 1
        a.flow.stage = .boxes
        let toss = Task { await a.flow.tossBoxes() }
        while !a.flow.busy { await Task.yield() }
        var dealt = kingdom
        dealt.supply[0] = "Witch"
        a.table.receive(TableMessage(code: codes.encode(dealt), round: UUID(), version: 1, author: UUID()))
        await toss.value
        try await Task.sleep(for: .seconds(0.8))
        #expect(a.model.currentGame?.kingdom.supply == dealt.supply)
        #expect(a.flow.stage == .kingdom && !a.flow.pending)
    }

    @Test func aFriendsDealKeepsTheGameWhoseResultIsTyped() throws {
        let a = phone(kingdom)
        #expect(a.table.begin(start(kingdom)) { _ in })
        let game = try #require(a.model.currentGameID)
        a.model.enteringResult = game
        var dealt = kingdom
        dealt.supply[0] = "Witch"
        a.table.receive(TableMessage(code: codes.encode(dealt), round: UUID(), version: 1, author: UUID()))
        #expect(a.model.history.contains { $0.id == game } && a.model.currentGameID != game)
    }

    /// Looking at any other game in the history changes nobody else's table, also one drawn after the shared one.
    @Test(arguments: [Date.distantPast, Date(timeIntervalSinceNow: -60)]) func openingAnOldGameSharesNothing(date: Date) {
        let a = phone(kingdom)
        a.model.history[0].date = Date(timeIntervalSinceNow: -3600)
        let old = Game(date: date, kingdom: Kingdom(boxes: ["dominion"], supply: supply.reversed(), landscapes: []))
        a.model.history.append(old)
        var sent = 0
        #expect(a.table.begin(start(kingdom)) { _ in sent += 1 })
        a.model.toggleLock("Smithy")   // the table is told after every change, also one that is not sent
        a.table.tableChanged()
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
