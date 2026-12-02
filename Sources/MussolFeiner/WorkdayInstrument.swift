import SwiftUI

struct WorkdayInstrument: View {
    let map: WorkdayMap
    let color: (UIWorkMode) -> Color
    @Binding var mode: UIWorkMode?
    let edit: (UIEntry) -> Void
    let addGap: (DateInterval) -> Void
    @State private var selected: WorkdayMap.Key?
    @State private var hovered: WorkdayMap.Key?
    @State private var fullDay = false
    @State private var showGaps = false

    private var range: DateInterval { fullDay ? map.day : map.activity }
    private var choice: WorkdayMap.Segment? {
        let visible = map.segments.filter { mode == nil || $0.mode == mode }
        return visible.first { $0.id == selected } ?? visible.last
    }
    private let gutter: CGFloat = 93
    private let instrumentInk = Color(red: 0.96, green: 0.96, blue: 1)
    private let dialInk = Color(red: 0.76, green: 0.77, blue: 0.88)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Session map").font(.system(size: 13, weight: .semibold)).foregroundStyle(dialInk)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(duration(map.logged)).font(.system(size: 36, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text("logged").font(.system(size: 13, weight: .medium)).foregroundStyle(dialInk)
                        }.accessibilityElement(children: .combine)
                    }
                    Spacer()
                    HStack(spacing: 2) {
                        scaleButton("Activity", expanded: false)
                        scaleButton("Full day", expanded: true)
                    }.padding(3).background(.white.opacity(0.08), in: Capsule())
                }
                VStack(spacing: 3) {
                    HStack(spacing: 0) {
                        Color.clear.frame(width: gutter, height: 17)
                        GeometryReader { proxy in
                            let width = proxy.size.width
                            ForEach(WorkdayMap.ticks(in: range), id: \.self) { tick in
                                let x = width * WorkdayMap.position(tick, in: range)
                                Text(tick == map.day.end ? "24:00" : formatEnglishDate(tick, "HH:mm"))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(dialInk).fixedSize()
                                    .position(x: min(max(18, x), width - 18), y: 8)
                            }
                        }.frame(height: 17)
                    }
                    ForEach(UIWorkMode.allCases) { item in track(item) }
                }
            }.padding(16)
            Rectangle().fill(.white.opacity(0.14)).frame(height: 0.5)
            HStack(spacing: 12) {
                if let chosen = choice {
                    WorkModeDot(color: color(chosen.mode), size: 9)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(chosen.project).font(.system(size: 14, weight: .semibold))
                            .lineLimit(1).truncationMode(.middle).help(chosen.project)
                        Text("\(clockRange(chosen.interval)) · \(duration(chosen.interval.duration))\(chosen.id == .running ? " · Running" : "")")
                            .font(.system(size: 11)).monospacedDigit().foregroundStyle(dialInk)
                    }
                    if let entry = chosen.entry {
                        Button { edit(entry) } label: { Image(systemName: "pencil").padding(6) }
                            .buttonStyle(.plain).help("Edit selected session").accessibilityLabel("Edit selected session")
                    }
                } else {
                    Text(mode == nil ? "No time logged" : "No sessions in this mode")
                        .font(.callout).foregroundStyle(dialInk)
                }
                Spacer(minLength: 3)
                if !map.gaps.isEmpty {
                    Button { showGaps = true } label: {
                        Label("Log a gap (\(map.gaps.count))", systemImage: "plus.circle")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(instrumentInk)
                            .padding(.horizontal, 9).padding(.vertical, 6)
                            .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain).accessibilityLabel("Log a gap between recorded sessions")
                        .popover(isPresented: $showGaps) {
                            VStack(alignment: .leading, spacing: 10) {
                                BlockLabel(text: "Untracked intervals")
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 2) {
                                        ForEach(map.gaps, id: \.start) { gap in
                                            Button {
                                                showGaps = false
                                                DispatchQueue.main.async { addGap(gap) }
                                            } label: {
                                                HStack {
                                                    Text(clockRange(gap)).monospacedDigit()
                                                    Spacer()
                                                    Text(duration(gap.duration)).foregroundStyle(MussolTheme.mutedInk)
                                                    Image(systemName: "plus.circle").foregroundStyle(MussolTheme.accent)
                                                }.font(.system(size: 13)).padding(.vertical, 6).contentShape(Rectangle())
                                            }.buttonStyle(.plain)
                                                .accessibilityLabel("Add time from " + clockRange(gap))
                                        }
                                    }
                                }.frame(height: min(220, CGFloat(map.gaps.count) * 31))
                            }.padding(14).frame(width: 258).foregroundStyle(MussolTheme.ink)
                        }
                }
            }.padding(.horizontal, 16).frame(minHeight: 54)
        }
        .foregroundStyle(instrumentInk)
        .background(MussolTheme.instrument,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlayPreferenceValue(SessionBarAnchor.self) { anchor in
            if let anchor, let hovered, let span = map.segments.first(where: { $0.id == hovered }) {
                GeometryReader { proxy in
                    BarInspectionCallout(anchor: proxy[anchor], size: proxy.size) {
                        sessionDetails(span)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .onChange(of: map.day.start) { _ in
            selected = nil
            mode = nil
            hovered = nil
        }
        .onChange(of: fullDay) { _ in hovered = nil }
        .onDisappear { hovered = nil }
    }

    private func scaleButton(_ label: String, expanded: Bool) -> some View {
        Button { fullDay = expanded } label: {
            Text(label).font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(fullDay == expanded ? Color.white.opacity(0.19) : .clear, in: Capsule())
        }.buttonStyle(.plain).foregroundStyle(fullDay == expanded ? instrumentInk : dialInk)
            .accessibilityLabel(expanded ? "Show full day" : "Zoom to activity")
            .accessibilityAddTraits(fullDay == expanded ? .isSelected : [])
    }

    private func track(_ item: UIWorkMode) -> some View {
        let barColor = color(item)
        let barInk = MussolTheme.text(on: barColor)
        let spans = map.segments.filter { $0.mode == item }
        let lanes = max(1, map.laneCounts[item] ?? 1)
        let selectedID = choice?.id
        let selectedMode = mode == item
        return HStack(spacing: 0) {
            Button {
                mode = selectedMode ? nil : item
                selected = nil
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: item.symbol).frame(width: 15)
                    Text(item.shortLabel)
                }.font(.system(size: 11, weight: selectedMode ? .bold : .medium))
                    .frame(width: gutter, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .foregroundStyle(selectedMode || mode == nil ? instrumentInk : dialInk)
                .help("Filter by \(item.label)").accessibilityLabel("Filter by \(item.label)")
                .accessibilityAddTraits(selectedMode ? .isSelected : [])
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.07))
                    ForEach(WorkdayMap.ticks(in: range), id: \.self) { tick in
                        Rectangle().fill(.white.opacity(0.16)).frame(width: 0.6)
                            .offset(x: min(width - 1, width * WorkdayMap.position(tick, in: range)))
                            .allowsHitTesting(false)
                    }
                    ForEach(spans) { span in
                        let x = min(width - 3, width * WorkdayMap.position(span.interval.start, in: range))
                        let end = width * WorkdayMap.position(span.interval.end, in: range)
                        let w = min(width - x, max(3, end - x))
                        let labelWidth = (span.project as NSString).size(withAttributes: [
                            .font: NSFont.systemFont(ofSize: 10, weight: .semibold)
                        ]).width + 12
                        let label = "\(span.project), \(item.label), \(inspectionTime(span.interval))"
                        let highlighted = selectedID == span.id || hovered == span.id
                        Button {
                            selected = span.id
                            if mode != nil { mode = item }
                        } label: {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(barColor)
                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(
                                    highlighted ? .white : .white.opacity(0.28),
                                    lineWidth: highlighted ? 1.75 : 0.5))
                                .overlay(alignment: .leading) {
                                    if w >= labelWidth {
                                        Text(span.project).lineLimit(1).truncationMode(.tail)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(barInk).padding(.horizontal, 5)
                                    }
                                }
                        }.buttonStyle(.plain).frame(width: w, height: 17)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                if inside { hovered = span.id }
                                else if hovered == span.id { hovered = nil }
                            }
                            .anchorPreference(key: SessionBarAnchor.self, value: .bounds) {
                                hovered == span.id ? $0 : nil
                            }
                            .offset(x: x, y: CGFloat(span.lane) * 20 + 2)
                            .opacity(mode == nil || selectedMode || hovered == span.id ? 1 : 0.38)
                            .accessibilityLabel(([label] + detailNotes(for: span)).joined(separator: ", "))
                            .accessibilityAddTraits(selectedID == span.id ? .isSelected : [])
                    }
                }
            }.frame(height: CGFloat(lanes * 20 + 1))
        }
    }

    private func sessionDetails(_ span: WorkdayMap.Segment) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: span.project)
                .font(.system(size: 13, weight: .semibold)).lineLimit(3)
            HStack(spacing: 5) {
                WorkModeDot(color: color(span.mode), size: 7)
                Text(span.mode.label)
            }
            .font(.system(size: 11, weight: .medium))
            if span.id == .running && map.day.contains(Date()) {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let end = min(map.day.end, max(span.interval.start, tick.date))
                    Text(inspectionTime(DateInterval(start: span.interval.start, end: end)))
                }
                .font(.system(size: 11)).monospacedDigit()
            } else {
                Text(inspectionTime(span.interval)).font(.system(size: 11)).monospacedDigit()
            }
            let notes = detailNotes(for: span)
            if !notes.isEmpty {
                Text(notes.joined(separator: " · "))
                    .font(.system(size: 11)).foregroundStyle(MussolTheme.mutedInk)
            }
        }
        .accessibilityIdentifier("session-hover-detail")
    }

    private func detailNotes(for span: WorkdayMap.Segment) -> [String] {
        guard let entry = span.entry else { return ["Running"] }
        var notes: [String] = []
        if entry.startDate < map.day.start || entry.endDate > map.day.end {
            notes.append("\(inspectionDuration(entry.duration)) across days")
        }
        if let score = entry.focusScore { notes.append("Focus \(score)/5") }
        return notes
    }

    private func duration(_ seconds: TimeInterval) -> String {
        if seconds > 0 && seconds < 60 { return "\(max(1, Int(seconds)))s" }
        return formatHours(seconds)
    }
    private func inspectionTime(_ span: DateInterval) -> String {
        "\(clockRange(span, includingSeconds: span.duration < 60)) · \(inspectionDuration(span.duration))"
    }
    private func clockRange(_ span: DateInterval, includingSeconds: Bool = false) -> String {
        let format = includingSeconds ? "HH:mm:ss" : "HH:mm"
        let end = span.end == map.day.end ? "24:00" : formatEnglishDate(span.end, format)
        return "\(formatEnglishDate(span.start, format)) to \(end)"
    }
}

private struct SessionBarAnchor: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}
