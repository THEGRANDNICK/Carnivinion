import SwiftUI

/// "Punktestand teilen" (web `scoreSheet`, `shareScoreFile`): the results as a `#s=` QR code and link a friend scans,
/// or as the website's file with every game; nothing is counted twice when it comes in.
struct ScoreShareSheet: View {
    @Environment(AppModel.self) private var model
    @State private var shared: (code: String, n: Int, total: Int)?
    @State private var file: URL?

    var body: some View {
        ParchmentSheet(title: t("shareScores")) {
            VStack(spacing: Theme.Space.m) {
                if let shared {
                    let url = websiteURL + "#s=" + shared.code
                    Text("🏆 " + t("scoreQR", ["n": "\(shared.total)"])).font(.fair(20))
                    Text(t("shareScoresHint")).font(.text(15)).multilineTextAlignment(.center)
                    QRCodeView(text: url).frame(width: 280, height: 280)
                    if shared.n < shared.total {
                        Text(t("scoreTrim", ["n": "\(shared.n)"])).font(.text(14).weight(.bold)).multilineTextAlignment(.center)
                    }
                    HStack(spacing: Theme.Space.s) {
                        if let link = URL(string: url) { ShareLink(item: link) { Text(t("shareLink")) } }
                        Button(t("copyLink")) {
                            UIPasteboard.general.string = url
                            model.toast = t("copied")
                        }
                    }
                    .buttonStyle(StallButtonStyle())
                    Text(t("scanInApp")).font(.text(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    if let file {
                        ShareLink(item: file) { Label(t("shareFile"), systemImage: "doc") }.buttonStyle(StallButtonStyle())
                        Text(t("scoreFileHint")).font(.text(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    }
                } else {
                    Text(t("noScores")).font(.text(15))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .overlay(alignment: .bottom) { ToastView().allowsHitTesting(false) }
        .task {
            let codes = ShareCode(data: model.data)
            shared = ScoreShare.code(model.history, codes: codes)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(ScoreShare.fileName())
            if shared != nil, (try? ScoreShare.file(model.history, codes: codes)?.write(to: url, options: .atomic)) != nil { file = url }
        }
    }
}
