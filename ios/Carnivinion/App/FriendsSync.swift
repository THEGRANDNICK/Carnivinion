import Foundation
import Observation
import Security

/// The connection to the friends sync repository on GitHub (web `ST.sync`), for now its picture pack:
/// the files in the folder "assets" are listed, the ones for the owned boxes downloaded and imported like a .zip.
/// The token stays in the keychain, never in settings.json.
@MainActor
@Observable
final class FriendsSync {
    struct File: Decodable {
        let name: String, path: String, sha: String, size: Int, type: String
    }

    /// The files still to load, or nil before the first check.
    private(set) var todo: [File]?
    private(set) var anyAssets = false
    private(set) var busy: String?

    // MARK: token

    private nonisolated static let account = "sync-token"

    nonisolated static var token: String? {
        get {
            var result: AnyObject?
            let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrAccount: account, kSecReturnData: true]
            guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        }
        set {
            let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrAccount: account]
            SecItemDelete(query as CFDictionary)
            guard let newValue, let data = newValue.data(using: .utf8) else { return }
            var add = query
            add[kSecValueData] = data
            add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    func disconnect(_ model: AppModel) {
        Self.token = nil
        model.settings.syncRepo = ""
        model.settings.syncAssets = [:]
        todo = nil
    }

    /// Whether the repository exists and the token may read it (GitHub answers 404 for both a typo and no access).
    func reachable(_ repo: String) async -> Bool {
        guard let token = Self.token, let url = URL(string: "https://api.github.com/repos/\(repo)") else { return false }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let status = try? await (URLSession.shared.data(for: request).1 as? HTTPURLResponse)?.statusCode
        return status == 200
    }

    // MARK: picture pack

    private func request(_ path: String, repo: String, raw: Bool = false) throws -> URLRequest {
        // each part of the path encoded on its own, so a name with a space, ? or # stays one file
        let path = path.split(separator: "/").map { $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "" }
            .joined(separator: "/")
        guard let token = Self.token, let url = URL(string: "https://api.github.com/repos/\(repo)/contents/\(path)") else {
            throw URLError(.userAuthenticationRequired)
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(raw ? "application/vnd.github.raw" : "application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        return request
    }

    /// Lists "assets" and keeps the files not loaded yet that fit the collection (web `assetCheck`). False when GitHub refused.
    @discardableResult func check(_ model: AppModel) async -> Bool {
        do {
            let (data, response) = try await URLSession.shared.data(for: request("assets", repo: model.settings.syncRepo))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 404 {
                anyAssets = false
                todo = []
                return true
            }
            guard status == 200 else { return false }
            let files = try JSONDecoder().decode([File].self, from: data).filter {
                $0.type == "file" && ["zip", "pdf", "jpg", "jpeg", "png", "webp"].contains(($0.name as NSString).pathExtension.lowercased())
            }
            let owned = Set(model.playableBoxes), boxes = Set(model.data.boxes.map(\.id))
            anyAssets = !files.isEmpty
            todo = files.filter {
                model.settings.syncAssets[$0.path] != $0.sha
                    && SyncCode.wanted($0.name, owned: owned, boxes: boxes, promos: !model.settings.promos.isEmpty)
            }
            return true
        } catch {
            return false
        }
    }

    var megabytes: Int { max(1, Int((Double((todo ?? []).reduce(0) { $0 + $1.size }) / 1_048_576).rounded())) }

    /// Downloads and imports each file (web `assetDownload`). Returns new and updated counts, or nil on failure.
    func load(_ model: AppModel, assets: Assets) async -> (new: Int, updated: Int)? {
        var total = (new: 0, updated: 0)
        for file in todo ?? [] {
            busy = t("assetsDl", ["f": file.name])
            defer { busy = nil }
            do {
                let (download, response) = try await URLSession.shared.download(for: request(file.path, repo: model.settings.syncRepo, raw: true))
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
                let local = FileManager.default.temporaryDirectory.appendingPathComponent(file.name)
                try? FileManager.default.removeItem(at: local)
                try FileManager.default.moveItem(at: download, to: local)
                defer { try? FileManager.default.removeItem(at: local) }
                let report = await assets.importFiles([local], names: AssetNames(data: model.data))
                total.new += report.new
                total.updated += report.updated
                model.settings.syncAssets[file.path] = file.sha
            } catch {
                return nil
            }
        }
        todo = []
        return total
    }
}
