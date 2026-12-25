import SwiftUI
import XCTest
@testable import Carnivinion

/// Two fingers on a card's picture (#155).
final class PinchPeekTests: XCTestCase {
    private final class Fingers: UIPinchGestureRecognizer {
        var phase = UIGestureRecognizer.State.possible
        var point = CGPoint.zero
        override var state: UIGestureRecognizer.State { get { phase } set { phase = newValue } }
        var touches = 2
        override var numberOfTouches: Int { touches }
        override func location(in view: UIView?) -> CGPoint { point }
    }

    @MainActor
    func testThePictureFollowsTheFingersAndSpringsBack() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        window.isHidden = false
        let scroll = UIScrollView(frame: window.bounds)
        window.addSubview(scroll)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 250, height: 400)).image { $0.fill(CGRect(x: 0, y: 0, width: 250, height: 400)) }
        var lifted = false
        let area = PinchPeek.Area(frame: CGRect(x: 71, y: 100, width: 250, height: 400))
        area.peek = PinchPeek(image: image, lifted: Binding(get: { lifted }, set: { lifted = $0 }))
        scroll.addSubview(area)
        XCTAssertTrue(scroll.gestureRecognizers?.contains { $0 is UIPinchGestureRecognizer && $0.delegate === area } ?? false)

        let fingers = Fingers()
        func send(_ state: UIGestureRecognizer.State, at point: CGPoint, scale: CGFloat) {
            (fingers.phase, fingers.point, fingers.scale) = (state, point, scale)
            area.follow(fingers)
        }
        send(.began, at: CGPoint(x: 196, y: 300), scale: 1)
        let picture = try XCTUnwrap(area.floating)
        XCTAssertTrue(lifted)
        XCTAssertEqual(picture.superview, window)   // over the sheet, not cut off by it
        XCTAssertEqual(picture.frame.minX, 71, accuracy: 0.5)
        XCTAssertEqual(picture.frame.minY, 100, accuracy: 0.5)

        send(.changed, at: CGPoint(x: 206, y: 320), scale: 2)
        XCTAssertEqual(picture.frame.width, 500, accuracy: 0.5)
        XCTAssertEqual(picture.frame.minX, 206 - 250, accuracy: 0.5)   // the point between the fingers stays between them
        XCTAssertEqual(picture.frame.minY, 320 - 400, accuracy: 0.5)
        send(.changed, at: CGPoint(x: 206, y: 320), scale: 9)
        XCTAssertEqual(picture.frame.width, 1000, accuracy: 0.5)
        send(.changed, at: CGPoint(x: 206, y: 320), scale: 0.3)
        XCTAssertEqual(picture.frame.width, 250, accuracy: 0.5)

        // one finger lifts, and the sheet has scrolled meanwhile: back to where its own picture is now
        area.frame.origin.y = 60
        fingers.touches = 1
        send(.changed, at: CGPoint(x: 150, y: 320), scale: 2)
        XCTAssertEqual(picture.frame.minY, 60, accuracy: 0.5)
        send(.cancelled, at: CGPoint(x: 150, y: 320), scale: 2)
        for _ in 0..<40 where picture.superview != nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertNil(picture.superview)
        XCTAssertNil(area.floating)
        XCTAssertFalse(lifted)
    }
}
