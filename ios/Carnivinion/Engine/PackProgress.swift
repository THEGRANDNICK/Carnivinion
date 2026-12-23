import Foundation

/// How far a load of the group's picture packs is: each pack from waiting over loading and saving to done.
/// The total only ever goes forward (#122). A pack's own percentage is the real one: if its download has to start over,
/// that shows, or it seems to stand still (#131).
struct PackProgress: Equatable {
    enum State: Equatable { case waiting, loading, saving, done }

    struct Pack: Equatable, Identifiable {
        let id: String, name: String, size: Int
        fileprivate(set) var loaded = 0
        fileprivate(set) var current = 0
        fileprivate(set) var state = State.waiting

        init(id: String, name: String, size: Int) {
            self.id = id
            self.name = name
            self.size = max(1, size)
        }

        var percent: Int { current * 100 / size }
    }

    private(set) var packs: [Pack]

    init(_ packs: [Pack]) { self.packs = packs }

    /// The newest news on one pack: the bytes loaded so far, whether its file has arrived, whether its pictures are in.
    mutating func update(_ id: String, bytes: Int, arrived: Bool, done: Bool) {
        guard let index = packs.firstIndex(where: { $0.id == id }), packs[index].state != .done else { return }
        let full = arrived || done || packs[index].state == .saving
        packs[index].loaded = full ? packs[index].size : min(packs[index].size, max(packs[index].loaded, bytes))
        packs[index].current = full ? packs[index].size : min(packs[index].size, bytes)
        packs[index].state = done ? .done : full ? .saving : packs[index].current > 0 ? .loading : .waiting
    }

    var done: Int { packs.filter { $0.state == .done }.count }
    var bytes: Int { packs.reduce(0) { $0 + $1.loaded } }
    var size: Int { packs.reduce(0) { $0 + $1.size } }

    /// 0 to 1. Saving the pictures counts for a tenth, so the bar is full only when everything is in.
    var fraction: Double {
        let saved = packs.reduce(0) { $0 + ($1.state == .done ? $1.size : 0) }
        return size == 0 ? 0 : (Double(bytes) * 0.9 + Double(saved) * 0.1) / Double(size)
    }

    /// What is being worked on, for the one line iOS shows: the pack being saved, else the one furthest along.
    var current: Pack? {
        packs.first { $0.state == .saving } ?? packs.filter { $0.state == .loading }.max { $0.percent < $1.percent }
    }
}
