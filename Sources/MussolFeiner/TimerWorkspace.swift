import SwiftUI

struct LiveElapsedLabel: View {
    @ObservedObject var clock: ElapsedClock
    var body: some View {
        Text(formatClock(clock.elapsed)).monospacedDigit()
    }
}

struct TimerComposer: View {
    @ObservedObject var model: TrackerViewModel
    var compact = false
    @State private var backdate = ""
    @State private var showBackdate = false
    @State private var editElapsed = false
    @State private var elapsedDraft = ""
    @FocusState private var projectFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let active = model.activeTimer {
                runningTimer(active)
            } else if compact, let last = model.entries.first {
                HStack(spacing: 9) {
                    Image(systemName: "clock.arrow.circlepath").foregroundStyle(MussolTheme.mutedInk)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Last session").font(.caption).foregroundStyle(MussolTheme.mutedInk)
                        Text(last.projectCode).font(.system(size: 13, weight: .semibold))
                            .lineLimit(1).help(last.projectCode)
                    }
                    Spacer()
                    Text(formatHours(last.duration)).font(.system(size: 14, weight: .semibold, design: .rounded))
                    Button { model.resumeProject(last.projectCode) } label: { Image(systemName: "play.circle").font(.title3) }
                        .buttonStyle(.borderless).help("Continue last project").accessibilityLabel("Continue last project")
                }.padding(10).mussolSurface()
            } else if !compact {
                BlockLabel(text: "Start a session")
            }
            HStack(spacing: 8) {
                TextField("Project name", text: $model.inputProject)
                    .textFieldStyle(.plain).font(.system(size: 14))
                    .padding(.horizontal, 10).frame(height: 36)
                    .background(MussolTheme.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(
                        projectFocused ? MussolTheme.accent : Color.clear, lineWidth: 1.5
                    ).allowsHitTesting(false))
                    .focused($projectFocused).accessibilityLabel("Project name")
                    .onSubmit(start)
                Button(model.activeTimer == nil ? "Start" : "Switch", action: start)
                    .buttonStyle(PrimaryInkButtonStyle())
                    .disabled(!canStart)
                    .keyboardShortcut(.return, modifiers: .command)
            }
            ModeSelector(selection: $model.inputMode, color: { model.color(for: $0) }, compact: compact)
            if model.activeTimer == nil {
                Button(showBackdate ? "Cancel backdating" : "Started earlier?") {
                    showBackdate.toggle()
                    if !showBackdate { backdate = "" }
                }.buttonStyle(.borderless).font(.caption)
            }
            if showBackdate && model.activeTimer == nil {
                TextField("Time already worked, e.g. 25m", text: $backdate)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Time already worked").onSubmit(start)
            }
        }
        .padding(compact ? 0 : 16)
        .background(compact ? Color.clear : MussolTheme.paperLight,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onChange(of: model.popoverFocusRequest) { _ in projectFocused = true }
        .onChange(of: model.activeTimer) { _ in backdate = ""; showBackdate = false }
    }

    private func runningTimer(_ active: UIActiveTimer) -> some View {
        HStack(spacing: compact ? 9 : 14) {
            ChronographDial(clock: model.clock, color: model.color(for: active.mode))
                .frame(width: compact ? 46 : 58, height: compact ? 46 : 58)
            VStack(alignment: .leading, spacing: 1) {
                Text(active.projectCode).lineLimit(1).truncationMode(.middle).help(active.projectCode)
                    .font(.system(size: compact ? 12 : 14, weight: .semibold))
                Button {
                    elapsedDraft = formatClock(model.elapsed)
                    editElapsed = true
                } label: {
                    LiveElapsedLabel(clock: model.clock)
                        .font(.system(size: compact ? 27 : 34, weight: .bold, design: .rounded))
                }.buttonStyle(.plain).help("Correct elapsed time").accessibilityLabel("Correct elapsed time")
                    .popover(isPresented: $editElapsed) {
                        VStack(alignment: .leading, spacing: 12) {
                            BlockLabel(text: "Correct elapsed time")
                            TextField("25m or 1h 30m", text: $elapsedDraft).textFieldStyle(.roundedBorder)
                            HStack {
                                Button("Cancel") { editElapsed = false }
                                Spacer()
                                Button("Apply") {
                                    if model.correctElapsed(elapsedDraft) { editElapsed = false }
                                }.keyboardShortcut(.defaultAction)
                            }
                        }.padding(16).frame(width: 270).foregroundStyle(MussolTheme.ink)
                    }
                Text("\(active.mode.shortLabel) · since \(formatEnglishDate(active.startedAt, "HH:mm"))")
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.78))
            }.layoutPriority(1)
            Spacer(minLength: 0)
            Button { model.stopTimer() } label: {
                Image(systemName: "stop.fill").font(.system(size: 13))
                    .frame(width: 30, height: 30).background(.white.opacity(0.15), in: Circle())
            }.buttonStyle(.plain).keyboardShortcut(".", modifiers: .command)
                .accessibilityLabel("Stop timer").help("Stop timer")
        }.padding(compact ? 10 : 13).foregroundStyle(.white)
            .background(MussolTheme.instrument, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var canStart: Bool {
        !model.inputProject.projectCode.isEmpty &&
            !(model.activeTimer?.projectCode == model.inputProject.projectCode &&
              model.activeTimer?.mode == model.inputMode)
    }

    private func start() {
        guard canStart else { return }
        model.startTimer(projectCode: model.inputProject, mode: model.inputMode, elapsedText: backdate)
    }
}

