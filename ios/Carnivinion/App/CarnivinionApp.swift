import SwiftUI

@main
struct CarnivinionApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}

/// The four places of docs/DESIGN.md section 3.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            KingdomView()
                .tabItem { Label(t("kingdomT"), systemImage: "crown") }
                .tag(AppTab.kingdom)
            PodiumView()
                .tabItem { Label(t("podium"), systemImage: "trophy") }
                .tag(AppTab.podium)
            ScanView()
                .tabItem { Label(t("scan"), systemImage: "qrcode.viewfinder") }
                .tag(AppTab.scan)
            SettingsView()
                .tabItem { Label(t("tSettings"), systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .preferredColorScheme(model.settings.appearance.colorScheme)
        .onChange(of: model.settings) { model.save() }
        .onChange(of: model.history) { model.save() }
        .onChange(of: model.seen) { model.save() }
    }
}
