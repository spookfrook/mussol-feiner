import SwiftUI

enum AnalyticsTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case week = "This week"
    case trends = "Insights"
    case history = "History"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .today: return "sun.max"
        case .week: return "calendar"
        case .trends: return "chart.xyaxis.line"
        case .history: return "clock.arrow.circlepath"
        }
    }
}

enum UIExportFormat: String, CaseIterable {
    case json = "JSON"
    case csv = "CSV"
    case markdown = "Markdown"
}

struct AnalyticsWindowView: View {
    @ObservedObject var model: TrackerViewModel
    let export: (UIExportFormat, DateInterval?) -> Void
    @State private var selectedTab: AnalyticsTab = .history
    @State private var selectedDay = Date()
    @State private var historyDay: Date
    @State private var selectedWeek = Calendar.mondayFirst.monday(containing: Date())
    @State private var entryDraft: EntryDraft?
    @State private var showSettings = false

    init(model: TrackerViewModel, export: @escaping (UIExportFormat, DateInterval?) -> Void) {
        self.model = model
        self.export = export
        _historyDay = State(initialValue: model.activeTimer == nil ? model.entries.first?.startDate ?? Date() : Date())
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                toolbar
                Group {
                    switch selectedTab {
                    case .today:
                        TodayWorkspace(model: model, selectedDay: $selectedDay,
                                       addEntry: { entryDraft = newDraft(on: selectedDay) },
                                       addGap: { entryDraft = gapDraft($0) },
                                       editEntry: { entryDraft = EntryDraft(entry: $0) })
                    case .week:
                        WeekAnalyticsView(model: model, selectedWeek: $selectedWeek,
                                          addEntry: { entryDraft = newDraft(on: selectedWeek) })
                    case .trends:
                        TrendsAnalyticsView(model: model)
                    case .history:
                        HistoryWorkspace(model: model, selectedDay: $historyDay, edit: { entryDraft = EntryDraft(entry: $0) },
                                         addGap: { entryDraft = gapDraft($0) })
                    }
                }
                if let deleted = model.lastDeletedEntry {
                    HStack {
                        Text("\(deleted.projectCode) entry deleted.").font(.callout)
                        Spacer()
                        Button("Undo") { model.undoDelete() }.buttonStyle(.borderless)
                    }.padding(12).background(MussolTheme.paperLight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MussolTheme.paper)
        }
        .foregroundStyle(MussolTheme.ink).tint(MussolTheme.accent)
        .environment(\.locale, Locale(identifier: "en_US"))
        .environment(\.calendar, Calendar.mondayFirst)
        .frame(minWidth: 980, idealWidth: 1100, minHeight: 680, idealHeight: 780)
        .sheet(item: $entryDraft) { EntryEditorView(model: model, draft: $0) }
        .sheet(isPresented: $showSettings) { SettingsView(model: model) }
        .alert("Could not save that change", isPresented: Binding(
            get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("OK") { model.alertMessage = nil }
        } message: { Text(model.alertMessage ?? "") }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                BrandMark(size: 43)
                VStack(alignment: .leading, spacing: -2) {
                    Text("Mussol")
                    Text("Feiner").foregroundStyle(MussolTheme.accent)
                }.font(.system(size: 20, weight: .bold, design: .rounded))
                    .accessibilityElement(children: .ignore).accessibilityLabel("Mussol Feiner")
            }.padding(.horizontal, 8).padding(.top, 6)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(AnalyticsTab.allCases.enumerated()), id: \.element.id) { index, tab in
                    let selected = selectedTab == tab
                    Button { selectedTab = tab } label: {
                        HStack(spacing: 9) {
                            Image(systemName: tab.symbol).frame(width: 19)
                            Text(tab.rawValue).fontWeight(selected ? .semibold : .regular)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(selected ? MussolTheme.selection : .clear,
                                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .foregroundStyle(selected ? MussolTheme.accent : MussolTheme.ink)
                        .font(.system(size: 14)).accessibilityAddTraits(selected ? .isSelected : [])
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                        .help("\(tab.rawValue) · ⌘\(index + 1)")
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("Tracked today").font(.system(size: 12, weight: .semibold)).foregroundStyle(MussolTheme.mutedInk)
                Text(formatHours(model.totalDuration(in: model.dayInterval(containing: Date()))))
                    .font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit()
            }.padding(.horizontal, 10)

            if !model.favoriteCodes.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    Label("Pinned projects", systemImage: "pin")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(MussolTheme.mutedInk)
                    ForEach(Array(model.favoriteCodes.prefix(4)), id: \.self) { project in
                        Button { model.resumeProject(project) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "play").font(.caption)
                                Text(project).lineLimit(1).truncationMode(.middle)
                            }.font(.system(size: 13))
                        }.buttonStyle(.plain).help("Continue " + project).accessibilityLabel("Continue " + project)
                    }
                }.padding(.horizontal, 10)
            }
            Spacer()
            if let active = model.activeTimer {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Running", systemImage: "record.circle").foregroundStyle(MussolTheme.running)
                        .font(.system(size: 12, weight: .semibold))
                    Text(active.projectCode).lineLimit(2).help(active.projectCode)
                        .font(.system(size: 14, weight: .medium))
                    LiveElapsedLabel(clock: model.clock).font(.system(size: 20, weight: .bold, design: .rounded))
                    Button("Stop timer") { model.stopTimer() }.buttonStyle(.borderless)
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(MussolTheme.runningFill, in: RoundedRectangle(cornerRadius: 12))
            }
            VStack(alignment: .leading, spacing: 9) {
                Button { showSettings = true } label: { Label("Preferences", systemImage: "slider.horizontal.3") }
                    .buttonStyle(.plain).foregroundStyle(MussolTheme.accent).font(.system(size: 13))
                Label("Private · on this Mac", systemImage: "lock")
                    .font(.system(size: 11)).foregroundStyle(MussolTheme.mutedInk)
            }.padding(.horizontal, 10)
        }
        .padding(.horizontal, 10).padding(.vertical, 18).frame(width: 194)
        .frame(maxHeight: .infinity)
        .background(MussolTheme.sidebar)
    }

    private var toolbar: some View {
        HStack(spacing: 9) {
            Text(selectedTab.rawValue).font(MussolTheme.pageTitle).accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                selectedTab = .today
                selectedDay = Date()
                DispatchQueue.main.async { model.requestProjectFieldFocus() }
            } label: { Label("New timer", systemImage: "play") }
                .buttonStyle(SecondaryInkButtonStyle()).keyboardShortcut("n", modifiers: .command)
            Button {
                let date: Date
                switch selectedTab {
                case .today: date = selectedDay
                case .history: date = historyDay
                case .week: date = selectedWeek
                case .trends: date = Date()
                }
                entryDraft = newDraft(on: date)
            } label: {
                Label("Add time", systemImage: "plus")
            }.buttonStyle(SecondaryInkButtonStyle())
            Menu {
                ForEach(UIExportFormat.allCases, id: \.rawValue) { format in
                    Button("\(format.rawValue) · current view") { export(format, currentInterval) }
                }
                Divider()
                ForEach(UIExportFormat.allCases, id: \.rawValue) { format in
                    Button("\(format.rawValue) · all time") { export(format, nil) }
                }
            } label: { Image(systemName: "square.and.arrow.up") }
                .menuStyle(.borderlessButton).fixedSize().help("Export time entries").accessibilityLabel("Export time entries")
        }.padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 8)
    }

    private var currentInterval: DateInterval? {
        switch selectedTab {
        case .today: return model.dayInterval(containing: selectedDay)
        case .week: return model.weekInterval(containing: selectedWeek)
        case .trends:
            let weeks = model.lastEightWeeks()
            return DateInterval(start: weeks.first?.start ?? Date(), end: weeks.last?.end ?? Date())
        case .history: return nil
        }
    }

    private func gapDraft(_ gap: DateInterval) -> EntryDraft {
        var draft = EntryDraft()
        draft.startDate = gap.start
        draft.endDate = gap.end
        draft.mode = model.inputMode
        return draft
    }

    private func newDraft(on date: Date) -> EntryDraft {
        var draft = EntryDraft()
        draft.projectCode = model.inputProject
        draft.mode = model.inputMode
        let end = Calendar.current.isDateInToday(date) ? Date() :
            (Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: date) ?? date)
        draft.startDate = end.addingTimeInterval(-3600)
        draft.endDate = end
        return draft
    }
}

