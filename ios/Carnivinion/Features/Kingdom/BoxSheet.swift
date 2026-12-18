import PhotosUI
import SwiftUI

private struct OpenBoxKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

extension EnvironmentValues {
    /// Set by `.boxSheets()`: what a tapped emblem does.
    var openBox: ((String) -> Void)? {
        get { self[OpenBoxKey.self] }
        set { self[OpenBoxKey.self] = newValue }
    }
}

extension View {
    /// Emblems inside open their box sheet when tapped (web `data-boxinfo`, `data-embedit`).
    func boxSheets() -> some View { modifier(BoxSheets()) }
}

private struct BoxSheets: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    @State private var box: BoxID?

    func body(content: Content) -> some View {
        content
            .environment(\.openBox, { box = BoxID(id: $0) })
            .sheet(item: $box) { BoxSheet(box: $0.id).environment(model).environment(assets).environment(\.openBox, nil) }
    }
}

private struct BoxID: Identifiable { let id: String }

/// A box: its covers, its rulebooks and its emblem, which the player can replace with an own picture (web `boxSheet`).
struct BoxSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Assets.self) private var assets
    let box: String
    @State private var picked: PhotosPickerItem?
    @State private var rulebook: RulebookKey?
    @State private var camera = false

    var body: some View {
        let covers = ["1", "2", "u"].compactMap { ed in assets.image("cover:\(box):\(ed)").map { (ed, $0) } }
        let rules = assets.rulebooks(box: box)
        ParchmentSheet(title: model.boxName(box)) {
            VStack(spacing: Theme.Space.m) {
                if covers.isEmpty {
                    Emblem(box: box, size: 120)
                } else {
                    HStack(alignment: .top, spacing: Theme.Space.s) {
                        ForEach(covers, id: \.0) { item in
                            let (ed, cover) = item
                            VStack(spacing: 4) {
                                Image(uiImage: cover).resizable().scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .accessibilityLabel("\(model.boxName(box)) – \(editionLabel(ed))")
                                if covers.count > 1 { Text(editionLabel(ed)).font(.text(14)).foregroundStyle(Theme.muted) }
                            }
                        }
                    }
                    .frame(maxHeight: 340)
                }
                if !rules.isEmpty {
                    FlowRow(items: rules) { ed in
                        Button { rulebook = RulebookKey(id: "rule:\(box):\(ed)") } label: {
                            Label(t("rulebook") + (rules.count > 1 ? " – " + editionLabel(ed) : ""), systemImage: "book.closed")
                        }
                        .buttonStyle(StallButtonStyle())
                    }
                }
                Text(t("emblemT")).font(.fair(22)).padding(.top, Theme.Space.s)
                Emblem(box: box, size: 64)
                WrapLayout(spacing: Theme.Space.s) {
                    if CameraPicker.available {
                        Button { camera = true } label: { Label(t("addPhoto"), systemImage: "camera") }
                    }
                    PhotosPicker(selection: $picked, matching: .images) { Label(t("emblemPick"), systemImage: "photo") }
                    if assets.keys.contains("box:\(box)") {
                        Button(t("emblemReset")) { assets.remove("box:\(box)") }.buttonStyle(StallButtonStyle(danger: true))
                    }
                }
                .buttonStyle(StallButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
        .sheet(item: $rulebook) { RulebookView(key: $0.id) }
        .camera(isPresented: $camera) { save($0) }
        .onChange(of: picked) {
            guard let picked else { return }
            Task {
                if let data = try? await picked.loadTransferable(type: Data.self) { save(data) }
                self.picked = nil
            }
        }
    }

    private func save(_ data: Data) {
        Task {
            if !(await assets.putPicture(data, for: "box:\(box)")) { model.toast = t("rCorrupt") }
        }
    }
}

/// The mode sign on the table, only for a mode other than normal; tapped, it tells what the mode does (web `data-modeinfo`).
struct ModePlaque: View {
    let kingdom: Kingdom
    @State private var info = false

    var body: some View {
        if let mode = kingdom.mode, mode != "normal" {
            Button { info = true } label: {
                Plaque(text: kingdom.recommended ?? t("mode.\(mode).n"), size: 16).rotationEffect(.degrees(-0.5))
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $info) {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    Text(t("mode.\(mode).n")).font(.fair(26))
                    if let recommended = kingdom.recommended { Text(recommended).font(.text(17).weight(.bold)) }
                    Text(t("mode.\(mode).d")).font(.text(16))
                    Spacer(minLength: 0)
                }
                .padding(Theme.Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Theme.text)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.surface)
            }
        }
    }
}
