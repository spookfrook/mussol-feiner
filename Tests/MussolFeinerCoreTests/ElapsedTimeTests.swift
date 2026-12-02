import Foundation
import XCTest
@testable import MussolFeinerCore

final class ElapsedTimeTests: XCTestCase {
    func testDurationInputFormatsAndLimits() {
        for (text, seconds) in ["25m": 1500.0, "1h 30m": 5400, "1:30": 5400, "01:30:05": 5405, "5": 300, "0": 0, "15s": 15] {
            XCTAssertEqual(ElapsedTimeParser.parse(text), seconds, text)
        }
        for text in ["", "-5m", "1:60", "1:20:70", "abc", "2h garbage", "99999999h", "1.5m", ":30"] {
            XCTAssertNil(ElapsedTimeParser.parse(text), text)
        }
    }

    @MainActor
    func testElapsedCorrectionPersistsWithoutSplittingSession() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("test.json")
        let store = try TimeTrackingStore(storageURL: url)
        let now = Date(timeIntervalSince1970: 1_000_000)
        _ = try store.startTimer(projectCode: "ONE", workMode: .deepWork, at: now)
        try store.updateActiveElapsed(1500, at: now)
        XCTAssertEqual(store.activeTimer?.start, now.addingTimeInterval(-1500))
        XCTAssertEqual(store.activeTimer?.projectCode, "ONE")
        XCTAssertTrue(store.entries.isEmpty)
        let recovered = try TimeTrackingStore(storageURL: url)
        XCTAssertEqual(recovered.activeTimer, store.activeTimer)
        XCTAssertThrowsError(try store.updateActiveElapsed(-1, at: now))
        XCTAssertThrowsError(try store.updateActiveElapsed(.nan, at: now))
        XCTAssertEqual(store.activeTimer, recovered.activeTimer)
        let completed = try store.stopTimer(at: now.addingTimeInterval(60))
        XCTAssertEqual(completed?.duration, 1560)
        XCTAssertThrowsError(try store.updateActiveElapsed(30, at: now))
        try store.delete(id: completed!.id)
        try store.add(completed!)
        XCTAssertEqual(store.entries, [completed!])
    }
}
