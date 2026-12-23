import BackgroundTasks

/// The load of the picture packs as iOS shows it once the app is left: in the Dynamic Island and on the Lock Screen
/// (iOS 26, #122). While it is shown the app keeps running, so packs are saved as they arrive. If iOS or the player
/// ends it, the downloads still go on in their background session (`PackDownloads`).
@available(iOS 26, *)
@MainActor final class SystemProgress {
    private var task: BGContinuedProcessingTask?
    private var fraction = 0.0

    init(title: String, subtitle: String) {
        // an identifier may be registered and used only once, so each load has its own (Info.plist allows "….pictures.*")
        let id = (Bundle.main.bundleIdentifier ?? "") + ".pictures." + UUID().uuidString
        let known = BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: .main) { [weak self] task in
            MainActor.assumeIsolated {
                guard let self, let task = task as? BGContinuedProcessingTask else { return task.setTaskCompleted(success: true) }
                self.begin(task)
            }
        }
        // refused (Simulator, too many at once): the load goes on without it
        let request = BGContinuedProcessingTaskRequest(identifier: id, title: title, subtitle: subtitle)
        request.strategy = .fail   // now or never: queued, it could appear after the load is over
        if known { try? BGTaskScheduler.shared.submit(request) }
    }

    private func begin(_ task: BGContinuedProcessingTask) {
        self.task = task
        task.progress.totalUnitCount = 10_000
        task.progress.completedUnitCount = Int64(fraction * 10_000)
        task.expirationHandler = { [weak self] in
            Task { @MainActor in
                // iOS may call this "failed", but only its display ends
                self?.task?.updateTitle(t("assetsT"), subtitle: t("packsGoOn"))
                self?.end(success: false)
            }
        }
    }

    func update(_ fraction: Double, subtitle: String) {
        self.fraction = fraction
        guard let task else { return }
        task.progress.completedUnitCount = Int64(fraction * 10_000)
        if task.subtitle != subtitle { task.updateTitle(task.title, subtitle: subtitle) }
    }

    func end(success: Bool) {
        if success { task?.progress.completedUnitCount = 10_000 }
        task?.setTaskCompleted(success: success)
        task = nil
    }
}
