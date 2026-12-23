import CoreImage.CIFilterBuiltins
import SwiftUI

/// The website's address; share links open there, and the app reads them back when scanned.
/// Not the old github.io one: it redirects over plain http, where others in the network could read a sync link's token.
let websiteURL = "https://carnivinion.duckdns.org/"

/// "Teilen" on the table (web `share`): the kingdom as QR code and link, the same `#c=` code as the website,
/// and "Favorit speichern" to keep it by name without playing it (web `favSheet`).
struct ShareSheet: View {
    @Environment(AppModel.self) private var model
    let kingdom: Kingdom
    @State private var favName = ""
    @State private var saved = false

    var body: some View {
        let url = websiteURL + "#c=" + ShareCode(data: model.data).encode(kingdom)
        ParchmentSheet(title: t("share")) {
            VStack(spacing: Theme.Space.m) {
                Text("👑 " + t("kingdomQR")).font(.fair(20))
                Text(t("shareQR")).font(.text(15)).multilineTextAlignment(.center)
                QRCodeView(text: url).frame(width: 260, height: 260)
                HStack(spacing: Theme.Space.s) {
                    if let link = URL(string: url) {
                        ShareLink(item: link, message: Text(summary)) { Text(t("shareLink")) }
                    }
                    Button(t("copyLink")) {
                        UIPasteboard.general.string = url
                        model.toast = t("copied")
                    }
                }
                .buttonStyle(StallButtonStyle())
                Text(t("scanInApp")).font(.text(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                Text(summary).font(.text(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).textSelection(.enabled)
                Text(t("saveFav")).font(.fair(20)).padding(.top, Theme.Space.s).accessibilityAddTraits(.isHeader)
                HStack {
                    TextField(t("favName"), text: $favName).fairField().submitLabel(.done)
                    Button {
                        model.saveFavorite(kingdom, name: favName)
                        saved = true
                    } label: {
                        Label(t("favorite"), systemImage: saved ? "star.fill" : "star")
                    }
                    .buttonStyle(StallButtonStyle())
                    .disabled(saved)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear { favName = kingdom.boxes.map(model.boxName).joined(separator: " + ") }
        .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
    }

    /// "Village, Smithy … | Alms" (web `kingdomSummary`).
    private var summary: String {
        kingdom.piles.sorted { (model.data.cards[$0]?.costKey ?? 0, $0) < (model.data.cards[$1]?.costKey ?? 0, $1) }.map(model.cardName)
            .joined(separator: ", ")
            + (kingdom.landscapes.isEmpty ? "" : " | " + kingdom.landscapes.map(model.cardName).joined(separator: ", "))
    }
}

/// A QR code drawn sharp at any size, dark on white like the website's.
struct QRCodeView: View {
    let text: String

    var body: some View {
        if let image = Self.image(text) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(10)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel(t("kingdomQR"))
        }
    }

    static func image(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let colored = output.applyingFilter("CIFalseColor", parameters: [
            "inputColor0": CIColor(red: 0x2B / 255, green: 0x1E / 255, blue: 0x14 / 255), "inputColor1": CIColor.white
        ])
        return CIContext().createCGImage(colored, from: colored.extent)
    }
}
