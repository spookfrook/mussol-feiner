import Foundation
import Combine

enum UIWorkMode: String, CaseIterable, Identifiable, Codable {
    case deepWork
    case shallowWork
    case activeMeeting
    case passiveMeeting

    var id: String { rawValue }

    var code: String {
        switch self {
        case .deepWork: return "DPW"
        case .shallowWork: return "SHW"
        case .activeMeeting: return "AMT"
        case .passiveMeeting: return "PMT"
        }
    }

    var label: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .shallowWork: return "Shallow Work"
        case .activeMeeting: return "Active Meeting"
        case .passiveMeeting: return "Passive Meeting"
        }
    }

    var defaultColorHex: String {
        switch self {
        case .deepWork: return "#F2AB0D"
        case .shallowWork: return "#0690A8"
        case .activeMeeting: return "#D6281F"
        case .passiveMeeting: return "#5C3885"
        }
    }

    var symbol: String {
        switch self {
        case .deepWork: return "sparkles"
        case .shallowWork: return "square.stack.3d.up"
        case .activeMeeting: return "person.2"
        case .passiveMeeting: return "headphones"
        }
    }

    var shortLabel: String {
        switch self {
        case .deepWork: return "Deep work"
        case .shallowWork: return "Admin"
        case .activeMeeting: return "Meeting"
        case .passiveMeeting: return "Listening"
        }
    }

    var explanation: String {
        switch self {
        case .deepWork: return "Uninterrupted work that needs your full attention."
        case .shallowWork: return "Email, planning and tasks you can pick up and put down."
        case .activeMeeting: return "A conversation where you actively contribute."
        case .passiveMeeting: return "A meeting or session where you mostly listen."
        }
    }
}

struct UIEntry: Identifiable, Equatable {
    let id: UUID
    var projectCode: String
    var mode: UIWorkMode
    var startDate: Date
    var endDate: Date
    var focusScore: Int?

    var duration: TimeInterval { max(0, endDate.timeIntervalSince(startDate)) }
}

struct UIActiveTimer: Equatable {
    var projectCode: String
    var mode: UIWorkMode
    var startedAt: Date
}

struct EntryDraft: Identifiable {
    let id = UUID()
    var editingID: UUID?
    var projectCode = ""
    var mode: UIWorkMode = .deepWork
    var startDate = Date()
    var endDate = Date().addingTimeInterval(3600)
    var focusScore: Int?

    init() {}

    init(entry: UIEntry) {
        editingID = entry.id
        projectCode = entry.projectCode
        mode = entry.mode
        startDate = entry.startDate
        endDate = entry.endDate
        focusScore = entry.focusScore
    }
}

struct ModeTotal: Identifiable {
    let mode: UIWorkMode
    let duration: TimeInterval
    var id: String { mode.id }
}

struct ProjectTotal: Identifiable {
    let projectCode: String
    let duration: TimeInterval
    var id: String { projectCode }
}

struct DailyModeTotal: Identifiable {
    let day: Date
    let mode: UIWorkMode
    let duration: TimeInterval
    var id: String { "\(day.timeIntervalSinceReferenceDate)-\(mode.rawValue)" }
}

struct WeeklyModeTotal: Identifiable {
    let weekStart: Date
    let mode: UIWorkMode
    let duration: TimeInterval
    var id: String { "\(weekStart.timeIntervalSinceReferenceDate)-\(mode.rawValue)" }
}

struct WeeklyFocusPoint: Identifiable {
    let weekStart: Date
    let score: Double?
    var id: Date { weekStart }
}

extension String {
    var projectCode: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var menuBarProjectName: String {
        let singleLine = split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return singleLine.count > 18 ? String(singleLine.prefix(17)) + "…" : singleLine
    }
}

/// Only the small clock labels observe this object, never the analytics workspace.
/// Wall-clock time remains accurate while no UI is ticking or the Mac is asleep.
@MainActor
final class ElapsedClock: ObservableObject {
    @Published private(set) var elapsed: TimeInterval = 0
    private var startedAt: Date?
    private var timer: Timer?
    var isTicking: Bool { timer != nil }
    var currentElapsed: TimeInterval { startedAt.map { max(0, Date().timeIntervalSince($0)) } ?? 0 }

    func configure(startedAt: Date?, visible: Bool) {
        self.startedAt = startedAt
        refresh()
        guard startedAt != nil && visible else {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func refresh() {
        let next = currentElapsed
        if elapsed != next { elapsed = next }
    }

    deinit { timer?.invalidate() }
}

extension Calendar {
    static var mondayFirst: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func monday(containing date: Date) -> Date {
        let start = startOfDay(for: date)
        let weekday = component(.weekday, from: start)
        let offset = (weekday + 5) % 7
        return self.date(byAdding: .day, value: -offset, to: start) ?? start
    }
}
