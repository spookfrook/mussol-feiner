import Charts
import SwiftUI

struct PeriodNavigator: View {
    let title: String
    let subtitle: String
    let previous: () -> Void
    let next: () -> Void
    let returnToCurrent: () -> Void
    var nextDisabled = false

    var body: some View {
        HStack(spacing: 12) {
            Button(action: previous) {
                Image(systemName: "chevron.left")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(MussolTheme.sectionTitle)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(MussolTheme.mutedInk)
            }
            Spacer()
            Button("Current", action: returnToCurrent)
                .buttonStyle(.bordered)
                .controlSize(.small)
            Button(action: next) {
                Image(systemName: "chevron.right")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .disabled(nextDisabled)
        }
    }
}

struct SummaryMetric: View {
    let label: String
    let value: String
    var detail: String?
    var accent = MussolTheme.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(accent).frame(width: 5, height: 5)
                Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(MussolTheme.mutedInk)
            }
            Text(value)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
            if let detail {
                Text(detail).lineLimit(1)
                    .font(.system(size: 11)).foregroundStyle(MussolTheme.mutedInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(MussolTheme.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct WorkModeBreakdown: View {
    let totals: [ModeTotal]
    let color: (UIWorkMode) -> Color
    private var total: TimeInterval { totals.reduce(0) { $0 + $1.duration } }
    var body: some View {
        InkCard {
            VStack(alignment: .leading, spacing: 16) {
                BlockLabel(text: "How you worked")
                ForEach(totals) { item in
                    VStack(spacing: 7) {
                        HStack {
                            WorkModeDot(color: color(item.mode), size: 7)
                            Text(item.mode.shortLabel).font(.system(size: 12))
                            Spacer()
                            Text(formatHours(item.duration)).font(.system(size: 12, weight: .medium)).monospacedDigit()
                        }
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.04))
                                Capsule().fill(color(item.mode))
                                    .frame(width: total > 0 ? geometry.size.width * item.duration / total : 0)
                            }
                        }.frame(height: 5)
                    }
                    .modifier(WeeklyRowInspection(id: .mode(item.mode), title: item.mode.label, duration: item.duration, total: total))
                }
            }
        }
        .modifier(WeeklyInspectionPanel())
    }
}

struct ProjectBreakdown: View {
    let totals: [ProjectTotal]

    var body: some View {
        let visible = totals.prefix(totals.count > 8 ? 7 : 8)
        let remaining = totals.dropFirst(visible.count)
        let groupedDuration = remaining.reduce(0) { $0 + $1.duration }
        let total = totals.reduce(0) { $0 + $1.duration }
        let longest = max(visible.map(\.duration).max() ?? 0, groupedDuration, 1)
        return InkCard {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    BlockLabel(text: "Project breakdown")
                    Spacer()
                }
                if totals.isEmpty {
                    EmptyAnalyticsState(
                        icon: "square.stack.3d.up.slash",
                        title: "No projects yet",
                        message: "Sessions with the same project name appear together."
                    )
                    .frame(height: 120)
                } else {
                    VStack(spacing: 11) {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                            row(rank: index + 1, name: item.projectCode, duration: item.duration, longest: longest)
                                .modifier(WeeklyRowInspection(id: .project(item.projectCode), title: item.projectCode,
                                                              duration: item.duration, total: total))
                        }
                        if !remaining.isEmpty {
                            let title = "\(remaining.count) more projects"
                            let names = remaining.prefix(3).map(\.projectCode).joined(separator: ", ")
                            let detail = remaining.count > 3 ? "\(names) and \(remaining.count - 3) more" : names
                            row(rank: nil, name: title, duration: groupedDuration, longest: longest)
                                .modifier(WeeklyRowInspection(id: .remaining, title: title, duration: groupedDuration,
                                                              total: total, detail: detail))
                        }
                    }
                }
            }
        }
        .modifier(WeeklyInspectionPanel())
    }

    private func row(rank: Int?, name: String, duration: TimeInterval, longest: TimeInterval) -> some View {
        HStack(spacing: 10) {
            Text(rank.map(String.init) ?? "…")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(MussolTheme.mutedInk)
                .frame(width: 14)
            Text(name).font(.system(size: 12, weight: .medium))
                .lineLimit(1).frame(maxWidth: 116, alignment: .leading)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle().fill(MussolTheme.ink.opacity(0.08))
                    Rectangle().fill(rank == 1 ? MussolTheme.buttonFill : MussolTheme.ink.opacity(0.72))
                        .frame(width: geometry.size.width * duration / longest)
                }
            }.frame(height: 10)
            Text(formatHours(duration)).font(.system(size: 10, weight: .bold, design: .monospaced))
                .frame(width: 46, alignment: .trailing)
        }
    }
}