private struct TodayWorkspace: View {
    @ObservedObject var model: TrackerViewModel
    @Binding var selectedDay: Date
    let addEntry: () -> Void
    let addGap: (DateInterval) -> Void
    let editEntry: (UIEntry) -> Void
    private var dayEntries: [UIEntry] { model.entries(on: selectedDay) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if isToday {
                    TimerComposer(model: model)
                    FocusReview(model: model)
                }
                HStack {
                    Text(formatEnglishDate(selectedDay, "EEEE, MMMM d"))
                        .font(MussolTheme.sectionTitle)
                    Spacer()
                    Button { move(-1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.borderless).help("Previous day").accessibilityLabel("Previous day")
                    Button("Today") { selectedDay = Date() }.buttonStyle(.borderless)
                    Button { move(1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.borderless).disabled(isToday).help("Next day").accessibilityLabel("Next day")
                }
                DayRecord(model: model, day: selectedDay, edit: editEntry, addGap: addGap)
                if dayEntries.isEmpty {
                    HStack {
                        Button("Add past time", action: addEntry).buttonStyle(SecondaryInkButtonStyle())
                        if let latest = model.entries.first, !Calendar.current.isDate(latest.startDate, inSameDayAs: selectedDay) {
                            Button("View last tracked day") { selectedDay = latest.startDate }.buttonStyle(.borderless)
                        }
                    }
                }
                if isToday && !model.recentProjects.isEmpty {
                    BlockLabel(text: "Resume a project")
                    RecentProjects(model: model)
                }
            }.padding(.horizontal, 28).padding(.vertical, 16)
        }
    }

