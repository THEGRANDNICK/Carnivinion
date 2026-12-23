import XCTest
@testable import Carnivinion

final class AppVersionTests: XCTestCase {
    func testVersionBuildAndPullRequest() {
        let info = ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "67", "PullRequest": "141"]
        XCTAssertEqual(AppVersion.text(info), "0.2.0 (67) beta · PR 141")
    }

    /// A build that no merged pull request started (on the Mac, in CI) has the key, but empty.
    func testWithoutPullRequest() {
        let info = ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "1", "PullRequest": ""]
        XCTAssertEqual(AppVersion.text(info), "0.2.0 (1) beta")
    }

    /// The build setting reaches the app: nothing or a number, never the unfilled "$(PULL_REQUEST)".
    func testTheAppCarriesTheKey() throws {
        let pull = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "PullRequest") as? String)
        XCTAssertTrue(pull.allSatisfy(\.isNumber), pull)
    }
}