private struct WeeklyRowInspection: ViewModifier {
    let id: WeeklyInspectionAnchor.ID
    let title: String
    let duration: TimeInterval
    let total: TimeInterval
    var detail: String? = nil

    private var summary: String {
        guard total > 0 else { return "No time tracked this week" }
        let share = duration / total
        let percent = share > 0 && share < 0.001 ? "<0.1%" : share.formatted(.percent.precision(.fractionLength(0...1)))
        return "\(duration == 0 ? "0s" : inspectionDuration(duration)) · \(percent) of \(inspectionDuration(total)) this week"
    }

    func body(content: Content) -> some View {
        content
            .anchorPreference(key: WeeklyInspectionAnchor.self, value: .bounds) { anchor in
                [id: .init(anchor: anchor, title: title, summary: summary, detail: detail)]
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: [title, summary, detail].compactMap { $0 }.joined(separator: ". ")))
    }
}

private enum WeeklyInspectionAnchor: PreferenceKey {
    enum ID: Hashable { case mode(UIWorkMode), project(String), remaining }
    struct Readout {
        let anchor: Anchor<CGRect>
        let title: String
        let summary: String
        let detail: String?
    }
    static let defaultValue: [ID: Readout] = [:]
    static func reduce(value: inout [ID: Readout], nextValue: () -> [ID: Readout]) {
        value.merge(nextValue()) { _, latest in latest }
    }
}

private struct WeeklyInspectionPanel: ViewModifier {
    @State private var hovered: WeeklyInspectionAnchor.ID?

    func body(content: Content) -> some View {
        content.overlayPreferenceValue(WeeklyInspectionAnchor.self) { rows in
            GeometryReader { geometry in
                ZStack {
                    Color.clear.contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let point):
                                let hit = rows.first { geometry[$0.value.anchor].contains(point) }?.key
                                if hovered != hit { hovered = hit }
                            case .ended: hovered = nil
                            }
                        }
                    if let hovered, let readout = rows[hovered] {
                        BarInspectionCallout(anchor: geometry[readout.anchor], size: geometry.size) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: readout.title).font(.system(size: 12, weight: .semibold))
                                Text(verbatim: readout.summary).font(.system(size: 11)).monospacedDigit()
                                if let detail = readout.detail {
                                    Text(verbatim: detail).font(.system(size: 11)).foregroundStyle(MussolTheme.mutedInk)
                                }
                            }
                        }
                    }
                }.accessibilityHidden(true)
            }
        }
    }
}

struct EntryRow: View {
    let entry: UIEntry
    let color: Color
    let clippingInterval: DateInterval
    let edit: () -> Void
    let delete: () -> Void

    private var displayedStart: Date {
        max(entry.startDate, clippingInterval.start)
    }

    private var displayedEnd: Date {
        min(entry.endDate, clippingInterval.end)
    }

    private var displayedDuration: TimeInterval {
        max(0, displayedEnd.timeIntervalSince(displayedStart))
    }

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(color)
                .frame(width: 7)
            Text(entry.projectCode)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1).help(entry.projectCode)
                .frame(width: 130, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.mode.label)
                    .font(.system(size: 11, weight: .semibold))
                Text("\(formatEnglishDate(displayedStart, "HH:mm")) to \(formatEnglishDate(displayedEnd, "HH:mm"))")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(MussolTheme.mutedInk)
            }
            Spacer()
            if let score = entry.focusScore {
                FocusScorePips(score: score, color: color)
                    .help("Focus Score: \(score) of 5")
            }
            Text(formatClock(displayedDuration))
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .frame(width: 68, alignment: .trailing)
            Menu {
                Button("Edit", action: edit)
                Button("Delete", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 24, height: 24)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .frame(minHeight: 48)
        .padding(.trailing, 8)
        .background(MussolTheme.paperLight)
        .overlay(Rectangle().stroke(MussolTheme.rule, lineWidth: 1))
    }
}

