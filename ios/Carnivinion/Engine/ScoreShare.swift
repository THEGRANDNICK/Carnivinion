import Foundation

/// Results shared without the friends sync, as the website does it: a `#s=` code in a QR code or link, or the file
/// `carnivinion-<date>.json` (index.html `packScores`, `unpackScores`, `scoreCode`, `mergeScores`, `mergeAny`, `mergeGames`).
/// Binary code: base64url of `S`, deflated?, part, total, then (raw-deflated) varints: the names, then per game
/// the id difference, players and winners as bit masks, the points and the kingdom's `#c=` bits.
enum ScoreShare {
    /// One game in a code.
    struct Shared: Equatable {
        var id: String
        var ts: Double
        var res: GameResult
        var kingdom: Kingdom?
    }

    /// What a code holds; `part` of `total` when results came in several codes.
    struct Unpacked: Equatable {
        var names: [String]
        var games: [Shared]
        var part = 1
        var total = 1
    }

    /// The website's file: `{"type":"carnivinion-scores","v":2,"code":…}`.
    struct File: Codable {
        var type = "carnivinion-scores"
        var v = 2
        var code: String
    }

    /// The code QR codes and links carry: newest games first; kingdoms are dropped before games are (web `scoreCode`).
    static func code(_ history: [Game], codes: ShareCode) -> (code: String, n: Int, total: Int)? {
        let games = history.filter { $0.result != nil }
        guard !games.isEmpty else { return nil }
        var n = games.count, kmax = 10, code = pack(games, kmax: kmax, codes: codes)
        while code.count > 1300 && kmax > 0 {
            kmax = max(0, kmax - 3)
            code = pack(games, kmax: kmax, codes: codes)
        }
        while code.count > 1300 && n > 5 {
            n = Int(Double(n) * 0.8)
            code = pack(Array(games.prefix(n)), kmax: 0, codes: codes)
        }
        return (code, n, games.count)
    }

    /// Every result with every kingdom, for the file (web `shareScoreFile`).
    static func file(_ history: [Game], codes: ShareCode) -> Data? {
        let games = history.filter { $0.result != nil }
        return try? JSONEncoder().encode(File(code: pack(games, kmax: games.count, codes: codes)))
    }

    /// The code in a file, if it is the website's results file.
    static func code(inFile data: Data) -> String? {
        guard let file = try? JSONDecoder().decode(File.self, from: data), file.type == "carnivinion-scores", !file.code.isEmpty
        else { return nil }
        return file.code
    }

    /// The file's name, with today's date like the website's.
    static func fileName(_ date: Date = Date()) -> String {
        "carnivinion-" + String(ISO8601DateFormatter().string(from: date).prefix(10)) + ".json"
    }

    // MARK: binary code

    /// Web `packScores`: the first `kmax` games keep their kingdom.
    static func pack(_ games: [Game], part: Int = 1, total: Int = 1, kmax: Int = 10, codes: ShareCode) -> String {
        var names: [String] = []
        for name in games.flatMap({ $0.result?.p ?? [] }) where !names.contains(name) { names.append(name) }
        names = Array(names.prefix(30))
        var a: [UInt8] = []
        put(&a, names.count)
        for name in names {
            put(&a, name.utf8.count)
            a += Array(name.utf8)
        }
        put(&a, games.count)
        var prev = 0
        for (gi, game) in games.enumerated() {
            let res = game.result ?? GameResult()
            // a time stamp; anything wilder (a hand-made sync file) is kept in range so the sums cannot overflow
            let id = min(max(number(String(game.syncKey.drop(while: { $0 == "h" }))), 0), 1 << 52)
            put(&a, zigzag(id - prev))
            prev = id
            let mask = { (list: [String]) in list.reduce(0) { m, n in names.firstIndex(of: n).map { m | 1 << $0 } ?? m } }
            let pm = mask(res.p), wm = mask(res.w)
            put(&a, pm)
            put(&a, wm)
            for (i, name) in names.enumerated() where pm & (1 << i) != 0 {
                put(&a, res.pts[name].map { zigzag(Int((Self.sane($0) + 0.5).rounded(.down))) + 1 } ?? 0)
            }
            let bits = gi < kmax && !game.kingdom.supply.isEmpty ? ShareCode.unbase64URL(codes.encode(game.kingdom)) ?? [] : []
            put(&a, bits.count)
            a += bits
        }
        let zipped = deflate(a)
        let body = zipped.flatMap { $0.count < a.count ? $0 : nil }
        return ShareCode.base64URL([0x53, body == nil ? 0 : 1, UInt8(part & 255), UInt8(total & 255)] + (body ?? a))
    }

    /// Web `unpackScores`, and the older text code `S1~…` (web `mergeScores`) when it is not the binary one.
    static func unpack(_ code: String, codes: ShareCode) -> Unpacked? {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let all = ShareCode.unbase64URL(text), all.count >= 4 else { return nil }
        if all[0] == 0x53, all[1] <= 1, let found = try? unpackBinary(all, codes: codes) { return found }
        return unpackText(all, codes: codes)
    }

    private struct End: Error {}

    /// Reads the web's varints and byte runs (`vget`), refusing to run past the end.
    private struct Reader {
        let body: [UInt8]
        var p = 0

        mutating func get() throws -> Int {
            var v = 0, m = 1
            while true {
                guard p < body.count, m < 1 << 56 else { throw End() }
                let b = Int(body[p])
                p += 1
                v += (b & 127) * m
                m *= 128
                if b & 128 == 0 { return v }
            }
        }

