import SwiftUI

/// Optionen → Freunde (web `syncPanel`): connect to the group's GitHub repository with a token or the website's sync link,
/// then share results with the friends, see the devices in the sync and load the shared picture pack; the import of own
/// pictures is in the same box, so everything that comes in from outside is in one spot (owner 2026-12-22).
struct FriendsPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(FriendsSync.self) private var sync
    @State private var repo = ""
    @State private var token = ""
    @State private var name = ""
    @State private var working = false
    @State private var armed: String?
    @State private var showCode = false
    @State private var showHistory = false
    @FocusState private var field: Field?
    @Environment(\.dynamicTypeSize) private var typeSize

    private enum Field { case repo, token, name }
    /// Counts the sync links and tokens that did not work: their fields shake.
    @State private var refused = 0
    /// The fields stay on screen until the join worked, so a refused token can be corrected in place.
    @State private var joining = false

    var body: some View {
        GroupTitle(title: t("syncT"), small: true, first: true)
        Panel {
            if model.settings.syncRepo.isEmpty || joining { connect } else { connected }
            PictureRows()
        }
    }

    private var connect: some View {
        Group {
            // joining an existing group first (#35, U24): most players scan, one sets it up
            PanelRow(title: t("syncJoinScan")) {
                Button { model.scanning = true } label: { Label(t("scan"), systemImage: "qrcode.viewfinder") }
                    .buttonStyle(StallButtonStyle(current: true))
                    .accessibilityIdentifier("friendsScan")
            }
            FoldRow(title: t("syncOwn")) {} content: { setUp }
        }
    }

    /// Setting the sync up yourself, with its steps: only one player of a group needs it.
    private var setUp: some View {
        Group {
            PanelRow(title: "", hint: t("syncHint") + "\n\n" + t("syncSteps")) { EmptyView() }
            if let url = URL(string: "https://github.com/settings/personal-access-tokens/new") {
                PanelRow(title: "") {   // red like every link (the generator's under own cards)
                    Link(t("syncTokenLink"), destination: url).font(.text(15).weight(.semibold)).foregroundStyle(Theme.redText)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(t("syncRepo")).font(.text(15).weight(.semibold))
                TextField("owner/repo", text: $repo)
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($field, equals: .repo).submitLabel(.next).onSubmit { field = .token }
                    .fairField()
                    .shakes(refused)
                Text(t("syncToken")).font(.text(15).weight(.semibold))
                SecureField("github_pat_…", text: $token)
                    .focused($field, equals: .token).submitLabel(.join).onSubmit { if canJoin { Task { await join() } } }
                    .fairField()
                    .shakes(refused)
                Button(t("syncSave")) { Task { await join() } }
                    .buttonStyle(StallButtonStyle())
                    .disabled(!canJoin)
            }
            .foregroundStyle(Theme.text)
            .padding(Theme.Space.m)
            .overlay(alignment: .bottom) { DashedLine() }
        }
    }

    private var connected: some View {
        Group {
            PanelRow(title: t("syncConnected", ["r": model.settings.syncRepo]), hint: lastSync) {
                Button(t("syncNow")) { Task { await syncNow() } }.buttonStyle(StallButtonStyle()).disabled(working || sync.syncing)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(t("syncMyName")).font(.text(15).weight(.semibold))
                // kept as soon as the field is left, no extra button
                TextField(model.settings.lastPlayers.first ?? "Nico", text: $name)
                    .focused($field, equals: .name).submitLabel(.done).onSubmit(saveName)
                    .onChange(of: field) { old, _ in if old == .name { saveName() } }
                    .fairField()
                Text(t("syncGuard")).font(.text(14)).foregroundStyle(Theme.muted)
            }
            .foregroundStyle(Theme.text)
            .padding(Theme.Space.m)
            .overlay(alignment: .bottom) { DashedLine() }
            .onAppear { name = model.settings.sync.name }
            let devices = model.settings.sync.shownDevices
            if !devices.isEmpty {
                FoldRow(title: t("syncDevices"), count: "\(devices.count)") {} content: {
                    ForEach(devices, id: \.id) { entry in device(entry.id, entry.device) }
                }
            }
            LinkRow(title: t("syncHistT")) { showHistory = true }
                .sheet(isPresented: $showHistory) { SyncHistorySheet() }
            PanelRow(title: "") {
                let buttons = typeSize.row(spacing: Theme.Space.s)
                buttons {
                    Button(t("syncCode")) { showCode = true }.buttonStyle(StallButtonStyle())
                    Button(t("syncOff")) { sync.disconnect(model) }.buttonStyle(StallButtonStyle(danger: true))
                        .disabled(working || sync.loading)
                }
            }
            .sheet(isPresented: $showCode) { SyncCodeSheet(repo: model.settings.syncRepo) }
            PanelRow(title: t("assetsT"), hint: sync.loading ? "" : (sync.todo?.isEmpty == false
                ? t("assetsNew", ["n": "\(sync.todo?.count ?? 0)", "mb": "\(sync.megabytes)"])
                : sync.todo != nil && sync.anyAssets ? "✓ " + t("assetsUpToDate") : ""), info: t("assetsHint")) {
                if sync.loading {   // also one started elsewhere; the packs that are in stay
                    Button(t("cancel")) { PackDownloads.shared.stop() }.buttonStyle(StallButtonStyle())
                } else if working {
                    ProgressView().tint(Theme.red)
                } else if sync.todo?.isEmpty != true {
                    // one tap: look for new pictures and load them
                    Button(t("assetsLoad")) { Task { await checkAndLoad() } }.buttonStyle(StallButtonStyle())
                } else if sync.anyAssets {
                    // up to date, but the group's pictures can be loaded once more by hand
                    Button(t("assetsAgain")) {
                        model.settings.syncAssets = [:]
                        Task { await checkAndLoad() }
                    }
                    .buttonStyle(StallButtonStyle())
                } else {
                    Text(t("assetsNone")).font(.text(14)).foregroundStyle(Theme.muted)
                }
            }
            if sync.loading { RunningPacks() }
        }
        .task(id: armed) {
            // a newer arm cancels this wait and must stay armed
            guard let id = armed else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled, armed == id { armed = nil }
        }
    }

    private var lastSync: String {
        let when = model.settings.sync.last.map {
            t("syncLast", ["t": Date(timeIntervalSince1970: $0 / 1000)
                .formatted(Date.FormatStyle(date: .numeric, time: .shortened, locale: Locale(identifier: Lang.code)))])
        } ?? ""
        return [when, model.settings.sync.error == nil ? "" : t("syncFail")].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// One device of the sync: name, kind, last seen; others can be removed with the usual second tap (#14).
    private func device(_ id: String, _ device: ScoreFile.Device) -> some View {
        let this = id == FriendsSync.deviceID
        let seen = Date(timeIntervalSince1970: device.last / 1000)
            .formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: Locale(identifier: Lang.code)))
        return PanelRow(title: (device.name.isEmpty ? "?" : device.name) + (this ? " (\(t("syncThis")))" : ""),
                        hint: [device.kind, seen].compactMap { $0 }.joined(separator: " · ")) {
            if !this {
                Button(armed == id ? t("sure") : t("syncRemoveDev")) {
                    guard armed == id else { armed = id; return }
                    armed = nil
                    model.settings.sync.remove(device: id, now: (Date().timeIntervalSince1970 * 1000).rounded())
                    model.syncLater()
                }
                .buttonStyle(StallButtonStyle(danger: true))
            }
        }
    }

    private func saveName() {
        field = nil
        let new = String(name.trimmingCharacters(in: .whitespaces).prefix(24))
        guard new != model.settings.sync.name else { return }
        model.settings.sync.name = new
        Task { await syncNow() }
    }

    private func syncNow() async {
        working = true
        defer { working = false }
        if await sync.sync(model) { model.toast = t("syncDone") } else { model.warn(t("syncFail")) }
    }

    private var canJoin: Bool { !working && !repo.isEmpty && (!token.isEmpty || SyncCode.parse(repo) != nil) }

    /// Repository and token typed in, or the website's sync link pasted into the repository field.
    private func join() async {
        field = nil
        (working, joining) = (true, true)
        defer { (working, joining) = (false, false) }
        if await sync.join(repo, token: token, model: model) {
            token = ""
            repo = ""
        } else {
            refused += 1
        }
    }

    private func checkAndLoad() async {
        if sync.todo == nil || sync.todo?.isEmpty == true { await check() }
        if sync.todo?.isEmpty == false { await sync.load(model, assets: assets) }
    }

    private func check() async {
        working = true
        defer { working = false }
        if !(await sync.check(model)) { model.warn(t("syncFail")) }
    }
}