struct FocusScorePips: View {
    let score: Int
    var color = MussolTheme.buttonFill

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { index in
                Rectangle()
                    .fill(index <= score ? color : MussolTheme.ink.opacity(0.12))
                    .frame(width: 4, height: 11)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus Score \(score) out of 5")
    }
}

private struct StackSlice: Identifiable {
    struct ID: Hashable {
        let date: Date
        let mode: UIWorkMode
    }
    let id: ID
    let duration: TimeInterval
    let baseline: TimeInterval

    var date: Date { id.date }
    var mode: UIWorkMode { id.mode }
    var bottom: Double { baseline / 3600 }
    var top: Double { (baseline + duration) / 3600 }
}


private struct ModeStackChart: View {
    let slices: [StackSlice]
    let dates: [Date]
    let isWeekly: Bool
    let color: (UIWorkMode) -> Color
    @State private var hovered: StackSlice.ID?

    init<T>(_ totals: [T], date: KeyPath<T, Date>, mode: KeyPath<T, UIWorkMode>, duration: KeyPath<T, TimeInterval>,
            isWeekly: Bool, color: @escaping (UIWorkMode) -> Color) {
        self.isWeekly = isWeekly
        self.color = color
        let periods = Dictionary(grouping: totals) { $0[keyPath: date] }
        dates = periods.keys.sorted()
        slices = dates.flatMap { day -> [StackSlice] in
            let rows = Dictionary(grouping: periods[day] ?? []) { $0[keyPath: mode] }
            var baseline: TimeInterval = 0
            return UIWorkMode.allCases.compactMap { workMode in
                guard let values = rows[workMode] else { return nil }
                let seconds = values.map { $0[keyPath: duration] }.filter { $0.isFinite && $0 > 0 }.reduce(0, +)
                defer { baseline += seconds }
                return StackSlice(id: .init(date: day, mode: workMode), duration: seconds, baseline: baseline)
            }
        }
    }

    private func dayLength(_ day: Date) -> TimeInterval {
        Calendar.mondayFirst.dateInterval(of: .day, for: day)?.duration ?? 86400
    }

    private func dayEdge(_ day: Date, _ fraction: Double) -> Date {
        day.addingTimeInterval(dayLength(day) * fraction)
    }

    private var domain: ClosedRange<Date> {
        let first = dates.first ?? Date()
        let last = dates.last ?? first
        guard isWeekly else { return first...dayEdge(last, 1) }
        let start = Calendar.mondayFirst.date(byAdding: .day, value: -4, to: first) ?? first
        let end = Calendar.mondayFirst.date(byAdding: .day, value: 4, to: last) ?? last
        return start...max(end, start.addingTimeInterval(86400))
    }

    private let weeklyWidth: CGFloat = 24
    // The date bounds or fixed point width below define both the rendered mark and its mouse target.
    private let dayLeft = 0.10
    private let dayRight = 0.90

    @ChartContentBuilder private func mark(_ slice: StackSlice) -> some ChartContent {
        if isWeekly {
            BarMark(x: .value("Week", slice.date), yStart: .value("Hours", slice.bottom),
                    yEnd: .value("Hours", slice.top), width: .fixed(weeklyWidth))
        } else {
            RectangleMark(xStart: .value("Day", dayEdge(slice.date, dayLeft)), xEnd: .value("Day", dayEdge(slice.date, dayRight)),
                          yStart: .value("Hours", slice.bottom), yEnd: .value("Hours", slice.top))
        }
    }

