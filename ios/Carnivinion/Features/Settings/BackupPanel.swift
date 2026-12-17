import SwiftUI
import UniformTypeIdentifiers

/// Optionen › App: the backup of pictures, rulebooks, own cards and finished games as one .zip, and loading it again
/// (web `exportPhotos`, `importFiles`); the same file the website writes and reads.
struct BackupPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var busy = false
    @State private var saved: URL?
    @State private var importing = false
    @State private var report: Assets.Report?

    var body: some View {
        Panel {
            PanelRow(title: t("exportPhotos"), hint: t("backupHint")) {
                if busy {
                    ProgressView().tint(Theme.red)
                } else {
                    Button(t("exportPhotos")) { export() }.buttonStyle(StallButtonStyle()).accessibilityIdentifier("backupSave")
                        .fileMover(isPresented: Binding(get: { saved != nil }, set: { if !$0 { saved = nil } }), file: saved) { _ in }
                }
            }
            PanelRow(title: t("restoreBackup")) {
                Button(t("restoreBackup")) { importing = true }.buttonStyle(StallButtonStyle()).disabled(busy)
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.zip]) { result in
                    guard case .success(let url) = result else { return }
                    busy = true
                    Task {
                        let done = await assets.importFiles([url], names: AssetNames(data: model.data))
                        model.restore(done.backup)
                        busy = false
                        report = done
                        FairAudio.shared.fanfare()
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            if let report { ImportReportView(report: report) }
        }
    }

    private func export() {
        busy = true
        Task {
            saved = await assets.backup(model.backupFiles)
            busy = false
            if saved == nil { model.toast = t("rStorage") }
        }
    }
}

/// The no-repeat switch with how far the round of cards has come, and its reset with a second tap (web `seenRot`, `resetseen`).
struct SeenRows: View {
    @Environment(AppModel.self) private var model
    @State private var armed = false

    var body: some View {
        @Bindable var model = model
        let count = model.engine().seenCount()
        SwitchRow(title: t("noRepeat"), hint: t("seenRot", ["n": "\(count.n)", "m": "\(count.m)"]), isOn: $model.settings.noRepeat)
        if model.settings.noRepeat {
            PanelRow(title: "") {
                Button(armed ? t("sure") : t("resetSeen")) {
                    if armed { model.seen = SeenRotation() }
                    armed.toggle()
                }
                .buttonStyle(StallButtonStyle(danger: armed))
                .accessibilityIdentifier("resetSeen")
            }
            // the armed button disarms after four seconds
            .task(id: armed) {
                guard armed else { return }
                try? await Task.sleep(for: .seconds(4))
                if !Task.isCancelled { armed = false }
            }
        }
    }
}
