import XCTest
@testable import Carnivinion

final class FairTuneTests: XCTestCase {
    func testFrequencies() {
        XCTAssertEqual(FairTune.frequency("A4"), 440, accuracy: 0.001)
        XCTAssertEqual(FairTune.frequency("D5"), 587.33, accuracy: 0.01)
        XCTAssertEqual(FairTune.frequency("A2"), 110, accuracy: 0.001)
        XCTAssertEqual(FairTune.frequency("C6"), 1046.5, accuracy: 0.01)
    }

    /// Four phrases of eight bars of six eighths, the melody filling every eighth without gaps or overlaps.
    func testSongFillsEveryBar() {
        XCTAssertEqual(FairTune.length, 192)
        XCTAssertEqual(FairTune.roots.count, 32)
        let last = FairTune.notes.keys.max() ?? 0
        XCTAssertEqual(last + (FairTune.notes[last]?.1 ?? 0), FairTune.length)
        var at = 0
        while at < FairTune.length {
            guard let note = FairTune.notes[at] else { return XCTFail("no note at eighth \(at)") }
            at += note.1
        }
    }
}