    private func move(_ amount: Int) {
        selectedDay = Calendar.current.date(byAdding: .day, value: amount, to: selectedDay) ?? selectedDay
    }
}

private struct SessionRow: View {
    @ObservedObject var model: TrackerViewModel
    let entry: UIEntry
    var interval: DateInterval?
    let edit: () -> Void
    private var duration: TimeInterval {
        guard let interval else { return entry.duration }
        return max(0, min(entry.endDate, interval.end).timeIntervalSince(max(entry.startDate, interval.start)))
    }

    private var hours: String {
        let start = max(entry.startDate, interval?.start ?? entry.startDate)
        let end = min(entry.endDate, interval?.end ?? entry.endDate)
        let endLabel = end == interval?.end ? "24:00" : formatEnglishDate(end, "HH:mm")
        return "\(formatEnglishDate(start, "HH:mm")) to \(endLabel)"
    }
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.mode.symbol).font(.system(size: 15))
                .foregroundStyle(model.color(for: entry.mode)).frame(width: 32, height: 36)
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.projectCode).font(.system(size: 15, weight: .medium))
                        .lineLimit(1).help(entry.projectCode)
                    Text(entry.mode.label).font(.system(size: 12)).foregroundStyle(MussolTheme.mutedInk)
                }.frame(minWidth: 125, maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Edit session")
            Text(hours)
                .font(.system(size: 12)).monospacedDigit().foregroundStyle(MussolTheme.mutedInk)
                .frame(width: 100, alignment: .trailing)
            ZStack {
                if let score = entry.focusScore {
                    Label("\(score)", systemImage: "scope").font(.system(size: 12))
                        .foregroundStyle(MussolTheme.mutedInk).accessibilityLabel("Focus score \(score) of 5")
                }
            }.frame(width: 36)
            Text(formatHours(duration)).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                .frame(minWidth: 70, alignment: .trailing)
            Button { model.startTimer(projectCode: entry.projectCode, mode: entry.mode) } label: {
                Image(systemName: "play.fill").frame(width: 26, height: 30)
            }.buttonStyle(.borderless).help("Continue \(entry.projectCode)").accessibilityLabel("Continue \(entry.projectCode)")
            Menu {
                Button("Edit session", action: edit)
                Button(model.favoriteCodes.contains(entry.projectCode) ? "Unpin project" : "Pin project") {
                    model.toggleFavorite(entry.projectCode)
                }
                Button("Delete session", role: .destructive) { model.delete(entry) }
            } label: { Image(systemName: "ellipsis") }
                .menuStyle(.borderlessButton).frame(width: 22).help("Session options")
        }.padding(.horizontal, 14).padding(.vertical, 10)
    }
}

