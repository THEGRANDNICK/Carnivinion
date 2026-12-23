import UIKit

/// Every "Teilen" in the app opens the iPhone's own share menu at once (AirDrop, WhatsApp, Messages, Mail …),
/// with "QR-Code zeigen" in it for a friend at the table to scan (owner 2026-12-19: one way of sharing everywhere).
@MainActor
enum FairShare {
    /// A menu is on its way or open: a second tap shows no second one on top.
    private static var showing = false

    static var root: UIViewController? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
    }

    /// The controller in front, to present from.
    static var top: UIViewController? {
        var top = root
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    static func present(_ items: [Any], qr: @escaping () -> Void) {
        guard !showing else { return }
        showing = true
        // a sheet that is just closing (the "Mehr" menu) would refuse the menu: wait until it is gone
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard let top else { showing = false; return }
            let menu = UIActivityViewController(activityItems: items, applicationActivities: [QRActivity(action: qr)])
            menu.excludedActivityTypes = [.sharePlay]   // it would start a call without the kingdom; "Mehr" has the live one (#117)
            menu.completionWithItemsHandler = { _, _, _, _ in showing = false }
            // iPad: a popover from the middle of the screen
            if let popover = menu.popoverPresentationController {
                popover.sourceView = top.view
                popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            top.present(menu, animated: true)
        }
    }

    /// "QR-Code zeigen" among the menu's actions: opens the app's sheet with the big code.
    private final class QRActivity: UIActivity {
        let action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }

        override var activityTitle: String? { t("showQR") }
        override var activityImage: UIImage? { UIImage(systemName: "qrcode") }
        override var activityType: UIActivity.ActivityType? { UIActivity.ActivityType("de.nicolasvogt.carnivinion.qr") }
        override class var activityCategory: UIActivity.Category { .action }
        override func canPerform(withActivityItems activityItems: [Any]) -> Bool { true }

        override func perform() {
            activityDidFinish(true)
            let action = action
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { action() }
        }
    }
}
