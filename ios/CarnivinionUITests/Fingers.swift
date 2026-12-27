import XCTest

/// Fingers moving on their own paths, which XCTest's swipes and pinches cannot do: a flick right after a flick, or two
/// fingers that spread, come together and lift one after the other. Uses XCTest's own event classes by name, only in tests.
struct Fingers {
    struct Step { let time: Double, x: Double, y: Double }

    /// One list of steps for each finger: down at the first, up at the last.
    static func move(_ fingers: [[Step]]) throws {
        typealias Named = @convention(c) (AnyObject, Selector, NSString, Int) -> Unmanaged<AnyObject>
        typealias Down = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Unmanaged<AnyObject>
        typealias Move = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Void
        typealias Lift = @convention(c) (AnyObject, Selector, Double) -> Void
        let record = try call("XCSynthesizedEventRecord", "initWithName:interfaceOrientation:", Named.self) { $0($1, $2, "fingers", 1) }
        for steps in fingers {
            let first = steps[0], last = steps[steps.count - 1]
            let path = try call("XCPointerEventPath", "initForTouchAtPoint:offset:", Down.self) {
                $0($1, $2, CGPoint(x: first.x, y: first.y), first.time)
            }
            for (from, to) in zip(steps, steps.dropFirst()) {
                let count = max(1, Int((to.time - from.time) * 60))
                for i in 1...count {
                    let part = Double(i) / Double(count), move = NSSelectorFromString("moveToPoint:atOffset:")
                    unsafeBitCast(path.method(for: move), to: Move.self)(
                        path, move, CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part),
                        from.time + (to.time - from.time) * part)
                }
            }
            let lift = NSSelectorFromString("liftUpAtOffset:")
            unsafeBitCast(path.method(for: lift), to: Lift.self)(path, lift, last.time)
            _ = record.perform(NSSelectorFromString("addPointerEventPath:"), with: path)
        }
        typealias Send = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer?) -> Bool
        let send = NSSelectorFromString("synthesizeWithError:")
        XCTAssertTrue(record.responds(to: send) && unsafeBitCast(record.method(for: send), to: Send.self)(record, send, nil), "the fingers did not move")
        Thread.sleep(forTimeInterval: 1.2)
    }

    private static func call<T>(_ name: String, _ selector: String, _ type: T.Type,
                                _ start: (T, AnyObject, Selector) -> Unmanaged<AnyObject>) throws -> NSObject {
        let kind = try XCTUnwrap(NSClassFromString(name) as? NSObject.Type)
        let empty = try XCTUnwrap(kind.perform(NSSelectorFromString("alloc")).takeUnretainedValue() as? NSObject)
        let start = start(unsafeBitCast(empty.method(for: NSSelectorFromString(selector)), to: type), empty, NSSelectorFromString(selector))
        return try XCTUnwrap(start.takeUnretainedValue() as? NSObject)
    }
}
