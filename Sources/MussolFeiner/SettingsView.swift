import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: TrackerViewModel
    @Environment(\.dismiss) private var dismiss
    var close: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Preferences").font(MussolTheme.pageTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Quick timer · ⌃⌥M").font(.caption).foregroundStyle(MussolTheme.mutedInk)
            }
            HStack {
                BlockLabel(text: "Work-mode colors")
                Spacer()
                Button("Restore defaults") { model.resetColors() }.buttonStyle(.borderless)
            }
            VStack(spacing: 0) {
                ForEach(UIWorkMode.allCases) { mode in
                    if mode != UIWorkMode.allCases.first { Divider().padding(.leading, 16) }
                    HStack(spacing: 10) {
                        WorkModeDot(color: model.color(for: mode))
                        Text(mode.label).font(.system(size: 14))
                        Spacer()
                        Text(model.modeColorHexes[mode] ?? mode.defaultColorHex)
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(MussolTheme.mutedInk)
                        ColorPicker("", selection: colorBinding(for: mode), supportsOpacity: false)
                            .labelsHidden().accessibilityLabel("\(mode.label) color")
                    }.frame(minHeight: 44).padding(.horizontal, 16)
                }
            }.mussolSurface()

            BlockLabel(text: "Display").padding(.top, 6)
            VStack(spacing: 0) {
                HStack {
                    Text("Show elapsed time in menu bar")
                    Spacer()
                    Toggle("Show elapsed time in menu bar", isOn: $model.showElapsedInMenuBar)
                        .toggleStyle(.switch).labelsHidden()
                }.frame(minHeight: 44).padding(.horizontal, 16)
                Divider().padding(.leading, 16)
                HStack(spacing: 18) {
                    Text("Appearance")
                    Spacer()
                    Picker("Appearance", selection: $model.appearancePreference) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }.pickerStyle(.segmented).labelsHidden().fixedSize()
                }.frame(minHeight: 44).padding(.horizontal, 16)
            }.font(.system(size: 14)).mussolSurface()
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button("Done") {
                    if let close { close() } else { dismiss() }
                }.buttonStyle(PrimaryInkButtonStyle()).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24).frame(width: 480, height: 510)
        .background(MussolTheme.paper).foregroundStyle(MussolTheme.ink).tint(MussolTheme.accent)
    }

    private func colorBinding(for mode: UIWorkMode) -> Binding<Color> {
        Binding(get: { model.color(for: mode) }, set: { model.setColor($0, for: mode) })
    }
}
