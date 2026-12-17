import SwiftUI

/// Optionen → Freunde (web `syncPanel`): connect to the group's GitHub repository with a token or the website's sync link,
/// then load the shared picture pack. Results follow once the Podium records them.
struct FriendsPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var sync = FriendsSync()
    @State private var repo = ""
    @State private var token = ""
    @State private var working = false

    var body: some View {
        GroupTitle(title: t("syncT"), small: true)
        Panel {
            if model.settings.syncRepo.isEmpty { connect } else { connected }
        }
    }

    private var connect: some View {
        Group {
            PanelRow(title: t("syncHint"), hint: t("syncSteps")) { EmptyView() }
            if let url = URL(string: "https://github.com/settings/personal-access-tokens/new") {
                PanelRow(title: "") { Link(t("syncTokenLink"), destination: url).font(.text(15).weight(.semibold)) }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(t("syncRepo")).font(.text(15).weight(.semibold))
                TextField("owner/repo", text: $repo)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                Text(t("syncToken")).font(.text(15).weight(.semibold))
                SecureField("github_pat_…", text: $token).textFieldStyle(.roundedBorder)
                Button(t("syncSave")) { Task { await join() } }
                    .buttonStyle(StallButtonStyle())
                    .disabled(working || repo.isEmpty || (token.isEmpty && SyncCode.parse(repo) == nil))
            }
            .foregroundStyle(Theme.text)
            .padding(14)
        }
    }

    private var connected: some View {
        Group {
            PanelRow(title: t("syncConnected", ["r": model.settings.syncRepo])) {
                Button(t("syncOff")) { sync.disconnect(model) }.buttonStyle(StallButtonStyle(danger: true)).disabled(working)
            }
            PanelRow(title: t("assetsT"), hint: sync.busy ?? (sync.todo?.isEmpty == false
                ? t("assetsNew", ["n": "\(sync.todo?.count ?? 0)", "mb": "\(sync.megabytes)"]) : t("assetsHint"))) {
                if working {
                    ProgressView()
                } else if sync.todo == nil {
                    Button(t("assetsCheck")) { Task { await check() } }.buttonStyle(StallButtonStyle())
                } else if sync.todo?.isEmpty == false {
                    Button(t("assetsLoad")) { Task { await load() } }.buttonStyle(StallButtonStyle())
                } else {
                    Text(sync.anyAssets ? "✓ " + t("assetsUpToDate") : t("assetsNone")).font(.text(14)).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    /// Repository and token typed in, or the website's sync link pasted into the repository field.
    private func join() async {
        let link = SyncCode.parse(repo)
        guard let name = SyncCode.repo(link?.repo ?? repo) else {
            model.toast = t("syncNeed")
            return
        }
        working = true
        defer { working = false }
        FriendsSync.token = link?.token ?? token.trimmingCharacters(in: .whitespacesAndNewlines)
        model.settings.syncRepo = name
        if await sync.reachable(model.settings.syncRepo), await sync.check(model) {
            token = ""
            repo = ""
            FairAudio.shared.fanfare()
        } else {
            sync.disconnect(model)
            model.toast = t("syncFail")
        }
    }

    private func check() async {
        working = true
        defer { working = false }
        if !(await sync.check(model)) { model.toast = t("syncFail") }
    }

    private func load() async {
        working = true
        defer { working = false }
        if let done = await sync.load(model, assets: assets) {
            FairAudio.shared.fanfare()
            model.toast = t("assetsDone", ["n": "\(done.new)", "u": "\(done.updated)"])
        } else {
            model.toast = t("syncFail")
        }
    }
}
