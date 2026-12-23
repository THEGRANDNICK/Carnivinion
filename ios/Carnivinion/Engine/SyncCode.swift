import Foundation

/// The web app's friends sync: a GitHub repository with the results file and a folder "assets" for the picture pack.
enum SyncCode {
    /// Repository and token from a sync link (`…#y=<code>`) or the bare code: base64url of `{"r": repo, "t": token}`
    /// (web `syncCodeSheet` / `syncJoin`).
    static func parse(_ text: String) -> (repo: String, token: String)? {
        var code = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = code.range(of: "[#&]y=", options: .regularExpression) {
            code = String(code[range.upperBound...].prefix { $0 != "&" })
        }
        var base64 = code.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let repo = json["r"] as? String, let token = json["t"] as? String, !repo.isEmpty, !token.isEmpty
        else { return nil }
        return (repo, token)
    }

    /// The invite link for friends, the same as in the QR code; `parse` reads it back.
    static func link(repo: String, token: String) -> URL? {
        guard let json = try? JSONSerialization.data(withJSONObject: ["r": repo, "t": token], options: [.sortedKeys, .withoutEscapingSlashes]) else { return nil }
        return URL(string: websiteURL + "#y=" + ShareCode.base64URL([UInt8](json)))
    }

    /// `owner/repo` from what was typed: a GitHub address, `.git` and trailing slashes go; nil if it is not `owner/repo`
    /// (web `syncsave`; `.` and `..` are refused as well, so the address cannot leave the repository).
    static func repo(_ text: String) -> String? {
        var repo = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for pattern in ["^https?://github\\.com/", "/+$", "\\.git$"] {
            repo = repo.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        guard repo.range(of: "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", options: .regularExpression) != nil,
              !repo.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else { return nil }
        return repo
    }

    /// A pack's file name without its ending, and the part's number: "seaside-2.zip" → "seaside", "2".
    static func pack(_ name: String) -> (base: String, part: String) {
        let base = name.range(of: ".", options: .backwards).map { String(name[..<$0.lowerBound]) } ?? name
        guard let dash = base.range(of: "-\\d+$", options: .regularExpression) else { return (base, "") }
        return (String(base[..<dash.lowerBound]), String(base[dash].dropFirst()))
    }

    /// Whether a file in "assets" is for this collection: `seaside.zip`, `seaside-2.zip` only with Seaside owned,
    /// `cornucopia_guilds.zip` with either box, `promo.zip` with promos; anything else (common.zip, packs) always (web `assetWanted`).
    static func wanted(_ name: String, owned: Set<String>, boxes: Set<String>, promos: Bool) -> Bool {
        let base = pack(name).base
        if base == "cornucopia_guilds" { return owned.contains("cornucopia") || owned.contains("guilds") }
        if base == "promo" { return owned.contains("promo") || promos }
        if boxes.contains(base) { return owned.contains(base) }
        return true
    }
}
