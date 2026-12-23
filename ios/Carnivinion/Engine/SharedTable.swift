import Foundation

/// What travels between the phones of a SharePlay session (#117): the whole kingdom as its usual share code.
struct TableMessage: Codable, Equatable {
    var code: String
    /// The same for every change of one deal; a new deal gets a new one.
    var round: UUID
    /// Counts the changes; the highest wins, and of two at the same time the same one on every phone.
    var version = 0
    var author: UUID

    func isNewer(than other: TableMessage) -> Bool {
        (version, author.uuidString) > (other.version, other.author.uuidString)
    }
}

/// The rules of the shared table on one phone: which message counts and what this phone has to send.
struct SharedTable {
    let me: UUID
    private(set) var latest: TableMessage
    /// The code of the kingdom on this phone's table, so taking in a change does not send it back.
    private(set) var shown: String

    /// A nonsense number must not block or overflow the count.
    static let versions = 0..<1_000_000_000

    init(me: UUID, start: TableMessage) {
        self.me = me
        latest = start
        shown = start.code
    }

    /// The kingdom of a newer message; nil for an old one or a code that cannot be read.
    mutating func take(_ message: TableMessage, read: (String) -> Kingdom?) -> Kingdom? {
        guard Self.versions.contains(message.version), message.isNewer(than: latest), let kingdom = read(message.code) else { return nil }
        latest = message
        return kingdom
    }

    /// Who sends an older kingdom missed something (a locked phone): the current one goes back.
    func answer(to message: TableMessage) -> TableMessage? { latest.isNewer(than: message) ? latest : nil }

    /// What lies on this phone's table after a message was taken in.
    mutating func settle(_ code: String) { shown = code }

    /// The message to send after this phone changed its table; nil if nothing changed.
    mutating func change(to code: String, newRound: Bool) -> TableMessage? {
        guard code != shown else { return nil }
        shown = code
        latest = TableMessage(code: code, round: newRound ? UUID() : latest.round, version: latest.version + 1, author: me)
        return latest
    }
}
