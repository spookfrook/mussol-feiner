import Foundation

/// A day is measured against its calendar boundaries, including 23- and 25-hour days.
struct WorkdayMap {
    enum Key: Hashable { case entry(UUID), running }

    struct Segment: Identifiable {
        let id: Key
        let project: String
        let mode: UIWorkMode
        let interval: DateInterval
        let entry: UIEntry?
        var lane = 0
    }

    let day: DateInterval
    let segments: [Segment]
    let gaps: [DateInterval]
    let activity: DateInterval
    let laneCounts: [UIWorkMode: Int]
    var logged: TimeInterval { segments.reduce(0) { $0 + $1.interval.duration } }

    init(day: DateInterval, entries: [UIEntry], active: UIActiveTimer?, now: Date = Date(), calendar: Calendar = .current) {
        self.day = day
        func clipped(_ start: Date, _ end: Date) -> DateInterval? {
            let a = max(day.start, start), b = min(day.end, end)
            return b > a ? DateInterval(start: a, end: b) : nil
        }
        var items = entries.compactMap { entry -> Segment? in
            guard let span = clipped(entry.startDate, entry.endDate) else { return nil }
            return Segment(id: .entry(entry.id), project: entry.projectCode, mode: entry.mode, interval: span, entry: entry)
        }
        if let active, let span = clipped(active.startedAt, now) {
            items.append(Segment(id: .running, project: active.projectCode, mode: active.mode, interval: span, entry: nil))
        }
        items.sort {
            if $0.interval.start != $1.interval.start { return $0.interval.start < $1.interval.start }
            if $0.interval.end != $1.interval.end { return $0.interval.end > $1.interval.end }
            return ($0.entry?.id.uuidString ?? "") < ($1.entry?.id.uuidString ?? "")
        }
        var laneEnds: [UIWorkMode: [Date]] = [:]
        var gaps: [DateInterval] = []
        var coveredUntil: Date?
        for index in items.indices {
            let item = items[index]
            var ends = laneEnds[item.mode] ?? []
            let lane = ends.firstIndex(where: { $0 <= item.interval.start }) ?? ends.count
            if lane < ends.count { ends[lane] = item.interval.end } else { ends.append(item.interval.end) }
            items[index].lane = lane
            laneEnds[item.mode] = ends
            if let previous = coveredUntil, previous < item.interval.start {
                gaps.append(DateInterval(start: previous, end: item.interval.start))
            }
            coveredUntil = max(coveredUntil ?? item.interval.end, item.interval.end)
        }
        self.segments = items
        self.gaps = gaps
        self.laneCounts = laneEnds.mapValues(\.count)
        if let start = items.first?.interval.start, let end = coveredUntil {
            let firstHour = calendar.dateInterval(of: .hour, for: start)?.start ?? start
            // An end exactly on the hour already has a natural tick.
            let lastHour = calendar.dateInterval(of: .hour, for: end.addingTimeInterval(-0.001))?.end ?? end
            self.activity = DateInterval(start: max(day.start, firstHour), end: min(day.end, lastHour))
        } else {
            self.activity = day
        }
    }

    static func position(_ date: Date, in range: DateInterval) -> Double {
        guard range.duration > 0 else { return 0 }
        return min(1, max(0, date.timeIntervalSince(range.start) / range.duration))
    }

    static func ticks(in range: DateInterval) -> [Date] {
        let hours = range.duration / 3600
        let step = hours <= 6 ? 1.0 : (hours <= 14 ? 2.0 : 4.0)
        var ticks = [range.start]
        var next = range.start.addingTimeInterval(step * 3600)
        while next < range.end.addingTimeInterval(-step * 1800) {
            ticks.append(next)
            next = next.addingTimeInterval(step * 3600)
        }
        ticks.append(range.end)
        return ticks
    }
}
