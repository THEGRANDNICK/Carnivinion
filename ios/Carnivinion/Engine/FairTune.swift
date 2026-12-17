import Foundation

/// The web app's fair music: an original jig on pipe, drone and frame drum (index.html "fair music").
/// Counted in eighths of `eighth` seconds; the A part twice, then the B part twice, then again.
enum FairTune {
    static let eighth = 0.19

    private static let tuneA: [(String, Int)] = [
        ("D5", 2), ("A4", 1), ("D5", 2), ("E5", 1), ("F5", 2), ("E5", 1), ("D5", 2), ("C5", 1),
        ("A4", 2), ("G4", 1), ("A4", 2), ("C5", 1), ("D5", 3), ("A4", 3),
        ("D5", 2), ("A4", 1), ("D5", 2), ("E5", 1), ("F5", 2), ("G5", 1), ("A5", 2), ("G5", 1),
        ("F5", 2), ("E5", 1), ("D5", 2), ("C5", 1), ("D5", 6),
    ]
    private static let tuneB: [(String, Int)] = [
        ("A5", 2), ("G5", 1), ("F5", 2), ("G5", 1), ("A5", 2), ("C6", 1), ("A5", 2), ("G5", 1),
        ("F5", 2), ("E5", 1), ("F5", 2), ("G5", 1), ("A5", 3), ("E5", 3),
        ("F5", 2), ("E5", 1), ("D5", 2), ("E5", 1), ("F5", 2), ("A5", 1), ("G5", 2), ("F5", 1),
        ("E5", 2), ("C5", 1), ("E5", 2), ("G5", 1), ("D5", 6),
    ]
    private static let rootsA = ["D3", "C3", "A2", "D3", "D3", "F3", "C3", "D3"]
    private static let rootsB = ["F3", "C3", "F3", "A2", "D3", "F3", "C3", "D3"]

    /// Melody notes by the eighth they start on: (frequency, length in eighths).
    static let notes: [Int: (Double, Int)] = {
        var notes: [Int: (Double, Int)] = [:]
        var at = 0
        for tune in [tuneA, tuneA, tuneB, tuneB] {
            for (note, length) in tune {
                notes[at] = (frequency(note), length)
                at += length
            }
        }
        return notes
    }()

    /// One bass root for each bar of six eighths.
    static let roots: [Double] = (rootsA + rootsA + rootsB + rootsB).map(frequency)

    static let length = roots.count * 6

    /// Equal temperament from A4 = 440 Hz, for names like "D5" (web `freq`).
    static func frequency(_ note: String) -> Double {
        let steps: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        guard let name = note.first, let step = steps[name], let octave = Int(String(note.last ?? "4")) else { return 440 }
        return 440 * pow(2, Double(step + (octave - 4) * 12 - 9) / 12)
    }
}
