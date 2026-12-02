import Foundation

enum HarnessFailure: Error, CustomStringConvertible {
    case expectation(String)

    var description: String {
        switch self {
        case let .expectation(message): return message
        }
    }
}

@main
enum MussolFeinerCoreHarness {
    @MainActor
    static func main() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("MussolFeinerHarness-\(UUID().uuidString)", isDirectory: true)
        let storage = root.appendingPathComponent("time-tracking.json")
        defer { try? fileManager.removeItem(at: root) }

        let store = try TimeTrackingStore(storageURL: storage)
        let monday = isoDate("2026-07-13T09:00:00Z")

        try expect(store.entries.isEmpty, "Store should start empty")
        try expect(store.activeTimer == nil, "Store should start without an active timer")

        let firstSwitch = try store.startTimer(
            projectCode: "ONE",
            workMode: .deepWork,
            at: monday
        )
        try expect(firstSwitch == nil, "First start should not create a completed entry")

        let completedDeep = try store.startTimer(
            projectCode: "TWO",
            workMode: .activeMeeting,
            at: monday.addingTimeInterval(3_600)
        )
        try expect(completedDeep?.projectCode == "ONE", "Switch should complete the previous project")
        try expect(completedDeep?.duration == 3_600, "Switched entry should preserve its duration")

        let completedMeeting = try store.stopTimer(
            at: monday.addingTimeInterval(5_400),
            focusScore: 4
        )
        try expect(completedMeeting?.projectCode == "TWO", "Stop should complete the active timer")

        _ = try store.addEntry(
            projectCode: "TRI",
            workMode: .shallowWork,
            start: monday.addingTimeInterval(5_400),
            end: monday.addingTimeInterval(7_200),
            focusScore: 2
        )

        let reloaded = try TimeTrackingStore(storageURL: storage)
        try expect(reloaded.entries.count == 3, "Reload should recover all completed entries")
        try expect(reloaded.activeTimer == nil, "Reload should preserve stopped timer state")

        let week = AnalyticsEngine.weekInterval(containing: monday)
        let summary = AnalyticsEngine.summary(entries: reloaded.entries, in: week)
        try expect(summary.totalDuration == 7_200, "Weekly total should include all overlapping time")
        try expect(summary.duration(for: .deepWork) == 3_600, "Deep Work total is incorrect")
        try expect(summary.duration(forProject: "ONE") == 3_600, "An exact project name should match")
        try expect(summary.duration(forProject: "one") == 0, "Project names should preserve case")
        try expect(summary.meetingDuration == 1_800, "Meeting total is incorrect")
        try expect(abs((summary.averageFocusScore ?? 0) - 3.0) < 0.0001, "Focus must be duration-weighted")

        let mondayComponents = Calendar(identifier: .gregorian).dateComponents(
            [.weekday],
            from: week.start
        )
        try expect(mondayComponents.weekday == 2, "Week buckets must start on Monday")

        let json = try DataExporter.data(for: reloaded.entries, format: .json)
        let decoded = try DataExporter.decodeJSON(json)
        try expect(decoded.count == 3, "JSON export should round-trip")

        let csv = try DataExporter.string(for: reloaded.entries, format: .csv)
        try expect(csv.contains("Deep Work,DPW"), "CSV export is missing work-mode fields")
        try expect(csv.hasSuffix("\r\n"), "CSV export must use RFC 4180 line endings")
        let csvRows = csv.components(separatedBy: "\r\n")
        try expect(csvRows.count == 5, "CSV export must contain a header plus three rows")
        try expect(csvRows.last == "", "CSV export must end after its final line ending")
        try expect(
            csvRows.dropFirst().dropLast().contains(where: { $0.hasSuffix(",") }),
            "CSV export must leave a missing focus score blank"
        )

        let markdown = try DataExporter.string(for: reloaded.entries, format: .markdown)
        try expect(markdown.contains("| ONE | Deep Work |"), "Markdown export is missing entries")

        let directoryPermissions = try fileManager.attributesOfItem(
            atPath: storage.deletingLastPathComponent().path
        )[.posixPermissions] as? NSNumber
        let filePermissions = try fileManager.attributesOfItem(atPath: storage.path)[.posixPermissions] as? NSNumber
        try expect(directoryPermissions?.intValue == 0o700, "Storage directory must be owner-only")
        try expect(filePermissions?.intValue == 0o600, "Storage file must be owner-only")