    private func bounds(of slice: StackSlice, proxy: ChartProxy, in plot: CGRect) -> CGRect? {
        guard slice.duration > 0, let top = proxy.position(forY: slice.top), let bottom = proxy.position(forY: slice.bottom) else { return nil }
        let left: CGFloat, right: CGFloat
        if isWeekly {
            guard let center = proxy.position(forX: slice.date) else { return nil }
            left = center - weeklyWidth / 2
            right = center + weeklyWidth / 2
        } else {
            guard let x1 = proxy.position(forX: dayEdge(slice.date, dayLeft)),
                  let x2 = proxy.position(forX: dayEdge(slice.date, dayRight)) else { return nil }
            left = min(x1, x2)
            right = max(x1, x2)
        }
        return CGRect(x: plot.minX + left, y: plot.minY + min(top, bottom), width: right - left, height: abs(bottom - top)).intersection(plot)
    }

    var body: some View {
        Chart(slices) { slice in
            mark(slice).foregroundStyle(color(slice.mode))
                .accessibilityLabel("\(formatEnglishDate(slice.date, "EEEE, MMMM d")), \(slice.mode.label)")
                .accessibilityValue(inspectionDuration(slice.duration))
        }
        .chartXScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: isWeekly ? dates : dates.map { dayEdge($0, 0.5) }) { value in
                AxisGridLine().foregroundStyle(.clear)
                AxisValueLabel(centered: false) {
                    if let date = value.as(Date.self) { Text(formatEnglishDate(date, isWeekly ? "MMM d" : "EEEEE")) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine().foregroundStyle(MussolTheme.ink.opacity(0.10))
                AxisValueLabel { if let hours = value.as(Double.self) { Text(formatHours(hours * 3600)) } }
            }
        }
        .chartPlotStyle { plot in plot.background(isWeekly ? Color.clear : MussolTheme.ink.opacity(0.025)) }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                let plot = geometry[proxy.plotAreaFrame]
                let marks = slices.compactMap { slice in bounds(of: slice, proxy: proxy, in: plot).map { (slice: slice, bounds: $0) } }
                ZStack(alignment: .topLeading) {
                    Color.clear.contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let point):
                                let hit = marks.first { $0.bounds.contains(point) }?.slice.id
                                if hovered != hit { hovered = hit }
                            case .ended:
                                hovered = nil
                            }
                        }
                    if let hit = marks.first(where: { $0.slice.id == hovered }) {
                        Rectangle().strokeBorder(MussolTheme.ink.opacity(0.80), lineWidth: 1.5)
                            .frame(width: hit.bounds.width, height: hit.bounds.height)
                            .position(x: hit.bounds.midX, y: hit.bounds.midY)
                            .allowsHitTesting(false)
                        BarInspectionCallout(anchor: hit.bounds, size: geometry.size) {
                            readout(hovered: hit.slice, slices: slices.filter { $0.date == hit.slice.date && $0.duration > 0 })
                        }
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .onChange(of: dates) { _ in hovered = nil }
    }

    private func readout(hovered: StackSlice, slices: [StackSlice]) -> some View {
        let date = formatEnglishDate(hovered.date, isWeekly ? "MMM d, yyyy" : "EEE, MMM d, yyyy")
        let total = slices.reduce(0) { $0 + $1.duration }
        return VStack(alignment: .leading, spacing: 6) {
            Text(isWeekly ? "Week of " + date : date)
                .font(.system(size: 12, weight: .bold, design: .rounded))
            ForEach(UIWorkMode.allCases) { mode in
                if let slice = slices.first(where: { $0.mode == mode }) {
                    HStack(spacing: 7) {
                        WorkModeDot(color: color(mode), size: 7)
                        Text(mode.shortLabel)
                        Spacer(minLength: 10)
                        Text(inspectionDuration(slice.duration)).monospacedDigit()
                    }
                    .font(.system(size: 11, weight: mode == hovered.mode ? .bold : .regular))
                }
            }
            Divider()
            HStack {
                Text("Total")
                Spacer(minLength: 10)
                Text(inspectionDuration(total)).monospacedDigit()
            }.font(.system(size: 11, weight: .semibold))
        }
        .frame(minWidth: 144, alignment: .leading)
    }
}

struct DailyStackedBarChart: View {
    let totals: [DailyModeTotal]
    let color: (UIWorkMode) -> Color

