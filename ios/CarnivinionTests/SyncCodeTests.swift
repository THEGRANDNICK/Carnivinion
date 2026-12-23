import SwiftUI
import XCTest
@testable import Carnivinion

/// The website's sync link and which picture packs a collection loads.
final class SyncCodeTests: XCTestCase {
    /// base64url of {"r":"owner/scores","t":"github_pat_x?y"}, as the website writes it (no padding, - and _).
    let code = "eyJyIjoib3duZXIvc2NvcmVzIiwidCI6ImdpdGh1Yl9wYXRfeD95In0"

    func testParsesLinkAndBareCode() {
        for text in ["https://carnivinion.de/#y=\(code)", "https://carnivinion.de/?a=1#k=x&y=\(code)&z=2", " \(code)\n"] {
            let parsed = SyncCode.parse(text)
            XCTAssertEqual(parsed?.repo, "owner/scores", text)
            XCTAssertEqual(parsed?.token, "github_pat_x?y", text)
        }
        XCTAssertNil(SyncCode.parse("https://carnivinion.de/#y=notbase64!"))
        XCTAssertNil(SyncCode.parse(""))
    }

    func testInviteLinkBringsRepositoryAndTokenBack() throws {
        let link = try XCTUnwrap(SyncCode.link(repo: "owner/scores", token: "github_pat_x?y"))
        XCTAssertEqual(link.scheme, "https")   // never plain http: the link holds the token
        XCTAssertEqual(ShareCode.value(of: "y", in: link.absoluteString), code)
        let parsed = SyncCode.parse(link.absoluteString)
        XCTAssertEqual(parsed?.repo, "owner/scores")
        XCTAssertEqual(parsed?.token, "github_pat_x?y")
    }

    /// A picture of the sheet for the design check, as `testPackListPicture`: only a connected device shows it.
    @MainActor
    func testInviteSheetPicture() throws {
        let host = UIHostingController(rootView: SyncCodeSheet(repo: "owner/scores", token: "github_pat_x?y"))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 640)
        window.rootViewController = host
        window.isHidden = false
        host.view.layoutIfNeeded()
        var drawn = false
        let picture = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            drawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        XCTAssertTrue(drawn, "the picture is empty")
        let attachment = XCTAttachment(image: picture)
        attachment.name = "invite-sheet"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testRepositoryIsCleanedLikeTheWebsite() {
        XCTAssertEqual(SyncCode.repo(" https://github.com/owner/scores.git/ \n"), "owner/scores")
        XCTAssertEqual(SyncCode.repo("http://github.com/owner/my_scores-1.0"), "owner/my_scores-1.0")
        XCTAssertEqual(SyncCode.repo("owner/scores//"), "owner/scores")
        let bad = ["", "owner", "owner/scores/issues", "owner/sc ores", "../x/y", "../x", "owner/..", "owner/scores?x",
                   "https://gitlab.com/owner/scores"]
        for bad in bad {
            XCTAssertNil(SyncCode.repo(bad), bad)
        }
    }

    func testWantedPicturePacks() {
        let boxes: Set = ["seaside", "cornucopia", "guilds", "promo", "intrigue"]
        let owned: Set = ["seaside", "guilds"]
        XCTAssertTrue(SyncCode.wanted("seaside.zip", owned: owned, boxes: boxes, promos: false))
        XCTAssertTrue(SyncCode.wanted("seaside-2.zip", owned: owned, boxes: boxes, promos: false))
        XCTAssertFalse(SyncCode.wanted("intrigue.zip", owned: owned, boxes: boxes, promos: false))
        XCTAssertTrue(SyncCode.wanted("cornucopia_guilds.zip", owned: owned, boxes: boxes, promos: false))
        XCTAssertFalse(SyncCode.wanted("promo.zip", owned: owned, boxes: boxes, promos: false))
        XCTAssertTrue(SyncCode.wanted("promo.zip", owned: owned, boxes: boxes, promos: true))
        XCTAssertTrue(SyncCode.wanted("common.zip", owned: owned, boxes: boxes, promos: false))
    }
}
