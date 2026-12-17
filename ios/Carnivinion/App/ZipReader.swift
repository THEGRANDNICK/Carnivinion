import Compression
import Foundation

/// Reads the files of a .zip (stored or deflated, no ZIP64), like JSZip does for the web app's import.
/// iOS has no public zip reader, and this is all the import needs.
struct ZipReader {
    struct Entry {
        let name: String
        let method: Int
        let compressedSize: Int
        let size: Int
        let offset: Int
    }

    let data: Data
    let entries: [Entry]

    init?(url: URL) {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        self.init(data: data)
    }

    init?(data: Data) {
        self.data = data
        func u16(_ at: Int) -> Int { at + 2 <= data.count ? Int(data[data.startIndex + at]) | Int(data[data.startIndex + at + 1]) << 8 : 0 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        // the end-of-central-directory record sits in the last 64 KB + 22 bytes
        var end = data.count - 22
        let stop = max(0, data.count - 65_557)
        while end >= stop && u32(end) != 0x0605_4B50 { end -= 1 }
        guard end >= stop else { return nil }
        var at = u32(end + 16)
        var entries: [Entry] = []
        for _ in 0..<u16(end + 10) {
            guard at + 46 <= data.count, u32(at) == 0x0201_4B50 else { return nil }
            let nameLength = u16(at + 28), extra = u16(at + 30), comment = u16(at + 32)
            guard at + 46 + nameLength <= data.count else { return nil }
            let nameData = data.subdata(in: data.startIndex + at + 46 ..< data.startIndex + at + 46 + nameLength)
            let name = (u16(at + 8) & 0x800 != 0 ? String(data: nameData, encoding: .utf8) : nil)
                ?? String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            entries.append(Entry(name: name, method: u16(at + 10), compressedSize: u32(at + 20), size: u32(at + 24), offset: u32(at + 42)))
            at += 46 + nameLength + extra + comment
        }
        self.entries = entries
    }

    /// Larger entries are refused, so a crafted archive can't exhaust memory; rulebooks, the largest files, stay far below.
    static let limit = 150 * 1_048_576

    /// The file's bytes, or nil when it can't be read.
    func contents(of entry: Entry) -> Data? {
        let at = entry.offset
        guard entry.size <= Self.limit, entry.compressedSize <= Self.limit, at + 30 <= data.count else { return nil }
        func u16(_ at: Int) -> Int { Int(data[data.startIndex + at]) | Int(data[data.startIndex + at + 1]) << 8 }
        let start = at + 30 + u16(at + 26) + u16(at + 28)
        guard start + entry.compressedSize <= data.count else { return nil }
        let packed = data.subdata(in: data.startIndex + start ..< data.startIndex + start + entry.compressedSize)
        switch entry.method {
        case 0: return packed
        case 8:
            guard entry.size > 0 else { return Data() }
            var out = Data(count: entry.size)
            let written = out.withUnsafeMutableBytes { dst in
                packed.withUnsafeBytes { src in
                    compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, entry.size,
                                              src.bindMemory(to: UInt8.self).baseAddress!, packed.count, nil, COMPRESSION_ZLIB)
                }
            }
            return written == entry.size ? out : nil
        default: return nil
        }
    }
}
