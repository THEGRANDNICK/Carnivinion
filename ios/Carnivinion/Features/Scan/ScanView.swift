import SwiftUI

/// Scannen: read a shared kingdom (QR) or the cards on the table.
/// Camera, QR and Vision text recognition follow (milestone 5); until then a panel says what is coming.
struct ScanView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                StageTitle(title: t("scan"), lead: t("scanAll")).padding(.bottom, 18)
                Panel {
                    PanelRow(title: t("comingSoon")) {
                        Image("tab-scan").resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, SettingsView.garland - 34)
        }
    }
}
