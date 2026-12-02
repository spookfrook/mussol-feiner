import Foundation
import XCTest
@testable import MussolFeinerCore

final class ModelsTests: XCTestCase {
    func testProjectCodeNormalization() throws {
        XCTAssertEqual(try ProjectCode.normalize("  abc\n"), "abc")
        XCTAssertEqual(try ProjectCode.normalize("xYz"), "xYz")
    }

    func testProjectNamesAreFreeForm() throws {
        for name in ["A", "ABCD", "A1C", "A C", "Mussol Feiner 2", "Diseño 🦉", "日常"] {
            XCTAssertEqual(try ProjectCode.normalize(name), name)
        }
        XCTAssertThrowsError(try ProjectCode.normalize(""))
        XCTAssertThrowsError(try ProjectCode.normalize("  \n\t"))
    }

    func testFreeFormNamesSurviveExport() throws {
        let entry = try TimeEntry(projectCode: "Diseño 2 | web, \"v3\"", workMode: .deepWork,
                                  start: Date(timeIntervalSince1970: 1000),
                                  end: Date(timeIntervalSince1970: 1100))
        XCTAssertEqual(try DataExporter.decodeJSON(DataExporter.data(for: [entry], format: .json)), [entry])
        let csv = try DataExporter.string(for: [entry], format: .csv)
        XCTAssertTrue(csv.contains("\"Diseño 2 | web, \"\"v3\"\"\""))
        let markdown = try DataExporter.string(for: [entry], format: .markdown)
        XCTAssertTrue(markdown.contains("Diseño 2 \\| web"))
    }

    func testWorkModeMetadata() {
        XCTAssertEqual(WorkMode.deepWork.code, "DPW")
        XCTAssertEqual(WorkMode.deepWork.label, "Deep Work")
        XCTAssertEqual(WorkMode.shallowWork.code, "SHW")
        XCTAssertEqual(WorkMode.activeMeeting.code, "AMT")
        XCTAssertEqual(WorkMode.passiveMeeting.code, "PMT")
        XCTAssertTrue(WorkMode.allCases.allSatisfy { $0.defaultColorHex.hasPrefix("#") })
    }

    func testTimeEntryValidatesAndComputesDuration() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        let entry = try TimeEntry(
            projectCode: "app",
            workMode: .deepWork,
            start: start,
            end: start.addingTimeInterval(90),
            focusScore: 5
        )

        XCTAssertEqual(entry.projectCode, "app")
        XCTAssertEqual(entry.duration, 90)
        XCTAssertEqual(entry.focusScore, 5)
        XCTAssertThrowsError(
            try TimeEntry(
                projectCode: "APP",
                workMode: .deepWork,
                start: start,
                end: start.addingTimeInterval(-1)
            )
        )
        XCTAssertThrowsError(
            try TimeEntry(
                projectCode: "APP",
                workMode: .deepWork,
                start: start,
                end: start,
                focusScore: 6
            )
        )
    }
}
