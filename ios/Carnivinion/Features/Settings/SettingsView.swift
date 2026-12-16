import SwiftUI
import UIKit

/// Optionen: my boxes, how the draw works, app. Changes apply at once, no "Save".
/// Editions, promos, game modes, rules, cards, pictures and friends follow (milestone 3 and 5).
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            StageTitle(title: t("tSettings")).padding(.bottom, 8)
            Form {
                Section(t("collection")) {
                    HStack {
                        Button(t("selectAll")) { model.settings.owned = Set(model.data.boxes.map(\.id)) }
                            .accessibilityIdentifier("selectAll")
                        Spacer()
                        Button(t("selectNone")) { model.settings.owned = [] }
                    }
                    .buttonStyle(.borderless)
                    ForEach(model.data.boxes) { box in
                        Toggle(Lang.pick(box.n), isOn: owned(box.id))
                            .tint(Palette.good)
                    }
                }

                Section(t("players")) {
                    Stepper("\(t("players")): \(model.settings.players)", value: $model.settings.players, in: 1...6)
                }

                Section(t("wheelS")) {
                    Stepper("\(t("minBoxes")): \(model.settings.minBoxes)",
                            value: $model.settings.minBoxes, in: 1...model.settings.maxBoxes)
                    Stepper("\(t("maxBoxes")): \(model.settings.maxBoxes)",
                            value: $model.settings.maxBoxes, in: model.settings.minBoxes...model.data.boxes.count)
                }

                Section(t("landTitle")) {
                    Stepper("\(t("landMax")): \(model.settings.maxLandscapes)", value: $model.settings.maxLandscapes, in: 0...4)
                }

                Section(t("theme")) {
                    Picker(t("theme"), selection: $model.settings.appearance) {
                        Text(t("tAuto")).tag(Appearance.auto)
                        Text(t("tLight")).tag(Appearance.light)
                        Text(t("tDark")).tag(Appearance.dark)
                    }
                    .pickerStyle(.segmented)
                    Toggle(t("wake"), isOn: $model.settings.keepAwake)
                    Picker(t("viewMode"), selection: $model.settings.listView) {
                        Text(t("vTable")).tag(false)
                        Text(t("vList")).tag(true)
                    }
                }

                Section {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(t("openIphoneSettings"), destination: url)
                    }
                } header: {
                    Text(t("language"))
                } footer: {
                    Text(t("languageNote"))
                }

                Section {
                } footer: {
                    Text(t("credit"))
                }
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func owned(_ id: String) -> Binding<Bool> {
        Binding(
            get: { model.settings.owned.contains(id) },
            set: { on in
                if on { model.settings.owned.insert(id) } else { model.settings.owned.remove(id) }
            }
        )
    }
}