        mutating func bytes(_ count: Int) throws -> [UInt8] {
            guard count >= 0, p + count <= body.count else { throw End() }
            defer { p += count }
            return Array(body[p..<p + count])
        }
    }

    private static func unpackBinary(_ all: [UInt8], codes: ShareCode) throws -> Unpacked {
        var body = Array(all[4...])
        if all[1] == 1 {
            // a code fits in a QR code or a link: a bigger one is not ours, and could inflate a thousandfold
            guard body.count <= 16_384, let inflated = inflate(body) else { throw End() }
            body = inflated
        }
        var r = Reader(body: body)
        var names: [String] = []
        for _ in 0..<(try r.get()) {
            let length = try r.get()
            names.append(String(decoding: try r.bytes(length), as: UTF8.self))
        }
        var games: [Shared] = [], prev = 0
        for _ in 0..<(try r.get()) {
            let (id, overflow) = prev.addingReportingOverflow(unzigzag(try r.get()))
            guard !overflow else { throw End() }
            prev = id
            let pm = try r.get(), wm = try r.get()
            var res = GameResult()
            for (i, name) in names.enumerated() {
                if pm & (1 << i) != 0 {
                    res.p.append(name)
                    let v = try r.get()
                    if v > 0 { res.pts[name] = Double(unzigzag(v - 1)) }
                }
                if wm & (1 << i) != 0 { res.w.append(name) }
            }
            let length = try r.get()
            let bits = try r.bytes(length)
            let kingdom = bits.isEmpty ? nil : codes.decode(ShareCode.base64URL(bits))
            games.append(Shared(id: "h\(id)", ts: Double(id), res: res, kingdom: kingdom))
        }
        return Unpacked(names: names, games: games, part: Int(all[2]), total: Int(all[3]))
    }

    /// `S1~names~~id36!kingdom!players!winners!points|…` with names and the kingdom's `#q=` text code.
    private static func unpackText(_ all: [UInt8], codes: ShareCode) -> Unpacked? {
        guard let raw = String(bytes: all, encoding: .utf8), raw.hasPrefix("S1~") else { return nil }
        let halves = String(raw.dropFirst(3)).components(separatedBy: "~~")
        let names = halves[0].isEmpty ? [] : halves[0].components(separatedBy: "~")
        let body = halves.count > 1 ? halves[1] : ""
        let games = body.split(separator: "|").compactMap { line -> Shared? in
            let f = line.components(separatedBy: "!")
            let field = { (i: Int) in i < f.count ? f[i] : "" }
            guard let ts = Int(field(0), radix: 36) else { return nil }
            let who = { (i: Int) in field(i).split(separator: ",").compactMap { Int($0, radix: 36) }
                .compactMap { names.indices.contains($0) ? names[$0] : nil } }
            var res = GameResult(p: who(2), w: who(3))
            let points = field(4).components(separatedBy: ",")
            for (i, name) in res.p.enumerated() where i < points.count {
                if let value = Double(points[i]), value == Self.sane(value) { res.pts[name] = value }
            }
            return Shared(id: "h\(ts)", ts: Double(ts), res: res, kingdom: codes.decodeText(field(1)))
        }
        return Unpacked(names: names, games: games)
    }

    // MARK: merge

    /// Web `mergeGames`: a game known here gets the result if it has none; a new one comes with its kingdom, or none.
    static func merge(_ shared: Unpacked, into history: inout [Game], people: inout [String]) -> (added: Int, known: Int) {
        var added = 0, known = 0
        for entry in shared.games {
            if let i = history.firstIndex(where: { $0.syncKey == entry.id }) {
                if history[i].result == nil {
                    history[i].result = entry.res
                    added += 1
                } else {
                    known += 1
                }
                continue
            }
            var game = Game(kingdom: entry.kingdom ?? Kingdom(boxes: [], supply: [], landscapes: []))
            game.date = Date(timeIntervalSince1970: entry.ts / 1000)
            game.syncID = entry.id
            game.result = entry.res
            history.append(game)
            added += 1
        }
        for name in shared.names where !name.isEmpty && !people.contains(name) { people.append(name) }
        history.sort { $0.date > $1.date }
        return (added, known)
    }

    // MARK: helpers

    private static func put(_ a: inout [UInt8], _ value: Int) {
        var v = max(0, value)
        while v >= 128 {
            a.append(UInt8(v % 128 | 128))
            v /= 128
        }
        a.append(UInt8(v))
    }

    /// Points as a player could score them: "nan", "inf" or 1e300 would stop the history from saving or crash on sharing.
    static func sane(_ points: Double) -> Double { points.isFinite ? min(max(points, -1_000_000), 1_000_000) : 0 }

    private static func zigzag(_ n: Int) -> Int { n >= 0 ? n * 2 : -n * 2 - 1 }
    private static func unzigzag(_ v: Int) -> Int { v % 2 == 1 ? -(v + 1) / 2 : v / 2 }

    /// JavaScript's `parseInt(text, 10) || 0`: the leading digits.
    private static func number(_ text: String) -> Int {
        let digits = text.prefix { $0 == "-" || $0.isASCII && $0.isNumber }
        return Int(digits) ?? 0
    }

    /// Raw deflate, as the browser's `CompressionStream('deflate-raw')`; Foundation's zlib is the raw format.
    private static func deflate(_ bytes: [UInt8]) -> [UInt8]? {
        (try? (Data(bytes) as NSData).compressed(using: .zlib)).map { [UInt8]($0 as Data) }
    }

    private static func inflate(_ bytes: [UInt8]) -> [UInt8]? {
        (try? (Data(bytes) as NSData).decompressed(using: .zlib)).map { [UInt8]($0 as Data) }
    }
}
