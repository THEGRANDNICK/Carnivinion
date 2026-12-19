import AVFoundation
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Scannen (web `openScanner`), a sheet from Königreich's "More" menu: one camera for both, like the website.
/// A QR code or link opens a kingdom, joins the friends sync or brings in a friend's results (also as a file); card names on the table are collected until "Königreich übernehmen".
struct ScanView: View {
    @Environment(AppModel.self) private var model
    @Environment(FriendsSync.self) private var friends
    @Environment(\.verticalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss
    /// Set, the scan only collects cards and hands the kingdom cards here (the own Black Market deck).
    var pick: (([String]) -> Void)?
    @State private var found: [String] = []
    @State private var fresh: String?
    @State private var running = false
    @State private var allowed = false
    @State private var denied = false
    @State private var seen: Set<String> = []
    /// The parts of a results code in several QR codes seen so far (web `SCANPARTS`).
    @State private var parts: Set<Int> = []
    @State private var partNote: String?
    @State private var importing = false

    /// Built once: every card name folded and sorted.
    @State private var scan: TableScan?
    private var supported: Bool { DataScannerViewController.isSupported }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.m) {
                StageTitle(title: pick == nil ? t("scan") : t("bmScan"), lead: pick == nil ? t("scanAllShort") : t("bmScanLead"))
                camera
                // codes and score files belong to the normal scan; picking the Black Market pile only reads cards
                if pick == nil {
                    PasteButton(payloadType: String.self) { texts in
                        if let text = texts.first { Task { @MainActor in await handle(code: text) } }
                    }
                    .buttonBorderShape(.roundedRectangle(radius: 10))   // the system paste button cannot wear the stall; it keeps its shape
                    .tint(Theme.red)
                    Button { importing = true } label: { Label(t("scanOpenFile"), systemImage: "doc") }
                        .buttonStyle(StallButtonStyle())
                }
                if !found.isEmpty { foundList }
            }
            .padding(.horizontal, Theme.Space.l)
            .padding(.top, Theme.Space.xxl)   // in its sheet: the title below the ✕
            .padding(.bottom, Theme.Space.xxl)
        }
        .fairParallax()
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            openFile(url)
        }
        .task {
            if scan == nil { scan = TableScan(data: model.data) }
            // the scanner only starts once the camera may be used, so ask first
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { _ = await AVCaptureDevice.requestAccess(for: .video) }
            denied = AVCaptureDevice.authorizationStatus(for: .video) != .authorized
            allowed = !denied
        }
    }

    @ViewBuilder private var camera: some View {
        if !supported || denied {
            Panel {
                PanelRow(title: t(denied ? "scanDeniedApp" : "scanNoCamera")) {
                    Image("tab-scan").resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                }
                if denied, let url = URL(string: UIApplication.openSettingsURLString) {
                    PanelRow(title: "") { Link(t("openSettings"), destination: url).font(.text(15).weight(.semibold)) }
                }
            }
        } else {
            ZStack(alignment: .bottom) {
                Scanner(running: running && allowed) { item in Task { @MainActor in await take(item) } }
                    .frame(height: sizeClass == .compact ? 220 : 360)   // a phone sideways sees the camera whole (#22)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.gold, lineWidth: 3))
                Text(fresh.map { "+ \(model.cardName($0)) \(t("liveAdded"))" } ?? t("liveLooking"))
                    .font(.text(14).weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .padding(Theme.Space.s)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            .onAppear { running = true }
            .onDisappear { running = false }
            if let partNote { Text(partNote).font(.text(15).weight(.semibold)).foregroundStyle(Theme.text).halo() }
            Text(t("liveHintShort")).font(.text(14)).foregroundStyle(Theme.muted).halo()
        }
    }

    private var foundList: some View {
        let kingdomCards = found.filter { model.data.cards[$0]?.k == "K" }.count
        return Panel {
            VStack(spacing: Theme.Space.m) {
                Text("\(kingdomCards) \(t("tsCount", ["l": "\(found.count - kingdomCards)"]))").font(.text(16).weight(.bold))
                FlowRow(items: found) { key in
                    Button { found.removeAll { $0 == key }; seen.remove(key) } label: {
                        HStack(spacing: Theme.Space.xs) {
                            if let box = model.boxOf(key) { Emblem(box: box, size: 20) }
                            Text(model.cardName(key))
                            Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).accessibilityHidden(true)
                        }
                    }
                    .buttonStyle(StallButtonStyle())
                    .accessibilityHint(t("del"))
                }
                Button(pick == nil ? t("tsDone") : t("bmTake"), action: finish).buttonStyle(StallButtonStyle(current: true))
            }
            .padding(Theme.Space.m)
            .frame(maxWidth: .infinity)
        }
    }

    private func take(_ item: RecognizedItem) async {
        switch item {
        case .barcode(let code):
            if let text = code.payloadStringValue, !seen.contains(text) {
                seen.insert(text)
                await handle(code: text)
            }
        case .text(let text):
            guard let scan else { return }
            let new = scan.cards(in: text.transcript).filter { !found.contains($0) }
            guard !new.isEmpty else { return }
            found = scan.sorted(found + new)
            fresh = new.last
            FairAudio.shared.play(.tin)
        @unknown default:
            break
        }
    }

    /// A scanned or pasted code (web `handleScanned`): the sync link joins, results are merged, a kingdom link goes on the table.
    private func handle(code text: String) async {
        guard pick == nil else { return }   // collecting a deck: codes are not opened
        if SyncCode.parse(text) != nil, text.contains("y=") || !text.contains("#") {
            running = false
            if await friends.join(text, model: model) {
                model.tab = .settings
                dismiss()
            } else {
                running = true
            }
            return
        }
        if let code = ShareCode.value(of: "s", in: text) {
            mergeScores(code)
            return
        }
        guard let kingdom = ShareCode(data: model.data).kingdom(from: text) else {
            model.toast = t("scanFail")
            return
        }
        running = false
        model.play(kingdom)
        FairAudio.shared.fanfare()
        model.toast = t("scanned")
        dismiss()
    }

    /// Results from a code: merged at once; with more parts to come the camera keeps looking.
    private func mergeScores(_ code: String) {
        guard let shared = model.mergeScores(code) else {
            model.toast = t("scanFail")
            return
        }
        if shared.total > 1 {
            parts.insert(shared.part)
            if parts.count < shared.total {
                partNote = t("codePart", ["i": "\(parts.count)", "n": "\(shared.total)"])
                FairAudio.shared.play(.tin)
                return
            }
        }
        parts = []
        partNote = nil
        running = false
        model.tab = .podium
        FairAudio.shared.fanfare()
        dismiss()
    }

    /// "Datei öffnen": the website's results file `carnivinion-….json` (web `data-scorefile`).
    private func openFile(_ url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let code = ScoreShare.code(inFile: data), model.mergeScores(code) != nil else {
            model.toast = t("fileBad")
            return
        }
        model.tab = .podium
        FairAudio.shared.fanfare()
        dismiss()
    }

    private func finish() {
        if let pick {
            let cards = found.filter { model.data.cards[$0]?.k == "K" }
            // only landscapes seen: the deck already there stays
            guard !cards.isEmpty else { model.toast = t("tsNeedK"); return }
            running = false
            pick(cards)
            dismiss()
            return
        }
        guard let kingdom = scan?.kingdom(found) else {
            model.toast = t("tsNeedK")
            return
        }
        running = false
        model.play(kingdom, scanned: true)
        found = []
        seen = []
        model.toast = t("tsTaken")
        dismiss()
    }
}

/// VisionKit's live scanner for QR codes and text (iOS 16+), reporting each item once it is recognized.
private struct Scanner: UIViewControllerRepresentable {
    let running: Bool
    let found: (RecognizedItem) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr]), .text(languages: ["de", "en"])],
                                                qualityLevel: .balanced, recognizesMultipleItems: true,
                                                isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.found = found
        if running, !scanner.isScanning, DataScannerViewController.isAvailable {
            try? scanner.startScanning()
        } else if !running, scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var found: (RecognizedItem) -> Void
        init(found: @escaping (RecognizedItem) -> Void) { self.found = found }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            addedItems.forEach(found)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            updatedItems.forEach(found)
        }
    }
}