private struct SessionGroup: View {
    @ObservedObject var model: TrackerViewModel
    let entries: [UIEntry]
    var interval: DateInterval?
    let edit: (UIEntry) -> Void

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
                if entry.id != entries.first?.id {
                    Rectangle().fill(MussolTheme.rule).frame(height: 0.5).padding(.leading, 16)
                }
                SessionRow(model: model, entry: entry, interval: interval, edit: { edit(entry) })
            }
        }.mussolSurface()
    }
}

private struct DayRecord: View {
    @ObservedObject var model: TrackerViewModel
    let day: Date
    let edit: (UIEntry) -> Void
    let addGap: (DateInterval) -> Void
    @State private var mode: UIWorkMode?

    var body: some View {
        let interval = model.dayInterval(containing: day)
        let entries = model.entries(on: day)
        let visible = entries.filter { mode == nil || $0.mode == mode }
        VStack(alignment: .leading, spacing: 12) {
            if let active = model.activeTimer, interval.contains(Date()) {
                TimelineView(.periodic(from: active.startedAt, by: 60)) { _ in
                    sessionMap(interval: interval, entries: entries, now: Date())
                }
            } else {
                sessionMap(interval: interval, entries: entries, now: Date())
            }
            HStack {
                BlockLabel(text: mode?.label ?? "Completed sessions")
                Text(String(visible.count)).font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit().padding(.horizontal, 7).padding(.vertical, 2)
                    .background(MussolTheme.fill, in: Capsule()).foregroundStyle(MussolTheme.mutedInk)
                Spacer()
                if mode != nil {
                    Button("Clear filter") { mode = nil }.buttonStyle(.borderless)
                } else if let focus = model.weightedFocus(in: interval) {
                    Label(String(format: "Focus %.1f / 5", focus), systemImage: "scope")
                        .font(.system(size: 12)).foregroundStyle(MussolTheme.mutedInk)
                }
            }.padding(.horizontal, 3)
            if visible.isEmpty {
                Text(mode == nil ? "No completed sessions on this day." : "No completed sessions in this work mode.")
                    .foregroundStyle(MussolTheme.mutedInk).font(.callout).padding(.vertical, 8)
            } else {
                SessionGroup(model: model, entries: visible, interval: interval, edit: edit)
            }
        }
    }

    private func sessionMap(interval: DateInterval, entries: [UIEntry], now: Date) -> some View {
        let map = WorkdayMap(day: interval, entries: entries, active: model.activeTimer, now: now)
        return WorkdayInstrument(map: map, color: { model.color(for: $0) }, mode: $mode,
                                 edit: edit, addGap: addGap)
    }
}