    var body: some View {
        ModeStackChart(totals, date: \.day, mode: \.mode, duration: \.duration, isWeekly: false, color: color)
    }
}

struct WeeklyStackedBarChart: View {
    let totals: [WeeklyModeTotal]
    let color: (UIWorkMode) -> Color

    private var weekStarts: [Date] {
        Array(Set(totals.map(\.weekStart))).sorted()
    }

    var body: some View {
        ModeStackChart(totals, date: \.weekStart, mode: \.mode, duration: \.duration, isWeekly: true, color: color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilitySummaryText)
    }

    private func accessibilitySummary(for weekStart: Date) -> String {
        let values = UIWorkMode.allCases.map { mode -> String in
            let duration = totals.first {
                $0.weekStart == weekStart && $0.mode == mode
            }?.duration ?? 0
            return "\(mode.label) \(inspectionDuration(duration))"
        }
        let total = totals
            .filter { $0.weekStart == weekStart }
            .reduce(0) { $0 + $1.duration }
        return "Week of \(formatEnglishDate(weekStart, "MMMM d, yyyy")): \(values.joined(separator: ", ")). Total \(inspectionDuration(total))."
    }

    private var accessibilitySummaryText: String {
        (["Time by work mode across eight Monday-starting weeks."]
            + weekStarts.map(accessibilitySummary(for:)))
            .joined(separator: " ")
    }
}

struct FocusTrendChart: View {
    let points: [WeeklyFocusPoint]

    var body: some View {
        let scored = points.compactMap { point -> ScoredFocusPoint? in
            guard let score = point.score else { return nil }
            return ScoredFocusPoint(weekStart: point.weekStart, score: score)
        }
        let weekStarts = points.map(\.weekStart).sorted()
        let firstWeek = weekStarts.first ?? Date()
        let lastWeek = weekStarts.last ?? firstWeek
        let domainStart = Calendar.mondayFirst.date(byAdding: .day, value: -4, to: firstWeek) ?? firstWeek
        let paddedEnd = Calendar.mondayFirst.date(byAdding: .day, value: 4, to: lastWeek) ?? lastWeek
        let domainEnd = max(paddedEnd, domainStart.addingTimeInterval(86400))
        ZStack {
            Chart(scored) { point in
                LineMark(
                    x: .value("Week", point.weekStart),
                    y: .value("Focus Score", point.score)
                )
                .foregroundStyle(MussolTheme.ink)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
                PointMark(
                    x: .value("Week", point.weekStart),
                    y: .value("Focus Score", point.score)
                )
                .foregroundStyle(MussolTheme.buttonFill)
                .symbolSize(48)
            }
            .chartXScale(domain: domainStart...domainEnd)
            .chartYScale(domain: 1...5)
            .chartYAxis {
                AxisMarks(position: .leading, values: [1, 2, 3, 4, 5])
            }
            .chartXAxis {
                AxisMarks(values: weekStarts) { value in
                    AxisGridLine().foregroundStyle(.clear)
                    AxisValueLabel {
                        if let weekStart = value.as(Date.self) {
                            Text(formatEnglishDate(weekStart, "MMM d"))
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(focusAccessibilitySummaryText)
    }

    private func focusAccessibilitySummary(_ point: WeeklyFocusPoint) -> String {
        let score = point.score.map { String(format: "%.1f out of 5", $0) } ?? "not scored"
        return "Week of \(formatEnglishDate(point.weekStart, "MMMM d, yyyy")): Focus Score \(score)."
    }

    private var focusAccessibilitySummaryText: String {
        (["Duration-weighted Focus Score across eight Monday-starting weeks."]
            + points.sorted(by: { $0.weekStart < $1.weekStart }).map(focusAccessibilitySummary))
            .joined(separator: " ")
    }
}

private struct ScoredFocusPoint: Identifiable {
    let weekStart: Date
    let score: Double
    var id: Date { weekStart }
}

struct EmptyAnalyticsState: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(MussolTheme.mutedInk)
            Text(title)
                .font(MussolTheme.sectionTitle)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(MussolTheme.mutedInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
