import Foundation
import Testing
@testable import Carnivinion

/// Shared links open in the app when it is installed (#140): the address in them, the app's entitlement
/// and the website's `.well-known/apple-app-site-association` have to name each other.
struct UniversalLinkTests {
    private let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func theAppClaimsTheAddressOfItsLinks() throws {
        let file = try Data(contentsOf: repo.appending(path: "ios/Carnivinion/Carnivinion.entitlements"))
        let entitlements = try #require(PropertyListSerialization.propertyList(from: file, format: nil) as? [String: Any])
        let host = try #require(URL(string: websiteURL)?.host())
        #expect(entitlements["com.apple.developer.associated-domains"] as? [String] == ["applinks:" + host])
    }

    @Test func theWebsiteHandsItsLinksToTheApp() throws {
        struct Site: Decodable {
            struct Links: Decodable { let details: [Detail] }
            struct Detail: Decodable { let appIDs: [String], components: [[String: String]] }
            let applinks: Links
        }
        let file = try Data(contentsOf: repo.appending(path: ".well-known/apple-app-site-association"))
        let detail = try #require(JSONDecoder().decode(Site.self, from: file).applinks.details.first)
        #expect(detail.appIDs == ["RUVVDK3H7A.de.nicolasvogt.carnivinion"])
        // the keys `RootView.openLink` reads; the bare website stays in the browser
        #expect(detail.components.compactMap { $0["#"] } == ["c=*", "q=*", "s=*", "y=*"])
    }

    /// GitHub Pages leaves the folder out unless told otherwise, and serves the address in CNAME.
    @Test func theWebsitePublishesTheFile() throws {
        let config = try String(contentsOf: repo.appending(path: "_config.yml"), encoding: .utf8)
        #expect(config.contains("include: [\".well-known\"]"))
        let name = try String(contentsOf: repo.appending(path: "CNAME"), encoding: .utf8)
        #expect(name.trimmingCharacters(in: .whitespacesAndNewlines) == URL(string: websiteURL)?.host())
    }
}