/// While the picture packs load: how many are in, how many MB, and each pack with its state, always in the same order
/// so nothing jumps (#122). A view of its own, so only this list is drawn again twice a second.
struct PackList: View {
    let packs: PackProgress?

    var body: some View {
        if let packs {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ProgressView(value: packs.fraction).tint(Theme.red)
                Text(t("packsDone", ["n": "\(packs.done)", "m": "\(packs.packs.count)"]) + " · "
                     + t("packsMB", ["n": "\(packs.bytes >> 20)", "m": "\(max(1, packs.size >> 20))"]))
                    .font(.text(15).weight(.semibold)).monospacedDigit()
                ForEach(packs.packs) { pack in
                    HStack {
                        Text(pack.name)
                        Spacer()
                        Text(state(pack)).monospacedDigit()
                    }
                    .font(.text(15).weight(pack.state == .loading || pack.state == .saving ? .semibold : .regular))
                    .foregroundStyle(pack.state == .loading || pack.state == .saving ? Theme.text : Theme.muted)
                    .accessibilityElement(children: .combine)
                }
                Text(t("assetsBg")).font(.text(14)).foregroundStyle(Theme.muted)
            }
            .foregroundStyle(Theme.text)
            .padding(Theme.Space.m)
        }
    }

    private func state(_ pack: PackProgress.Pack) -> String {
        switch pack.state {
        case .waiting: t("packWaits")
        case .loading: "\(pack.percent) %"
        case .saving: t("packSaves")
        case .done: "✓"
        }
    }
}

