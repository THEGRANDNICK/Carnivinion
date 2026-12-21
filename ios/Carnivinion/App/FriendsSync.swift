import Foundation
import Observation
import Security
import UIKit

/// The connection to the friends sync repository on GitHub (web `ST.sync`): the shared results file
/// `carnivinion-scores.json` and the picture pack in the folder "assets".
/// The token and this device's id stay in the keychain, never in settings.json.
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
    /// How much of the picture pack is loaded, 0 to 1, while it loads.
    private(set) var progress: Double?
    /// "Load the group's pictures now?" right after connecting, as on the website.
    var offer = false

    // MARK: token

    nonisolated static var token: String? {
        get { keychain("sync-token") }
        set { setKeychain("sync-token", newValue) }
    }

    /// This device in the shared list (web `ST.deviceId`). In the keychain it survives updates and a new install (#14).
    nonisolated static var deviceID: String {
        get {
            if let id = keychain("device-id") { return id }
            let id = "d" + String(UUID().uuidString.lowercased().filter(\.isLetter).prefix(8))
            setKeychain("device-id", id)
            return id
        }
        set { setKeychain("device-id", newValue) }
    }

    private nonisolated static func keychain(_ account: String) -> String? {
        var result: AnyObject?
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrAccount: account, kSecReturnData: true]
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private nonisolated static func setKeychain(_ account: String, _ value: String?) {
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrAccount: account]
        SecItemDelete(query as CFDictionary)
        guard let value, let data = value.data(using: .utf8) else { return }
        var add = query
        add[kSecValueData] = data
        add[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    func disconnect(_ model: AppModel) {
        PackDownloads.shared.cancel()
        Self.token = nil
        model.settings.syncRepo = ""
        model.settings.syncAssets = [:]
        model.settings.sync = SyncState()
        claimable = []
        offer = false
        todo = nil
    }

    /// Connects with a repository and token, or with the website's sync link (`#y=`, also from a QR code), shares the
    /// results and looks for the picture pack. False, with a toast, when it did not work.
    func join(_ text: String, token: String = "", model: AppModel) async -> Bool {
        let link = SyncCode.parse(text)
        guard let name = SyncCode.repo(link?.repo ?? text) else {
            model.toast = t("syncNeed")
            return false
        }
        guard !syncing else { return false }
        // a sync already working stays as it was when the new one does not work (web keeps only the tombstones)
        let before = (token: Self.token, repo: model.settings.syncRepo, state: model.settings.sync, assets: model.settings.syncAssets)
        // the merge goes in before the upload: if the upload is refused, the other group's games go out again
        let kept = (history: model.history, people: model.settings.people, profiles: model.settings.profiles, fame: model.settings.fame)
        Self.token = link?.token ?? token.trimmingCharacters(in: .whitespacesAndNewlines)
        model.settings.syncRepo = name
        var fresh = SyncState()
        fresh.del = before.state.del
        fresh.name = before.state.name
        model.settings.sync = fresh
        if name != before.repo { model.settings.syncAssets = [:] }
        guard await reachable(name), await sync(model, joining: true) else {
            if model.history != kept.history { model.history = kept.history }
            (model.settings.people, model.settings.profiles, model.settings.fame) = (kept.people, kept.profiles, kept.fame)
            if before.repo.isEmpty {
                disconnect(model)
            } else {
                Self.token = before.token
                (model.settings.syncRepo, model.settings.sync, model.settings.syncAssets) = (before.repo, before.state, before.assets)
            }
            model.toast = t("syncFail")
            return false
        }
        model.toast = t("syncJoined")
        FairAudio.shared.fanfare()
        await check(model)
        offer = todo?.isEmpty == false
        return true
    }

    // MARK: results

    private static let file = "carnivinion-scores.json"
    private(set) var syncing = false
    /// A change came in while a sync was running: one more round afterwards.
    private var again = false
    /// Devices in the file when this device connected and is not among them yet: "Which device is this?" (#14).
    var claimable: [(id: String, device: ScoreFile.Device)] = []

    /// "iPhone · App" or "iPad · App", shown under the name in the device list (#14).
    static var kind: String { "\(UIDevice.current.model) · App" }

    /// Reads the shared file, takes in what is new, writes back what changed (web `syncNow`). Tries twice when another
    /// device wrote in between. Returns false when GitHub could not be reached.
    @discardableResult func sync(_ model: AppModel, joining: Bool = false) async -> Bool {
        guard !model.settings.syncRepo.isEmpty else { return false }
        guard !syncing else {
            again = true
            return false
        }
        syncing = true
        defer {
            syncing = false
            if again {
                again = false
                Task { await sync(model) }
            }
        }
        let codes = ShareCode(data: model.data)
        for _ in 0..<2 {
            do {
                let (remote, sha) = try await fetch(model.settings.syncRepo)
                let known = remote.devices.filter { $0.value.removed == nil && $0.key != Self.deviceID }
                    .map { (id: $0.key, device: $0.value) }
                    .sorted { $0.device.last > $1.device.last }
                var local = local(model, codes: codes)
                local.merge(remote)
                // taken in at once, so nothing done here while the upload runs is overwritten afterwards
                apply(local, to: model)
                let out = local.payload
                if out.normalized != remote.normalized {
                    let written = try await write(out, sha: sha, repo: model.settings.syncRepo, name: local.deviceName)
                    if !written { continue }
                }
                if joining, remote.devices[Self.deviceID] == nil { claimable = known }
                model.settings.sync.last = local.now
                model.settings.sync.error = nil
                return true
            } catch {
                model.settings.sync.error = "offline"
                return false
            }
        }
        model.settings.sync.error = "conflict"
        return false
    }

    /// Picking a known device in "Which device is this?": this device takes over its id, so no double is written (#14).
    func claim(_ id: String?, model: AppModel) async {
        claimable = []
        guard let id else { return }
        let old = Self.deviceID
        Self.deviceID = id
        var local = local(model, codes: ShareCode(data: model.data))
        local.state.remove(device: old, now: local.now)   // the entry written while connecting
        local.claim(id)
        apply(local, to: model)
        await sync(model)
    }

    private struct Content: Decodable { let sha: String; let content: String }

    /// The earlier versions of the shared file (web `syncHistory`), or nil when GitHub could not be reached.
    func versions(_ model: AppModel) async -> [SyncCommit]? {
        guard let token = Self.token, var url = URL(string: "https://api.github.com/repos/\(model.settings.syncRepo)/commits") else {
            return nil
        }
        url.append(queryItems: [URLQueryItem(name: "path", value: Self.file), URLQueryItem(name: "per_page", value: "40")])
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        guard let answer = try? await URLSession.shared.data(for: request),
              (answer.1 as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? SyncCommit.list(answer.0)
    }

    /// Brings back all results of an earlier version for everyone (web `syncRestore`). How many and whether the friends
    /// have them already (else the next sync takes them along), or nil when the old version could not be read.
    func restore(_ sha: String, model: AppModel) async -> (count: Int, synced: Bool)? {
        guard let old = try? await fetch(model.settings.syncRepo, ref: sha).0 else { return nil }
        var local = local(model, codes: ShareCode(data: model.data))
        let count = local.restore(old)
        apply(local, to: model)
        return (count, await sync(model))
    }

    /// The shared file and its sha; an empty file when there is none yet (404). With `ref`, the file as it was then.
    private func fetch(_ repo: String, ref: String? = nil) async throws -> (ScoreFile, String?) {
        var request = try request(Self.file, repo: repo)
        if let ref { request.url?.append(queryItems: [URLQueryItem(name: "ref", value: ref)]) }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404, ref == nil { return (ScoreFile(), nil) }
        guard status == 200 else { throw URLError(.badServerResponse) }
        let item = try JSONDecoder().decode(Content.self, from: data)
        // never read an unreadable file as empty: writing back would wipe the friends' results
        guard let bytes = Data(base64Encoded: item.content.filter { !$0.isWhitespace }) else { throw URLError(.cannotDecodeContentData) }
        return (try JSONDecoder().decode(ScoreFile.self, from: bytes), item.sha)
    }

    private func local(_ model: AppModel, codes: ShareCode) -> SyncLocal {
        let name = model.settings.sync.name.isEmpty ? model.settings.lastPlayers.first ?? "" : model.settings.sync.name
        return SyncLocal(state: model.settings.sync, history: model.history, people: model.settings.people,
                         profiles: model.settings.profiles,
                         deviceID: Self.deviceID, deviceName: name, kind: Self.kind, now: (Date().timeIntervalSince1970 * 1000).rounded(),
                         decode: codes.decode, encode: codes.encode)
    }

    private func apply(_ local: SyncLocal, to model: AppModel) {
        model.settings.sync = local.state
        model.settings.people = local.people
        model.settings.profiles = local.profiles
        if local.history != model.history { model.history = local.history }
        model.celebrate()
    }

    /// False when another device wrote in between (409/422): read again and merge once more.
    private func write(_ file: ScoreFile, sha: String?, repo: String, name: String) async throws -> Bool {
        var request = try request(Self.file, repo: repo)
        request.httpMethod = "PUT"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        struct Put: Encodable { let message: String; let content: String; let sha: String? }
        let body = Put(message: "Carnivinion – " + (name.isEmpty ? Self.deviceID : name),
                       content: try encoder.encode(file).base64EncodedString(), sha: sha)
        request.httpBody = try JSONEncoder().encode(body)
        let status = (try await URLSession.shared.data(for: request).1 as? HTTPURLResponse)?.statusCode ?? 0
        if status == 409 || status == 422 { return false }
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse) }
        return true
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
            // packs loaded at 900 px are offered once more, for the sharper card sheet (2026-12-21)
            if model.settings.pictureSide < Assets.side {
                model.settings.syncAssets = [:]
                model.settings.pictureSide = Assets.side
            }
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

    /// Downloads and imports each file (web `assetDownload`). The downloads go on when the app is left
    /// (`PackDownloads`); what arrived is imported even when another file failed. Nil on failure.
    func load(_ model: AppModel, assets: Assets) async -> (new: Int, updated: Int)? {
        while importing { try? await Task.sleep(for: .milliseconds(200)) }   // what it imports is not loaded again
        let files = (todo ?? []).filter { model.settings.syncAssets[$0.path] != $0.sha }
        let all = Double(max(1, files.reduce(0) { $0 + $1.size }))
        let shas = Set(files.map(\.sha)), downloads = PackDownloads.shared
        progress = 0
        busy = t("assetsBg")
        defer { progress = nil; busy = nil }
        downloads.changed = { [weak self] in
            guard let self, self.progress != nil else { return }   // late news after the end is dropped
            self.progress = min(1, Double(downloads.written.filter { shas.contains($0.key) }.values.reduce(0, +)) / all)
        }
        let repo = model.settings.syncRepo
        guard let items = try? files.map({
            PackDownloads.Item(sha: $0.sha, name: $0.name, request: try request($0.path, repo: repo, raw: true))
        }) else { return nil }
        let arrived = await downloads.load(items)
        let total = await importWaiting(model, assets: assets)
        guard arrived else { return nil }
        todo = []
        return total
    }

    private var importing = false

    /// Imports the files the background downloads left in `PackDownloads.folder`, also those finished while the app
    /// was away or ended; then forgets them. Called by `load` and whenever the app comes back.
    @discardableResult func importWaiting(_ model: AppModel, assets: Assets) async -> (new: Int, updated: Int) {
        while importing { try? await Task.sleep(for: .milliseconds(200)) }
        importing = true
        defer { importing = false }
        var total = (new: 0, updated: 0)
        for (sha, file) in PackDownloads.waiting() {
            busy = t("assetsDl", ["f": file.lastPathComponent])
            let report = await assets.importFiles([file], names: AssetNames(data: model.data))
            total.new += report.new
            total.updated += report.updated
            model.settings.syncAssets["assets/" + file.lastPathComponent] = sha   // the folder `check` lists
            try? FileManager.default.removeItem(at: file)
        }
        busy = progress == nil ? nil : t("assetsBg")
        todo = todo?.filter { model.settings.syncAssets[$0.path] != $0.sha }
        return total
    }
}
