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
        let old = await session.allTasks   // downloads from before, also from before the app was ended
        running = Set(old.filter { $0.state == .running || $0.state == .suspended }.compactMap(\.taskDescription))
        let done = Set(Self.waiting().map { Self.describe($0.sha, $0.file.lastPathComponent) })
        failed = false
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

    /// Stops every download and forgets the files waiting (sync turned off: the token must not be used any more).
    @MainActor func cancel() {
        session.getAllTasks { $0.forEach { $0.cancel() } }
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
        // the file is gone once this returns: move it now, and only a full answer
        guard (downloadTask.response as? HTTPURLResponse)?.statusCode == 200,
              let parts = downloadTask.taskDescription?.split(separator: "/", maxSplits: 1), parts.count == 2 else { return }
        let dir = Self.folder.appending(path: String(parts[0]), directoryHint: .isDirectory), file = dir.appending(path: String(parts[1]))
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var folder = Self.folder   // waiting packs are no backup's business
        var keys = URLResourceValues()
        keys.isExcludedFromBackup = true
        try? folder.setResourceValues(keys)
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.moveItem(at: location, to: file)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if let key = downloadTask.taskDescription { written[key] = totalBytesWritten }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let arrived = (task.response as? HTTPURLResponse)?.statusCode == 200 && error == nil
        if !arrived { failed = true }
        running.remove(task.taskDescription ?? "")
        written[task.taskDescription ?? ""] = nil   // the same pack loaded again starts at zero
        guard running.isEmpty else { return }
        if callers.isEmpty { MainActor.assumeIsolated { idle?() } }
        let ok = !failed
        callers.forEach { $0.resume(returning: ok) }
        callers = []
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        finishEvents?()
        finishEvents = nil
    }
}
