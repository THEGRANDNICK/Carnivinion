import SwiftUI

/// Scannen: read a shared kingdom (QR) or the cards on the table.
/// Placeholder; camera, QR and Vision text recognition follow (milestone 5).
struct ScanView: View {
    var body: some View {
        VStack(spacing: 0) {
            StageTitle(title: t("scan"))
            EmptyState(icon: "qrcode.viewfinder", text: t("scanAll") + "\n\n" + t("comingSoon"))
        }
    }
}
