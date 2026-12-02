import Foundation
import Combine

@main
enum WorkspaceHarness {
    @MainActor
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("MussolWorkspace-\(UUID().uuidString)")
        let suite = "MussolWorkspaceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer {
            try? FileManager.default.removeItem(at: root)
            defaults.removePersistentDomain(forName: suite)
        }
        let store = try TimeTrackingStore(storageURL: root.appendingPathComponent("time.json"))
        let model = TrackerViewModel(store: store, defaults: defaults)
        check(!model.clock.isTicking, "An idle app must not schedule clock ticks")
        model.startTimer(projectCode: "  Mussol Feiner 2  ", mode: .deepWork, elapsedText: "25m")
        check(!model.clock.isTicking, "Hidden timer with hidden menu clock must not tick")
        model.setPopoverVisible(true)
        check(model.clock.isTicking, "Visible timer must refresh")
        model.setPopoverVisible(false)
        check(!model.clock.isTicking, "Closing the panel must stop clock updates")
        model.setWorkspaceVisible(true)
        check(model.clock.isTicking, "Open workspace clock must refresh")
        model.setWorkspaceVisible(false)
        check(!model.clock.isTicking, "Closing the workspace must stop clock updates")
        check(model.activeTimer?.projectCode == "Mussol Feiner 2" && model.elapsed >= 1500, "Backdated start failed")
        let original = store.activeTimer
        model.startTimer(projectCode: "Mussol Feiner 2", mode: .deepWork)
        check(store.entries.isEmpty && store.activeTimer == original, "Duplicate click split the timer")
        check(!model.correctElapsed("broken"), "Invalid elapsed value accepted")
        check(store.activeTimer == original, "Invalid correction changed the timer")
        check(model.correctElapsed("30m"), "Valid correction failed")
        check(model.alertMessage == nil && store.entries.isEmpty, "Correction left a stale error or split the timer")
        model.startTimer(projectCode: "Reunión con diseño", mode: .activeMeeting)
        check(store.entries.count == 1 && model.activeTimer?.projectCode == "Reunión con diseño", "Switch lost the first session")
        let first = store.entries[0]
        check(first.duration >= 1800 && first.workMode == .deepWork, "Switch corrupted the first session")
        model.setPendingFocus(4)
        check(store.entries.first?.focusScore == 4 && model.pendingFocusEntryID == nil, "Focus review did not save")
        model.stopTimer()
        check(store.entries.count == 2 && model.activeTimer == nil, "Stop did not save the second session")
        check(!model.clock.isTicking, "Stopped timer must not tick")
        model.skipPendingFocus()
        check(model.pendingFocusEntryID == nil, "Skip left the focus prompt open")
        model.toggleFavorite("Mussol Feiner 2")
        let restored = TrackerViewModel(store: try TimeTrackingStore(storageURL: store.storageURL), defaults: defaults)
        check(restored.favoriteCodes == ["Mussol Feiner 2"] && restored.recentProjects.first == "Mussol Feiner 2", "Favorite not retained")
        let row = model.entries.first { $0.projectCode == "Mussol Feiner 2" }!
        model.delete(row)
        check(store.entries.count == 1 && model.lastDeletedEntry?.id == row.id, "Delete not reversible")
        model.undoDelete()
        check(store.entries.count == 2 && store.entries.contains { $0.id == row.id && $0.focusScore == 4 }, "Undo lost entry metadata")
        model.showElapsedInMenuBar = true
        let preferences = TrackerViewModel(store: store, defaults: defaults)
        check(preferences.showElapsedInMenuBar, "Menu-bar preference was lost")
        model.startTimer(projectCode: "2026 | Personal 🦉", mode: .shallowWork)
        check(model.clock.isTicking, "Visible menu clock must tick")
        model.showElapsedInMenuBar = false
        check(!model.clock.isTicking, "Hidden menu clock must stop ticking")
        var draft = EntryDraft(entry: model.entries[0])
        draft.projectCode = "Edited project with spaces 42"
        model.save(draft)
        check(model.alertMessage == nil, "Editing a free-form name failed")
        check(store.entries.contains { $0.projectCode == draft.projectCode }, "Edited project name was lost")
        let beforeBlank = store.activeTimer
        model.startTimer(projectCode: "   ", mode: .deepWork)
        check(store.activeTimer == beforeBlank && model.alertMessage != nil, "Blank name replaced a running timer")
        check("A very long project name 🦉".menuBarProjectName.count <= 18, "Menu bar name must stay compact")
        check("Research & design 2".projectCode == "Research & design 2", "Input normalization altered the name")
        model.stopTimer()
        verifyWorkdayMap()
        print("Workspace harness passed: timers, focus, undo, preferences, overlapping sessions, gaps, DST")
    }

    private static func verifyWorkdayMap() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        let spring = calendar.date(from: DateComponents(year: 2026, month: 3, day: 29))!
        let day = calendar.dateInterval(of: .day, for: spring)!
        check(day.duration == 23 * 3600, "Expected the short DST day")
        func time(_ hours: Double) -> Date { day.start.addingTimeInterval(hours * 3600) }
        func entry(_ start: Double, _ end: Double, _ mode: UIWorkMode = .deepWork) -> UIEntry {
            UIEntry(id: UUID(), projectCode: "Studio", mode: mode, startDate: time(start), endDate: time(end))
        }
        let entries = [entry(-2,1), entry(0.5,2), entry(1,1.5,.shallowWork), entry(5,7), entry(4,4), entry(23,25)]
        let running = UIActiveTimer(projectCode: "Reading", mode: .passiveMeeting, startedAt: time(8))
        let map = WorkdayMap(day: day, entries: entries, active: running, now: time(30), calendar: calendar)
        check(map.segments.count == 5 && map.laneCounts[.deepWork] == 2, "Sessions at a boundary or overlap plotted incorrectly")
        check(map.segments.first?.interval.start == day.start && map.segments.last?.interval.end == day.end,
              "Midnight clipping lost time")
        check(map.gaps == [DateInterval(start: time(2), end: time(5)), DateInterval(start: time(7), end: time(8))],
              "Gaps must use the union of all overlapping sessions")
        check(map.logged == 20 * 3600, "Logged total should match the sum of clipped records, including overlaps")
        check(WorkdayMap.ticks(in: day).last == day.end && WorkdayMap.position(day.end, in: day) == 1, "Invalid DST axis")
        let sparse = WorkdayMap(day: day, entries: [entry(9.5,10)], active: nil, calendar: calendar)
        check(sparse.activity == DateInterval(start: time(9), end: time(10)) && sparse.gaps.isEmpty, "Incorrect zoom or spurious gap")
        let empty = WorkdayMap(day: day, entries: [], active: nil, calendar: calendar)
        check(empty.segments.isEmpty && empty.gaps.isEmpty && empty.activity == day, "Empty day invented activity")
    }

    private static func check(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), message)
    }
}