/// The list of the running load.
private struct RunningPacks: View {
    @Environment(FriendsSync.self) private var sync

    var body: some View { PackList(packs: sync.packs) }
}

extension View {
    /// A text field on the panel: sunk cream, a thin line, the app's text face.
    func fairField() -> some View {
        font(.text(16))
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.s)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.sunk))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line, lineWidth: 1))
    }
}

/// "Which device is this?" right after connecting, when the sync already knows devices (#14). Nothing is preselected.
struct ClaimSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(FriendsSync.self) private var sync

    var body: some View {
        ParchmentSheet(title: t("syncWhichT")) {
            Text(t("syncWhichD")).font(.text(15)).foregroundStyle(Theme.muted)
            Panel {
                ForEach(sync.claimable, id: \.id) { entry in
                    Button { Task { await sync.claim(entry.id, model: model) } } label: {
                        PanelRow(title: entry.device.name.isEmpty ? "?" : entry.device.name,
                                 hint: [entry.device.kind, Date(timeIntervalSince1970: entry.device.last / 1000)
                                    .formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: Locale(identifier: Lang.code)))]
                                    .compactMap { $0 }.joined(separator: " · ")) {
                            Image(systemName: "chevron.right").foregroundStyle(Theme.muted).accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Button(t("syncNewDevice")) { Task { await sync.claim(nil, model: model) } }
                .buttonStyle(StallButtonStyle())
                .frame(maxWidth: .infinity)
        }
    }
}

/// "Sync-Code für Freunde" (web `syncCodeSheet`): friends scan it once, or tap the invite, and are in the same sync.
struct SyncCodeSheet: View {
    let repo: String
    var token = FriendsSync.token

    var body: some View {
        ParchmentSheet(title: t("syncCode")) {
            VStack(spacing: 12) {
                Text("🔄 " + repo).font(.fair(18))
                if let token, let link = SyncCode.link(repo: repo, token: token) {
                    QRCodeView(text: link.absoluteString).frame(width: 260, height: 260)
                    ShareLink(item: link, message: Text(t("inviteText"))) { Text(t("invite")) }.buttonStyle(StallButtonStyle())
                }
                Text(t("syncCodeHint")).font(.text(15)).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// "Frühere Stände" (web `syncHistory`): every version of the shared file on GitHub; one can be brought back for everyone.
struct SyncHistorySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(FriendsSync.self) private var sync
    @Environment(\.dismiss) private var dismiss
    @State private var versions: [SyncCommit]?
    @State private var failed = false
    @State private var armed: String?
    /// The version being brought back.
    @State private var restoring: String?

    var body: some View {
        ParchmentSheet(title: t("syncHistT")) {
            Text(t("syncHistHint")).font(.text(15)).foregroundStyle(Theme.muted)
            if let versions {
                Panel { ForEach(versions) { version in row(version) } }
            } else {
                Text(failed ? t("syncFail") : t("syncLoading")).font(.text(16))
            }
        }
        .task {
            versions = await sync.versions(model)
            failed = versions == nil
        }
        .task(id: armed) {
            // a newer arm cancels this wait and must stay armed
            guard let id = armed else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled, armed == id { armed = nil }
        }
        .interactiveDismissDisabled(restoring != nil)
        .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }   // a failed restore is told here, not behind the sheet
    }

    /// When and by whom; "Restore" asks once more with the usual second tap.
    private func row(_ version: SyncCommit) -> some View {
        let when = version.date?.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: Lang.code)))
        return PanelRow(title: when ?? "?", hint: version.by) {
            if restoring == version.sha {
                ProgressView().tint(Theme.red)
            } else {
                Button(armed == version.sha ? t("sure") : t("syncRestore")) {
                    guard armed == version.sha else { armed = version.sha; return }
                    armed = nil
                    Task { await restore(version.sha) }
                }
                .buttonStyle(StallButtonStyle())
                .disabled(restoring != nil)
            }
        }
    }

    private func restore(_ sha: String) async {
        restoring = sha
        defer { restoring = nil }
        guard let restored = await sync.restore(sha, model: model) else {
            model.warn(t("syncFail"))
            return
        }
        FairAudio.shared.fanfare()
        model.toast = t(restored.synced ? "syncRestored" : "syncRestoredLater", ["n": "\(restored.count)"])
        dismiss()
    }
}

/// After connecting, like the website's `assetOffer`: the group's picture pack, load now or later.
struct AssetOfferSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(FriendsSync.self) private var sync
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ParchmentSheet(title: t("assetsT")) {
            if sync.loading { RunningPacks() } else { question }
        }
    }

    @ViewBuilder private var question: some View {
        Text(t("assetsAsk", ["mb": "\(sync.megabytes)"])).font(.text(16)).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        HStack(spacing: Theme.Space.s) {
            Button(t("assetsLoad")) {
                Task {
                    await sync.load(model, assets: assets)
                    dismiss()
                }
            }
            Button(t("later")) { dismiss() }
        }
        .buttonStyle(StallButtonStyle())
        .frame(maxWidth: .infinity)
    }
}