private struct HistoryWorkspace: View {
    @ObservedObject var model: TrackerViewModel
    @Binding var selectedDay: Date
    let edit: (UIEntry) -> Void
    let addGap: (DateInterval) -> Void
    @State private var search = ""
    @State private var allSessions = false
    @State private var showCalendar = false
    private let calendar = Calendar.mondayFirst

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Picker("History view", selection: $allSessions) {
                        Text("By day").tag(false)
                        Text("All sessions").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().fixedSize().disabled(searching)
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundStyle(MussolTheme.mutedInk)
                        TextField("Search all sessions", text: $search).textFieldStyle(.plain)
                            .accessibilityLabel("Search all sessions")
                        if searching {
                            Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.plain).accessibilityLabel("Clear search")
                        }
                    }.padding(8).frame(width: 222)
                        .background(MussolTheme.fill, in: RoundedRectangle(cornerRadius: 9))
                }
                if allSessions || searching {
                    searchResults
                } else {
                    weekPicker
                    DayRecord(model: model, day: selectedDay, edit: edit, addGap: addGap)
                }
            }.padding(.horizontal, 28).padding(.vertical, 12)
        }
    }

    private var searching: Bool { !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var weekPicker: some View {
        let monday = calendar.monday(containing: selectedDay)
        return VStack(spacing: 9) {
            HStack {
                Button { showCalendar.toggle() } label: {
                    HStack(spacing: 6) {
                        Text(formatEnglishDate(selectedDay, "MMMM yyyy")).font(MussolTheme.sectionTitle)
                        Image(systemName: "chevron.down").font(.caption)
                    }
                }.buttonStyle(.plain).accessibilityLabel("Jump to date").help("Jump to date")
                    .popover(isPresented: $showCalendar) {
                        DatePicker("Jump to date", selection: $selectedDay, displayedComponents: .date)
                            .labelsHidden().datePickerStyle(.graphical).padding(12)
                            .onChange(of: selectedDay) { _ in showCalendar = false }
                    }
                Spacer()
                Button("Today") { selectedDay = Date() }.buttonStyle(.borderless)
                    .accessibilityLabel("Jump to today")
                Button { moveWeek(-1) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.borderless).help("Previous week").accessibilityLabel("Previous week")
                Button { moveWeek(1) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(.borderless).help("Next week").accessibilityLabel("Next week")
            }
            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { index in
                    if let day = calendar.date(byAdding: .day, value: index, to: monday) {
                        dayButton(day)
                    }
                }
            }
        }
    }

    private func dayButton(_ day: Date) -> some View {
        let selected = calendar.isDate(selectedDay, inSameDayAs: day)
        let interval = model.dayInterval(containing: day)
        let duration = model.totalDuration(in: interval)
        return Button { selectedDay = day } label: {
            VStack(spacing: 2) {
                Text(formatEnglishDate(day, "EEE")).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : MussolTheme.mutedInk)
                Text(formatEnglishDate(day, "d")).font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(duration > 0 ? formatHours(duration) : "·")
                    .font(.system(size: 10, weight: .medium)).monospacedDigit()
                    .foregroundStyle(selected ? Color.white.opacity(0.9) : MussolTheme.mutedInk)
            }.frame(maxWidth: .infinity).padding(.vertical, 6)
                .foregroundStyle(selected ? .white : MussolTheme.ink)
                .background(selected ? MussolTheme.buttonFill : MussolTheme.paperLight,
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel("\(formatEnglishDate(day, "EEEE, MMMM d")), \(formatHours(duration)) logged")
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var searchResults: some View {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = model.entries.filter { term.isEmpty || $0.projectCode.localizedStandardContains(term) ||
            $0.mode.label.localizedStandardContains(term) || $0.mode.shortLabel.localizedStandardContains(term) }
        let grouped = Dictionary(grouping: matches) { calendar.startOfDay(for: $0.startDate) }
        return LazyVStack(alignment: .leading, spacing: 10) {
            Text("\(matches.count) \(matches.count == 1 ? "session" : "sessions") · \(formatHours(matches.reduce(0) { $0 + $1.duration }))")
                .font(.callout).foregroundStyle(MussolTheme.mutedInk)
            if matches.isEmpty {
                EmptyAnalyticsState(icon: "magnifyingglass", title: "No sessions found",
                                    message: searching ? "Try another project name or work mode." : "Your completed sessions will appear here.")
                    .frame(height: 160)
            }
            ForEach(grouped.keys.sorted(by: >), id: \.self) { day in
                HStack {
                    Text(formatEnglishDate(day, "EEEE, MMMM d")).font(MussolTheme.sectionTitle)
                    Spacer()
                    Button("Day map") {
                        selectedDay = day
                        search = ""
                        allSessions = false
                    }.buttonStyle(.borderless).accessibilityLabel("Day map for " + formatEnglishDate(day, "MMMM d"))
                }.padding(.top, 8)
                SessionGroup(model: model, entries: grouped[day] ?? [], edit: edit)
            }
        }
    }

    private func moveWeek(_ offset: Int) {
        selectedDay = calendar.date(byAdding: .day, value: offset * 7, to: selectedDay) ?? selectedDay
    }
}

private struct WeekAnalyticsView: View {
    @ObservedObject var model: TrackerViewModel
    @Binding var selectedWeek: Date
    let addEntry: () -> Void

    private var interval: DateInterval { model.weekInterval(containing: selectedWeek) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PeriodNavigator(
                    title: "Week of \(formatEnglishDate(selectedWeek, "MMM d"))",
                    subtitle: weekSubtitle,
                    previous: { moveWeek(-1) },
                    next: { moveWeek(1) },
                    returnToCurrent: { selectedWeek = Calendar.mondayFirst.monday(containing: Date()) },
                    nextDisabled: interval.contains(Date())
                )

                HStack(spacing: 12) {
                    SummaryMetric(
                        label: "Tracked",
                        value: formatHours(model.totalDuration(in: interval)),
                        detail: "Monday to Sunday",
                        accent: MussolTheme.ink
                    )
                    SummaryMetric(
                        label: "Deep Work",
                        value: formatHours(model.duration(of: .deepWork, in: interval)),
                        detail: nil,
                        accent: model.color(for: .deepWork)
                    )
                    SummaryMetric(
                        label: "Shallow Work",
                        value: formatHours(model.duration(of: .shallowWork, in: interval)),
                        detail: nil,
                        accent: model.color(for: .shallowWork)
                    )
                    SummaryMetric(
                        label: "Focus Score",
                        value: focusText,
                        detail: "Weighted by duration",
                        accent: MussolTheme.buttonFill
                    )
                }

                InkCard {
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            BlockLabel(text: "Daily load")
                            Spacer()
                            WorkModeInlineLegend(model: model)
                        }
                        DailyStackedBarChart(totals: model.dailyModeTotals(in: interval), color: { model.color(for: $0) })
                            .frame(height: 225)
                    }
                }

                HStack(alignment: .top, spacing: 18) {
                    WorkModeBreakdown(totals: model.modeTotals(in: interval), color: { model.color(for: $0) })
                        .frame(maxWidth: .infinity)
                    ProjectBreakdown(totals: model.projectTotals(in: interval))
                        .frame(maxWidth: .infinity)
                }

                HStack {
                    Text("Missing time from this week?")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(MussolTheme.mutedInk)
                    Spacer()
                    Button(action: addEntry) {
                        Label("Add manual entry", systemImage: "plus")
                    }
                    .buttonStyle(PrimaryInkButtonStyle())
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 16)
        }
    }

    private var weekSubtitle: String {
        let inclusiveEnd = Calendar.current.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        return "\(formatEnglishDate(interval.start, "MMM d")) to \(formatEnglishDate(inclusiveEnd, "MMM d, yyyy"))"
    }

    private var focusText: String {
        guard let value = model.weightedFocus(in: interval) else { return "Not scored" }
        return String(format: "%.1f", value)
    }

    private func moveWeek(_ offset: Int) {
        selectedWeek = Calendar.mondayFirst.date(byAdding: .day, value: offset * 7, to: selectedWeek) ?? selectedWeek
    }
}

