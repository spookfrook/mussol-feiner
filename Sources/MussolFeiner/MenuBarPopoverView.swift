import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var model: TrackerViewModel
    let openAnalytics: () -> Void
    let openSettings: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                BrandMark(size: 32)
                Text("Mussol Feiner").font(MussolTheme.sectionTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                if model.activeTimer != nil {
                    Label("Running", systemImage: "record.circle")
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(MussolTheme.running)
                } else {
                    Label("Ready", systemImage: "timer")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(MussolTheme.mutedInk)
                }
            }
            TimerComposer(model: model, compact: true)
            FocusReview(model: model)
            Divider()
            HStack {
                if !model.recentProjects.isEmpty {
                    Menu("Recent") {
                        ForEach(Array(model.recentProjects.prefix(12)), id: \.self) { name in
                            Button(name) { model.resumeProject(name) }
                        }
                    }.menuStyle(.borderlessButton).fixedSize()
                }
                Spacer()
                Button(action: openAnalytics) { Label("History", systemImage: "clock.arrow.circlepath") }
                    .buttonStyle(.borderless)
                Menu {
                    Button("Preferences…", action: openSettings)
                    Divider()
                    Button("Quit Mussol Feiner", action: quit)
                } label: { Image(systemName: "ellipsis") }
                    .menuStyle(.borderlessButton).frame(width: 22).accessibilityLabel("Options")
            }.font(.system(size: 12))
        }
        .padding(16).frame(width: 340)
        .background(MussolTheme.paper).foregroundStyle(MussolTheme.ink).tint(MussolTheme.accent)
        .alert("Could not save that change", isPresented: Binding(
            get: { model.alertMessage != nil }, set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("OK") { model.alertMessage = nil }
        } message: { Text(model.alertMessage ?? "") }
    }
}
