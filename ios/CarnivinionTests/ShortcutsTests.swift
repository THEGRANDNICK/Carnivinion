import Foundation
import Testing
@testable import Carnivinion

/// "Neues Königreich" from Siri does what the round Go does (#26).
@MainActor struct ShortcutsTests {
    private func withModel(_ check: (AppModel) throws -> Void) rethrows {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try check(AppModel(data: RandomizerTests.data, directory: dir))
    }

    /// Siri's answer names the podium's order, also on a tie, and says so when nobody is ranked yet (#116).
    @Test func siriNamesTheLeader() throws {
        func podium(_ winners: [[String]]) -> PodiumSnapshot {
            PodiumSnapshot(games: winners.map {
                PlayedGame(result: GameResult(p: ["Ann", "Ben"], w: $0), date: Date(), boxes: [], mode: nil)
            }, title: "", empty: "", winsWord: "")
        }
        let clear = PodiumLeaderIntent.answer(podium([["Ben"], ["Ben"], ["Ann"]]), played: true)
        let ben = try #require(clear.range(of: "Ben")), ann = try #require(clear.range(of: "Ann"))
        #expect(ben.lowerBound < ann.lowerBound && !clear.contains("{"))
        let tie = PodiumLeaderIntent.answer(podium([["Ann", "Ben"], ["Ann", "Ben"], ["Ann", "Ben"]]), played: true)
        #expect(tie == t("siriLeadTie", ["n": Lang.index == 0 ? "Ann and Ben" : "Ann und Ben", "p": "100"]), "nobody leads alone")
        #expect(PodiumLeaderIntent.answer(podium([["Ann"]]), played: true) == t("podiumWaiting", ["n": "3"]))
        #expect(PodiumLeaderIntent.answer(podium([]), played: false) == t("podiumEmpty"))
    }

    @Test func siriNamesAndPlaysTheKingdomOfTheDay() throws {
        try withModel { model in
            let daily = try #require(model.dailyKingdom())
            let answer = DailyKingdomIntent.answer(model)
            #expect(answer.contains(daily.n) && daily.s.allSatisfy { answer.contains(model.cardName($0)) })
            PlayDailyIntent.run(on: model)
            #expect(model.tab == .kingdom)
            #expect(Set(daily.s).isSubset(of: Set(model.currentGame?.kingdom.supply ?? [])))
        }
    }

    @Test func siriOpensACard() {
        withModel { model in
            model.tab = .settings
            OpenCardIntent.run("Village", on: model)
            #expect(model.tab == .kingdom && model.cardRequested == "Village")
        }
    }

    @Test func theIntentOpensTheKingdomAndDeals() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let model = AppModel(data: RandomizerTests.data, directory: dir)
        model.tab = .settings
        NewKingdomIntent.run(on: model)
        #expect(model.tab == .kingdom && model.goDeal)
    }
}
