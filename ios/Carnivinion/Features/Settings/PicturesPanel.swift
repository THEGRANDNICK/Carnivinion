import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// The last rows of Optionen › Freunde (web settings `photos`): how many cards have a picture, and the import of pictures,
/// covers and rulebook PDFs, single files or a .zip.
struct PictureRows: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(FriendsSync.self) private var sync
    @State private var importing = false
    @State private var busy = false
    @State private var report: ImportReport?
    @State private var deleteArmed = false

    var body: some View {
        VStack(spacing: 0) {
            PanelRow(title: t("photos"), hint: pictureCount, info: t("importHint")) {
                if busy {
                    ProgressView().tint(Theme.red)
                } else {
                    Button(t("btnLoad")) { importing = true }.buttonStyle(StallButtonStyle())
                }
            }
            if assets.keys.contains(where: { !$0.hasPrefix("rule:") }) {
                PanelRow(title: "") {
                    Button(deleteArmed ? t("confirmDelete") : t("deleteAll")) {
                        if deleteArmed {
                            assets.keys.filter { !$0.hasPrefix("rule:") }.forEach(assets.remove)
                            sync.forgetPictures(model)
                            deleteArmed = false
                        } else {
                            deleteArmed = true
                        }
                    }
                    .buttonStyle(StallButtonStyle(danger: true))
                    .disabled(sync.loading)
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .pdf, .zip], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            busy = true
            Task {
                let done = await assets.importFiles(urls, names: AssetNames(data: model.data))
                model.restore(done.backup)   // a backup zip also brings games and own cards
                busy = false
                report = ImportReport(report: done)
                FairAudio.shared.fanfare()
            }
        }
        .sheet(item: $report) { ImportReportView(report: $0.report) }
        // the armed delete button disarms after four seconds or when the page goes (web `delall`)
        .task(id: deleteArmed) {
            guard deleteArmed else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { deleteArmed = false }
        }
        .onDisappear { deleteArmed = false }
        .sensoryFeedback(.warning, trigger: deleteArmed) { _, armed in armed }
    }

    private var pictureCount: String {
        let cards = model.data.pictureCards(inBoxes: model.playableBoxes)
        return t("imgCount", ["n": "\(cards.filter { assets.keys.contains($0) }.count)", "m": "\(cards.count)"])
    }
}

/// Optionen › Karten › Regelhefte (web `rulebooks`): the imported rulebooks by box.
struct RulebookRows: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var rulebook: RulebookKey?

    var body: some View {
        let boxes = model.data.boxes.map(\.id).filter { !assets.rulebooks(box: $0).isEmpty }
        FoldRow(title: t("rulebooks"), count: "\(boxes.count)") {} content: {
            if boxes.isEmpty {
                PanelRow(title: "", hint: t("noRules")) { EmptyView() }
            }
            ForEach(boxes, id: \.self) { box in
                RulebookRow(box: box, open: { rulebook = RulebookKey(id: $0) })
            }
        }
        .sheet(item: $rulebook) { RulebookView(key: $0.id) }
    }
}

/// A box with a button for each edition of its rulebook.
struct RulebookRow: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let box: String
    let open: (String) -> Void

    var body: some View {
        let editions = assets.rulebooks(box: box)
        PanelRow(title: model.boxName(box), emblem: box) {
            HStack(spacing: Theme.Space.s) {
                ForEach(editions, id: \.self) { edition in
                    Button(editions.count > 1 || edition != "1" ? editionLabel(edition) : t("rulebook")) { open("rule:\(box):\(edition)") }
                        .buttonStyle(StallButtonStyle())
                }
            }
        }
    }
}

func editionLabel(_ edition: String) -> String {
    t(edition == "2" ? "edLabel2" : edition == "u" ? "edLabelU" : "edLabel1")
}

struct RulebookKey: Identifiable { let id: String }

private struct ImportReport: Identifiable {
    let id = UUID()
    let report: Assets.Report
}

/// A rulebook PDF, with sharing to open or save it elsewhere.
struct RulebookView: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @Environment(\.dismiss) private var dismiss
    let key: String

    var body: some View {
        let parts = key.split(separator: ":").map(String.init)
        NavigationStack {
            PDFKitView(url: assets.url(key))
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle(parts.count == 3 ? "\(model.boxName(parts[1])) · \(editionLabel(parts[2]))" : t("rulebook"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Theme.redText).accessibilityHidden(true) }
                            .accessibilityLabel(t("closeS"))
                    }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: assets.url(key)) { Image(systemName: "square.and.arrow.up").accessibilityLabel(t("downloadRule")) }
                    }
                }
        }
    }
}

private struct PDFKitView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

/// What the import took over and what not (web "Import finished" sheet).
struct ImportReportView: View {
    @Environment(\.dismiss) private var dismiss
    let report: Assets.Report

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent(t("impNew"), value: "\(report.new)")
                    LabeledContent(t("impUpd"), value: "\(report.updated)")
                    LabeledContent(t("impSkip"), value: "\(report.skipped.count)")
                    LabeledContent(t("impFail"), value: "\(report.failed.count)")
                }
                let list = report.failed + report.skipped
                if !list.isEmpty {
                    Section(t("impList")) {
                        ForEach(list.indices, id: \.self) { index in
                            VStack(alignment: .leading) {
                                Text(list[index].0).font(.text(15).weight(.bold))
                                Text(t(list[index].1)).font(.text(14)).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
            }
            .font(.text(16))
            .foregroundStyle(Theme.text)
            .scrollContentBackground(.hidden)
            .background(Theme.surface)
            .navigationTitle(t("impDone"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(Theme.redText).accessibilityHidden(true) }
                        .accessibilityLabel(t("closeS"))
                }
            }
        }
    }
}