struct ModeSelector: View {
    @Binding var selection: UIWorkMode
    let color: (UIWorkMode) -> Color
    var compact = false

    var body: some View {
        HStack(spacing: 2) {
            ForEach(UIWorkMode.allCases) { mode in
                let selected = selection == mode
                Button { selection = mode } label: {
                    HStack(spacing: 4) {
                        Image(systemName: mode.symbol)
                        Text(compact ? shortName(mode) : mode.shortLabel)
                    }.font(.system(size: compact ? 10 : 12, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? MussolTheme.accent : MussolTheme.ink)
                        .frame(maxWidth: .infinity).frame(height: compact ? 25 : 30)
                        .background(selected ? MussolTheme.paperLight : .clear, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(alignment: .bottom) {
                            if selected { Capsule().fill(color(mode)).frame(width: 15, height: 2).padding(.bottom, 2) }
                        }.contentShape(Rectangle())
                }.buttonStyle(.plain).help(mode.explanation).accessibilityLabel(mode.label)
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(3).background(MussolTheme.fill, in: RoundedRectangle(cornerRadius: 9))
    }
    private func shortName(_ mode: UIWorkMode) -> String {
        switch mode {
        case .deepWork: return "Deep"
        case .shallowWork: return "Admin"
        case .activeMeeting: return "Meet"
        case .passiveMeeting: return "Listen"
        }
    }
}

private struct ChronographDial: View {
    @ObservedObject var clock: ElapsedClock
    let color: Color

    var body: some View {
        let elapsed = clock.elapsed
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 1
            func point(_ unit: Double, _ distance: CGFloat) -> CGPoint {
                let angle = CGFloat(unit) * 2 * .pi - .pi / 2
                return CGPoint(
                    x: center.x + CoreGraphics.cos(angle) * distance,
                    y: center.y + CoreGraphics.sin(angle) * distance
                )
            }
            context.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: size.width, height: size.height)),
                         with: .color(.white.opacity(0.09)))
            for i in 0..<12 {
                var mark = Path()
                mark.move(to: point(Double(i) / 12, radius - 1))
                mark.addLine(to: point(Double(i) / 12, radius - (i.isMultiple(of: 3) ? 5 : 3)))
                context.stroke(mark, with: .color(.white.opacity(0.72)), lineWidth: 1)
            }
            let minute = elapsed.truncatingRemainder(dividingBy: 3600) / 3600
            let second = elapsed.truncatingRemainder(dividingBy: 60) / 60
            for (position, length, ink, thickness) in [(minute, radius * 0.53, Color.white, 2.5), (second, radius * 0.78, color, 1.8)] {
                var hand = Path()
                hand.move(to: center); hand.addLine(to: point(position, length))
                context.stroke(hand, with: .color(ink), style: StrokeStyle(lineWidth: thickness, lineCap: .round))
            }
            context.fill(Path(ellipseIn: CGRect(x: center.x-2,y: center.y-2,width:4,height:4)), with: .color(.white))
        }.accessibilityHidden(true)
    }
}

struct FocusReview: View {
    @ObservedObject var model: TrackerViewModel
    var body: some View {
        if let id = model.pendingFocusEntryID, let entry = model.entries.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Focus · optional").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button { model.skipPendingFocus() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless).accessibilityLabel("Skip focus score")
                }
                HStack {
                    ForEach(1...5, id: \.self) { score in
                        Button("\(score)") { model.setPendingFocus(score) }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                    Text(entry.projectCode).font(.caption).lineLimit(1).help(entry.projectCode)
                }
            }
        }
    }
}

struct RecentProjects: View {
    @ObservedObject var model: TrackerViewModel
    var limit = 6
    var body: some View {
        if !model.recentProjects.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 8)], spacing: 8) {
                ForEach(Array(model.recentProjects.prefix(limit)), id: \.self) { name in
                    HStack(spacing: 6) {
                        Button { model.resumeProject(name) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill").font(.system(size: 9))
                                Text(name).lineLimit(1).truncationMode(.tail)
                                Spacer(minLength: 0)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).help("Start \(name)")
                        Button { model.toggleFavorite(name) } label: {
                            Image(systemName: model.favoriteCodes.contains(name) ? "star.fill" : "star")
                        }.buttonStyle(.borderless).accessibilityLabel("Toggle favorite \(name)")
                    }
                    .font(.system(size: 12))
                    .padding(10).mussolSurface()
                }
            }
        }
    }
}
