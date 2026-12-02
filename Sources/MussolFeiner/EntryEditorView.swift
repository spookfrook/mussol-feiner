import SwiftUI

struct EntryEditorView: View {
    @ObservedObject var model: TrackerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: EntryDraft

    init(model: TrackerViewModel, draft: EntryDraft) {
        self.model = model
        _draft = State(initialValue: draft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text(draft.editingID == nil ? "Add time" : "Edit session")
                    .font(MussolTheme.pageTitle)
            }
            Divider()
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Project").font(MussolTheme.sectionTitle)
                    TextField("Project name", text: $draft.projectCode)
                        .labelsHidden().textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Project name")
                }
            }
            VStack(alignment: .leading, spacing: 9) {
                Text("Work mode").font(MussolTheme.sectionTitle)
                ModeSelector(selection: $draft.mode, color: { model.color(for: $0) })
            }
            VStack(spacing: 12) {
                DatePicker("Started", selection: $draft.startDate, displayedComponents: [.date, .hourAndMinute])
                DatePicker("Finished", selection: $draft.endDate, displayedComponents: [.date, .hourAndMinute])
                HStack {
                    Text("Duration").foregroundStyle(.secondary)
                    ForEach([15, 30, 60], id: \.self) { minutes in
                        Button("\(minutes)m") {
                            draft.endDate = draft.startDate.addingTimeInterval(Double(minutes * 60))
                        }.buttonStyle(.borderless)
                            .accessibilityLabel("Set duration to \(minutes) minutes")
                    }
                    Spacer()
                    Text(draft.endDate > draft.startDate ? formatClock(draft.endDate.timeIntervalSince(draft.startDate)) : "End must follow start")
                        .monospacedDigit().foregroundStyle(draft.endDate > draft.startDate ? MussolTheme.ink : MussolTheme.signalRed)
                }.font(.system(size: 12))
            }.padding(16).mussolSurface()
            Picker("Focus · optional", selection: $draft.focusScore) {
                Text("Not scored").tag(Int?.none)
                Text("1 · Distracted").tag(Int?.some(1))
                Text("2 · Fragmented").tag(Int?.some(2))
                Text("3 · Steady").tag(Int?.some(3))
                Text("4 · Focused").tag(Int?.some(4))
                Text("5 · Fully focused").tag(Int?.some(5))
            }.pickerStyle(.menu)
            if let error = model.alertMessage {
                Text(error).font(.callout).foregroundStyle(MussolTheme.signalRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(SecondaryInkButtonStyle()).keyboardShortcut(.cancelAction)
                Spacer()
                Button(draft.editingID == nil ? "Add session" : "Save changes") {
                    model.save(draft)
                    if model.alertMessage == nil { dismiss() }
                }
                .buttonStyle(PrimaryInkButtonStyle())
                .disabled(draft.projectCode.projectCode.isEmpty || draft.endDate <= draft.startDate)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(26).frame(width: 600)
        .background(MussolTheme.paper).foregroundStyle(MussolTheme.ink).tint(MussolTheme.accent)
    }
}
