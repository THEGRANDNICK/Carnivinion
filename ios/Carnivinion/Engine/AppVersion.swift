/// The app's version as people read it: "0.2.0 (67) beta · PR 141". Version and Apple's build number, then the pull
/// request merged last before the build (written by ios/ci_scripts/ci_post_clone.sh; left out in any other build).
enum AppVersion {
    static func text(_ info: [String: Any]?) -> String {
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let pull = info?["PullRequest"] as? String ?? ""
        // "beta" goes with the first App Store release (owner 2026-12-23)
        return "\(version) (\(build)) beta" + (pull.isEmpty ? "" : " · PR \(pull)")
    }
}