private struct TrendsAnalyticsView: View {
    @ObservedObject var model: TrackerViewModel

    private var weeks: [DateInterval] { model.lastEightWeeks() }
    private var current: DateInterval { weeks.last ?? model.weekInterval(containing: Date()) }
    private var previous: DateInterval? { weeks.dropLast().last }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                    Text("Last eight weeks")
                            .font(MussolTheme.sectionTitle)
                        Text("Eight Monday-starting weeks, including this week to date")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(MussolTheme.mutedInk)
                    }
                    Spacer()
                    Text("\(weeks.first.map { formatEnglishDate($0.start, "MMM d") } ?? "") TO NOW")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(MussolTheme.mutedInk)
                }

                HStack(spacing: 12) {
                    SummaryMetric(
                        label: "This week",
                        value: formatHours(model.totalDuration(in: current)),
                        detail: weekDelta,
                        accent: MussolTheme.ink
                    )
                    SummaryMetric(
                        label: "Deep Work",
                        value: formatHours(model.duration(of: .deepWork, in: current)),
                        detail: deepDelta,
                        accent: model.color(for: .deepWork)
                    )
                    SummaryMetric(
                        label: "Meetings",
                        value: formatHours(
                            model.duration(of: .activeMeeting, in: current)
                                + model.duration(of: .passiveMeeting, in: current)
                        ),
                        detail: "Active + passive",
                        accent: model.color(for: .activeMeeting)
                    )
                    SummaryMetric(
                        label: "Focus Score",
                        value: focusText,
                        detail: "Weighted by duration",
                        accent: MussolTheme.buttonFill
                    )
                }

                InkCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            BlockLabel(text: "Time by work mode")
                            Spacer()
                            WorkModeInlineLegend(model: model)
                        }
                        WeeklyStackedBarChart(totals: model.weeklyModeTotals(), color: { model.color(for: $0) })
                            .frame(height: 250)
                    }
                }

                InkCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            BlockLabel(text: "Focus performance")
                            Spacer()
                            Text("Scored entries only")
                                .font(.caption)
                                .foregroundStyle(MussolTheme.mutedInk)
                        }
                        if model.weeklyFocusPoints().contains(where: { $0.score != nil }) {
                            FocusTrendChart(points: model.weeklyFocusPoints())
                                .frame(height: 190)
                        } else {
                            EmptyAnalyticsState(
                                icon: "scope",
                                title: "No Focus Scores yet",
                                message: "Score a stopped timer or manual entry to reveal the trend."
                            )
                            .frame(height: 190)
                        }
                    }
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 16)
        }
    }

    private var focusText: String {
        guard let value = model.weightedFocus(in: current) else { return "Not scored" }
        return String(format: "%.1f", value)
    }

    private var weekDelta: String {
        guard let previous else { return "No previous comparison" }
        return deltaText(current: model.totalDuration(in: current), previous: model.totalDuration(in: comparisonInterval(for: previous)))
    }

    private var deepDelta: String {
        guard let previous else { return "No previous comparison" }
        return deltaText(
            current: model.duration(of: .deepWork, in: current),
            previous: model.duration(of: .deepWork, in: comparisonInterval(for: previous))
        )
    }

    private func comparisonInterval(for previousWeek: DateInterval) -> DateInterval {
        let elapsed = min(max(0, Date().timeIntervalSince(current.start)), current.duration)
        return DateInterval(start: previousWeek.start, duration: elapsed)
    }

    private func deltaText(current: TimeInterval, previous: TimeInterval) -> String {
        guard previous > 0 else { return current > 0 ? "New vs last week" : "No previous time" }
        let percent = Int((((current - previous) / previous) * 100).rounded())
        return "\(percent >= 0 ? "+" : "")\(percent)% vs last week"
    }
}

private struct WorkModeInlineLegend: View {
    @ObservedObject var model: TrackerViewModel

    var body: some View {
        HStack(spacing: 10) {
            ForEach(UIWorkMode.allCases) { mode in
                HStack(spacing: 4) {
                    WorkModeDot(color: model.color(for: mode), size: 7)
                    Text(mode.shortLabel)
                        .font(.system(size: 10, weight: .medium))
                }
            }
        }
    }
}