        do {
            _ = try TimeEntry(
                projectCode: " \n\t ",
                workMode: .deepWork,
                start: monday,
                end: monday.addingTimeInterval(60)
            )
            throw HarnessFailure.expectation("Blank project names must be rejected")
        } catch TimeTrackingValidationError.invalidProjectCode {
            // Expected.
        }

        for (text, seconds) in ["25m": 1500.0, "1h 30m": 5400, "1:30": 5400, "01:30:05": 5405, "5": 300, "0": 0, "15s": 15] {
            try expect(ElapsedTimeParser.parse(text) == seconds, "Duration parsing failed for \(text)")
        }
        for text in ["", "-5m", "1:60", "1:20:70", "abc", "2h garbage", "99999999h", "1.5m", ":30"] {
            try expect(ElapsedTimeParser.parse(text) == nil, "Invalid duration accepted: \(text)")
        }
        let editStore = try TimeTrackingStore(storageURL: root.appendingPathComponent("edit.json"))
        _ = try editStore.startTimer(projectCode: "ONE", workMode: .deepWork, at: monday)
        try editStore.updateActiveElapsed(1500, at: monday)
        try expect(editStore.entries.isEmpty, "Adjusting elapsed time must not split the session")
        try expect(editStore.activeTimer?.start == monday.addingTimeInterval(-1500), "Elapsed adjustment incorrect")
        let editReloaded = try TimeTrackingStore(storageURL: editStore.storageURL)
        try expect(editReloaded.activeTimer == editStore.activeTimer, "Corrected timer did not survive reload")
        for invalid in [-1.0, Double.nan, Double.infinity, 8.0 * 86400] {
            do {
                try editStore.updateActiveElapsed(invalid, at: monday)
                throw HarnessFailure.expectation("Invalid elapsed correction accepted")
            } catch TimeTrackingValidationError.invalidElapsedTime { }
        }
        try expect(editStore.activeTimer == editReloaded.activeTimer, "Invalid correction changed timer")
        let completed = try editStore.stopTimer(at: monday.addingTimeInterval(60))!
        try expect(completed.duration == 1560, "Corrected timer duration lost on stop")
        do {
            try editStore.updateActiveElapsed(30, at: monday)
            throw HarnessFailure.expectation("Correction accepted without a running timer")
        } catch TimeTrackingValidationError.noActiveTimer { }
        try editStore.delete(id: completed.id)
        try editStore.add(completed)
        let undoReloaded = try TimeTrackingStore(storageURL: editStore.storageURL)
        try expect(undoReloaded.entries == [completed], "Undo did not restore the original entry identity")

        let names = ["A", "Mussol Feiner 2", "Diseño 🦉 | web, \"v3\"", "日常"]
        let namesStore = try TimeTrackingStore(storageURL: root.appendingPathComponent("names.json"))
        for (index, name) in names.enumerated() {
            let start = monday.addingTimeInterval(Double(index * 60))
            _ = try namesStore.startTimer(projectCode: "  \(name)  ", workMode: .deepWork, at: start)
            let restored = try TimeTrackingStore(storageURL: namesStore.storageURL)
            try expect(restored.activeTimer?.projectCode == name, "Project name changed during active recovery")
            _ = try namesStore.stopTimer(at: start.addingTimeInterval(30))
        }
        let namesReloaded = try TimeTrackingStore(storageURL: namesStore.storageURL)
        try expect(Set(namesReloaded.entries.map(\.projectCode)) == Set(names), "Free-form names lost on reload")
        let namesJSON = try DataExporter.data(for: namesReloaded.entries, format: .json)
        let namesDecoded = try DataExporter.decodeJSON(namesJSON)
        try expect(Set(namesDecoded.map(\.projectCode)) == Set(names), "Names lost in JSON export")
        let namesCSV = try DataExporter.string(for: namesReloaded.entries, format: .csv)
        try expect(namesCSV.contains("\"Diseño 🦉 | web, \"\"v3\"\"\""), "Names not escaped in CSV")
        let namesMD = try DataExporter.string(for: namesReloaded.entries, format: .markdown)
        try expect(namesMD.contains("Diseño 🦉 \\| web"), "Names not escaped in Markdown")

        print("MussolFeinerCore harness passed, including duration correction, recovery and undo")
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw HarnessFailure.expectation(message) }
    }

    private static func isoDate(_ value: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: value)!
    }
}
