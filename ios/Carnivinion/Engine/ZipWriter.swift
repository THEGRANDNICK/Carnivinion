import Foundation

/// Writes a .zip of stored (not compressed) files, like the web's backup (`exportPhotos`, JSZip); `ZipReader` reads it back.
/// The bytes go out piece by piece, so a large pack of rulebooks never sits in memory at once. No ZIP64: below 4 GB.
struct ZipWriter {
    private let write: (Data) -> Void
    private var offset = 0
    private var directory = Data()
    private var count = 0

    init(write: @escaping (Data) -> Void) {
        self.write = write
    }

    mutating func add(_ name: String, _ data: Data) {
        let nameBytes = Data(name.utf8)
        // version 2.0, UTF-8 name, stored, 1980-01-01 0:00, checksum, sizes, name length, no extra field
        var fields = Data()
        for (value, bytes) in [(20, 2), (0x800, 2), (0, 2), (0, 2), (0x21, 2), (Int(Self.crc32(data)), 4),
                               (data.count, 4), (data.count, 4), (nameBytes.count, 2), (0, 2)] {
            fields.append(little: value, bytes)
        }
        let local = Data([0x50, 0x4B, 0x03, 0x04]) + fields + nameBytes
        var central = Data([0x50, 0x4B, 0x01, 0x02])
        central.append(little: 20, 2)
        central += fields
        // no comment, disk 0, no attributes, where the file starts
        for (value, bytes) in [(0, 2), (0, 2), (0, 2), (0, 4), (offset, 4)] { central.append(little: value, bytes) }
        directory += central + nameBytes
        write(local)
        write(data)
        offset += local.count + data.count
        count += 1
    }

    /// Writes the table of contents; call once, after the last file.
    mutating func finish() {
        var end = Data([0x50, 0x4B, 0x05, 0x06])
        for (value, bytes) in [(0, 4), (count, 2), (count, 2), (directory.count, 4), (offset, 4), (0, 2)] {
            end.append(little: value, bytes)
        }
        write(directory)
        write(end)
    }

    private static let table: [UInt32] = (0..<256).map { index in
        (0..<8).reduce(UInt32(index)) { crc, _ in crc & 1 == 1 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1 }
    }

    /// The zip's CRC-32 checksum.
    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        data.withUnsafeBytes { bytes in
            for byte in bytes { crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
        }
        return crc ^ 0xFFFF_FFFF
    }
}

private extension Data {
    mutating func append(little value: Int, _ bytes: Int) {
        for index in 0..<bytes { append(UInt8((value >> (8 * index)) & 0xFF)) }
    }
}
