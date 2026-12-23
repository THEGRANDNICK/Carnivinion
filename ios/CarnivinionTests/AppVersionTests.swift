import XCTest
@testable import Carnivinion

final class AppVersionTests: XCTestCase {
    func testVersionBuildAndPullRequest() {
        let info = ["CFBundleShortVersionString": "0.2.0", "CFBundleVersion": "67", "PullRequest": "141"]
        XCTAssertEqual(AppVersion.text(info), "0.2.0 (67) beta · PR 141")
    }

    /// A build that no merged pull request started (on the Mac, in CI) has the key, but empty.
    func testWithoutPullRequest() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "PullRequest") as? String, "")
        XCTAssertFalse(AppVersion.text(Bundle.main.infoDictionary).contains("PR"))
    }
}
