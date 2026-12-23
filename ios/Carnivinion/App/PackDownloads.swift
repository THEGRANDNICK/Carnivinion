import CryptoKit
import Foundation

/// The picture pack's downloads in a background URLSession: they go on when the app is left, and iOS finishes them
/// even if it ends the app meanwhile. A finished file waits in Application Support/Packs/<sha>/<name> until the app
/// imports it (`FriendsSync.load`), so a pack is never loaded twice.
/// All state is touched on the main queue only: the session delivers its events there.
final class PackDownloads: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    static let shared = PackDownloads()
    static let identifier = "de.nicolasvogt.carnivinion.packs"
    static let folder = URL.applicationSupportDirectory.appending(path: "Packs", directoryHint: .isDirectory)

    /// Given by iOS when it woke the app for finished downloads; called once all their events are in.
    var finishEvents: (() -> Void)?
    /// Bytes loaded so far per file (`describe`); the load looks at it twice a second.
    private(set) var written: [String: Int64] = [:]
    /// Called on the main queue when the last download ended and no `load` waits for it (one left from before).
    var idle: (@MainActor () -> Void)?
    private var running: Set<String> = []
    private var failed = false
    /// Files moved into `folder` whose download has not reported its end yet.
    private var landed: Set<String> = []
    /// The player stopped the load: nothing is tried again.
    private var stopped = false
    /// How often each file was tried again in this load.
    private var tries: [String: Int] = [:]
    private var callers: [CheckedContinuation<Bool, Never>] = []

    lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.identifier)
        config.sessionSendsLaunchEvents = true
        config.isDiscretionary = false
        // few at a time and patient: a pack waiting too long for its turn or on slow Wi-Fi would start over from zero
        config.httpMaximumConnectionsPerHost = 2
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 6 * 3600   // not the default 7 days: without a network the load ends in a failure
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    struct Item { let sha: String, name: String, size: Int, request: URLRequest }

    /// Downloads the files not waiting or loading yet, and returns once none is loading any more: true when all arrived.
    @MainActor func load(_ files: [Item]) async -> Bool {
        // downloads from before, also from before the app was ended; those of an older version cannot go on after an
        // interruption, so they are loaded anew
        var old = await session.allTasks.filter { $0.state == .running || $0.state == .suspended }
        for task in old where task.originalRequest?.value(forHTTPHeaderField: "Accept-Encoding") != "identity" {
            task.taskDescription = nil   // its end is nobody's news
            task.cancel()
        }
        old.removeAll { $0.taskDescription == nil }
        running.formUnion(old.compactMap(\.taskDescription))
        let done = Set(Self.waiting().map { Self.describe($0.sha, $0.file.lastPathComponent) })
        failed = false
        tries = [:]
        stopped = false
        for task in old { if let key = task.taskDescription, task.countOfBytesReceived > 0 { written[key] = task.countOfBytesReceived } }
        for file in files {
            let key = Self.describe(file.sha, file.name)
            if done.contains(key) || running.contains(key) { continue }
            let task = session.downloadTask(with: file.request)
            task.taskDescription = key
            task.countOfBytesClientExpectsToReceive = Int64(file.size)   // kept with the task, for `pending`
            running.insert(key)
            task.resume()
        }
        if running.isEmpty { return true }
        return await withCheckedContinuation { callers.append($0) }
    }

    /// The files still loading or waiting to be imported, also from before the app was ended.
    @MainActor func pending() async -> [(sha: String, name: String, size: Int)] {
        let tasks = await session.allTasks.filter { $0.state == .running || $0.state == .suspended }
        let waiting = Self.waiting().map { item -> (sha: String, name: String, size: Int) in
            (item.sha, item.file.lastPathComponent, (try? item.file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        return waiting + tasks.compactMap { task -> (sha: String, name: String, size: Int)? in
            guard let parts = task.taskDescription?.split(separator: "/", maxSplits: 1), parts.count == 2 else { return nil }
            return (String(parts[0]), String(parts[1]), Int(max(task.countOfBytesExpectedToReceive, task.countOfBytesClientExpectsToReceive)))
        }
    }

    static func describe(_ sha: String, _ name: String) -> String { sha + "/" + name }

    /// Stops every download; files that have arrived stay and are still imported, and the next load gets only the rest.
    @MainActor func stop() {
        stopped = true
        session.getAllTasks { $0.forEach { $0.cancel() } }
    }

    /// Stops every download and forgets the files waiting (sync turned off: the token must not be used any more).
    @MainActor func cancel() {
        stop()
        try? FileManager.default.removeItem(at: Self.folder)
    }

    /// The finished files waiting to be imported.
    static func waiting(in folder: URL = folder) -> [(sha: String, file: URL)] {
        let fm = FileManager.default
        let shas = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        // two names with the same content share a sha, so a folder can hold more than one file
        return shas.sorted { $0.lastPathComponent < $1.lastPathComponent }.flatMap { dir in
            ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
                .sorted { $0.lastPathComponent < $1.lastPathComponent }.map { (dir.lastPathComponent, $0) }
        }
    }

    // MARK: URLSessionDownloadDelegate (on the main queue)

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // the file is gone once this returns: move it now, and only a full one (206: the rest of an interrupted download)
        let size = (try? location.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        guard [200, 206].contains((downloadTask.response as? HTTPURLResponse)?.statusCode),
              Self.complete(size, expected: downloadTask.countOfBytesClientExpectsToReceive),
              let key = downloadTask.taskDescription else { return }
        let parts = key.split(separator: "/", maxSplits: 1)
        guard parts.count == 2 else { return }
        let dir = Self.folder.appending(path: String(parts[0]), directoryHint: .isDirectory), file = dir.appending(path: String(parts[1]))
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var folder = Self.folder   // waiting packs are no backup's business
        var keys = URLResourceValues()
        keys.isExcludedFromBackup = true
        try? folder.setResourceValues(keys)
        try? FileManager.default.removeItem(at: file)
        if (try? FileManager.default.moveItem(at: location, to: file)) != nil { landed.insert(key) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if let key = downloadTask.taskDescription { written[key] = totalBytesWritten }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let key = task.taskDescription else { return }
        if landed.remove(key) == nil {
            if let next = again(task, error as? URLError) {
                next.taskDescription = key
                next.countOfBytesClientExpectsToReceive = task.countOfBytesClientExpectsToReceive
                next.resume()
                running.insert(key)
                if callers.isEmpty { MainActor.assumeIsolated { idle?() } }   // after a force quit: shown like any load
                return
            }
            failed = true
        }
        running.remove(key)
        written[key] = nil   // the same pack loaded again starts at zero
        guard running.isEmpty else { return }
        if callers.isEmpty { MainActor.assumeIsolated { idle?() } }
        let ok = !failed
        callers.forEach { $0.resume(returning: ok) }
        callers = []
    }

    enum Next: Equatable { case rest(Data), same, other(URLRequest), giveUp }

    /// What follows a download that ended without its file, at most three times (#131): the rest of it if iOS kept the
    /// beginning, the same address after a broken connection, the API after an answer that was not the file.
    static func next(after error: URLError?, tries: Int, request: URLRequest) -> Next {
        guard tries < 3 else { return .giveUp }
        guard let error else { return fallback(request).map(Next.other) ?? .giveUp }
        // cancelled without a reason: the player did; with one: iOS did, as after a force quit. Timed out: hours without a network
        if error.code == .timedOut || (error.code == .cancelled && error.backgroundTaskCancelledReason == nil) { return .giveUp }
        return error.downloadTaskResumeData.map(Next.rest) ?? .same
    }

    private func again(_ task: URLSessionTask, _ error: URLError?) -> URLSessionDownloadTask? {
        guard !stopped, let key = task.taskDescription, let request = task.originalRequest else { return nil }
        let next = Self.next(after: error, tries: tries[key, default: 0], request: request)
        tries[key, default: 0] += 1
        switch next {
        case .rest(let data): return session.downloadTask(withResumeData: data)
        case .same: return session.downloadTask(with: request)
        case .other(let other): return session.downloadTask(with: other)
        case .giveUp: return nil
        }
    }

    /// Whether the file is byte for byte the one in GitHub's list: its `sha` there is git's checksum of the content (#131).
    static func verified(_ file: URL, sha: String) -> Bool {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? Int,
              let handle = try? FileHandle(forReadingFrom: file) else { return false }
        defer { try? handle.close() }
        var hash = Insecure.SHA1()
        hash.update(data: Data("blob \(size)\0".utf8))
        while let part = try? handle.read(upToCount: 1 << 20), !part.isEmpty { hash.update(data: part) }
        return hash.finalize().map { String(format: "%02x", $0) }.joined() == sha
    }

    static func complete(_ size: Int, expected: Int64) -> Bool { expected <= 0 || Int64(size) == expected }

    /// The same file from GitHub's API, if the raw host did not give it (a token it does not take, an old copy). The API
    /// always sends the whole file, so it comes second: an interrupted pack started over at zero there (#131).
    static func fallback(_ request: URLRequest) -> URLRequest? {
        guard let url = request.url, url.host() == "raw.githubusercontent.com" else { return nil }
        let parts = url.path(percentEncoded: true).split(separator: "/", maxSplits: 3).map(String.init)   // owner, repo, HEAD, path
        guard parts.count == 4 else { return nil }
        var request = request
        request.url = URL(string: "https://api.github.com/repos/\(parts[0])/\(parts[1])/contents/\(parts[3])")
        return request
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        finishEvents?()
        finishEvents = nil
    }
}
