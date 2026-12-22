import XCTest
import UIKit
@testable import Carnivinion

/// A camera-sized picture is read small and decoded once, so the table scrolls smoothly (#49).
final class AssetDecodeTests: XCTestCase {
    func testABigPhotoIsReadAtMostSidePixelsLong() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("big-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 3024, height: 4032), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3024, height: 4032))
        }
        try XCTUnwrap(big.jpegData(compressionQuality: 0.5)).write(to: url)

        let image = try XCTUnwrap(Assets.decoded(url))
        let cg = try XCTUnwrap(image.cgImage)
        XCTAssertEqual(max(cg.width, cg.height), Assets.side)
        XCTAssertEqual(Double(cg.width) / Double(cg.height), 3024.0 / 4032.0, accuracy: 0.01, "kept in proportion")
    }

    func testASmallPictureStaysItsSize() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("small-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400), format: format).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
        }
        try XCTUnwrap(small.jpegData(compressionQuality: 0.5)).write(to: url)
        XCTAssertEqual(Assets.decoded(url)?.cgImage?.height, 400)
    }

    /// The table never waits for a photo: a paper sheet first, the picture (half as long) once read (#79).
    @MainActor func testTheTableGetsAStandInThenThePicture() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 2800), format: format).image { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 2800))
        }
        try XCTUnwrap(photo.jpegData(compressionQuality: 0.5)).write(to: dir.appendingPathComponent("Moat.jpg"))
        let assets = Assets(directory: dir)

        XCTAssertTrue(assets.thumb("Moat") === Assets.blank, "not read on the main thread")
        XCTAssertNil(assets.thumb("Village"), "no picture, no stand-in")
        var picture = assets.thumb("Moat")
        for _ in 0..<200 where picture === Assets.blank {
            try await Task.sleep(for: .milliseconds(10))
            picture = assets.thumb("Moat")
        }
        XCTAssertEqual(picture?.cgImage?.height, Assets.side / 2)

        XCTAssertNil(assets.sharp("Moat"), "the card sheet's sharp picture is read in the background too")
        var sharp = assets.sharp("Moat")
        for _ in 0..<200 where sharp == nil {
            try await Task.sleep(for: .milliseconds(10))
            sharp = assets.sharp("Moat")
        }
        XCTAssertEqual(sharp?.cgImage?.height, Assets.side)
    }

    /// A picture that cannot be read is drawn without one, and not read again on every redraw (#79).
    @MainActor func testAnUnreadablePictureFallsBackToTheDrawnCard() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("not a picture".utf8).write(to: dir.appendingPathComponent("Moat.jpg"))
        let assets = Assets(directory: dir)
        var picture = assets.thumb("Moat")
        for _ in 0..<200 where picture === Assets.blank {
            try await Task.sleep(for: .milliseconds(10))
            picture = assets.thumb("Moat")
        }
        XCTAssertNil(picture)
    }

    /// A picture removed while it is still being read does not come back from that reading (#79).
    @MainActor func testARemovedPictureIsNotShownByAnOldReading() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 640)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 640))
        }
        try XCTUnwrap(photo.jpegData(compressionQuality: 0.5)).write(to: dir.appendingPathComponent("Moat.jpg"))
        let assets = Assets(directory: dir)
        XCTAssertTrue(assets.thumb("Moat") === Assets.blank)
        XCTAssertNil(assets.sharp("Moat"))
        assets.remove("Moat")
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertNil(assets.thumb("Moat"))
        XCTAssertNil(assets.sharp("Moat"))
    }

    /// The catalog's grid gets a small picture with round corners, and never an old one after a replace or removal.
    @MainActor func testTheGridPictureIsSmallAndNeverStale() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = { (size: CGSize) in
            UIGraphicsImageRenderer(size: size, format: format).image { context in
                UIColor.green.setFill()
                context.fill(CGRect(origin: .zero, size: size))
            }.jpegData(compressionQuality: 0.5)
        }
        let assets = Assets(directory: dir)
        let none = await assets.gridPicture("Moat")
        XCTAssertNil(none)

        var saved = await assets.putPicture(try XCTUnwrap(photo(CGSize(width: 1000, height: 1600))), for: "Moat")
        XCTAssertTrue(saved)
        let first = await assets.gridPicture("Moat")
        XCTAssertEqual(first?.cgImage?.height, 560)
        let alpha = try XCTUnwrap(first?.cgImage?.alphaInfo)
        XCTAssertTrue([.premultipliedFirst, .premultipliedLast].contains(alpha), "see-through round corners")
        XCTAssertTrue(assets.gridCached("Moat") === first)

        saved = await assets.putPicture(try XCTUnwrap(photo(CGSize(width: 1600, height: 1000))), for: "Moat")
        XCTAssertTrue(saved)
        XCTAssertNil(assets.gridCached("Moat"), "the replaced picture is gone")
        let second = await assets.gridPicture("Moat")
        XCTAssertEqual(second?.cgImage?.width, 560)

        assets.remove("Moat")
        XCTAssertNil(assets.gridCached("Moat"))
    }

    /// A picture removed while the grid reads it does not come back from that reading.
    @MainActor func testARemovedPictureDoesNotComeBackToTheGrid() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 875, height: 1400)).image { _ in }
        let assets = Assets(directory: dir)
        _ = await assets.putPicture(try XCTUnwrap(photo.jpegData(compressionQuality: 0.5)), for: "Moat")
        let task = Task { await assets.gridPicture("Moat") }
        await Task.yield()   // the reading has begun
        assets.remove("Moat")
        let picture = await task.value
        XCTAssertNil(picture)
        XCTAssertNil(assets.gridCached("Moat"))
    }

    /// A card scrolled away before its turn is not read at all.
    @MainActor func testACancelledGridPictureIsNotRead() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 50, height: 80)).image { _ in }
        let assets = Assets(directory: dir)
        _ = await assets.putPicture(try XCTUnwrap(photo.jpegData(compressionQuality: 0.5)), for: "Moat")
        let task = Task { await assets.gridPicture("Moat") }
        task.cancel()
        let picture = await task.value
        XCTAssertNil(picture)
        XCTAssertNil(assets.gridCached("Moat"))
    }

    /// The sky's parts stand where the clock has them, so a rebuild (turning the phone) does not make them jump (#79).
    func testTheSkyFollowsTheClock() {
        XCTAssertEqual(SkyMotionView.phase(duration: 16, delay: 0, at: 40), 0.5, accuracy: 1e-9)
        XCTAssertEqual(SkyMotionView.phase(duration: 70, delay: -10, at: 40), 50.0 / 70, accuracy: 1e-9)
        XCTAssertEqual(SkyMotionView.phase(duration: 10, delay: 0, at: -3), 0.7, accuracy: 1e-9, "never below 0")
    }
}
