import AppKit
import Combine
#if canImport(MussolFeinerCore)
import MussolFeinerCore
#endif
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class MussolFeinerAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var analyticsWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var model: TrackerViewModel!
    private var cancellables: Set<AnyCancellable> = []
    private let hotKey = GlobalHotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMainMenu()

        do {
            let args = ProcessInfo.processInfo.arguments
            let storage: URL
            if let index = args.firstIndex(of: "--data-file"), args.indices.contains(index + 1) {
                storage = URL(fileURLWithPath: args[index + 1])
            } else { storage = TimeTrackingStore.defaultStorageURL }
            let preferences = storage == TimeTrackingStore.defaultStorageURL
                ? UserDefaults.standard : UserDefaults(suiteName: "MussolFeiner.UXTesting")!
            model = TrackerViewModel(store: try TimeTrackingStore(storageURL: storage), defaults: preferences)
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Mussol Feiner could not open its local data."
            alert.informativeText = error.localizedDescription
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        configureStatusItem()
        bindModel()
        updateStatusItem()
        let hotKeyStatus = hotKey.register { [weak self] in
            Task { @MainActor [weak self] in self?.togglePopover() }
        }
        if hotKeyStatus != 0 {
            NSLog("Mussol Feiner: global shortcut unavailable (%d)", hotKeyStatus)
        }
        // Stay in the menu bar. SwiftUI windows are created only when requested.
        if ProcessInfo.processInfo.arguments.contains("--workspace") {
            DispatchQueue.main.async { [weak self] in self?.showAnalytics() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        togglePopover()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey.unregister()
    }

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePopover)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.image = OwlMark.menu
        button.imagePosition = .imageLeading
        button.toolTip = "Mussol Feiner · Quick timer ⌃⌥M"
        button.setAccessibilityLabel("Mussol Feiner timer")
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        let controller = NSHostingController(
            rootView: MenuBarPopoverView(
                model: model,
                openAnalytics: { [weak self] in self?.showAnalytics() },
                openSettings: { [weak self] in self?.showSettings() },
                quit: { NSApp.terminate(nil) }
            )
        )
        popover.contentViewController = controller
        popover.contentSize = controller.view.fittingSize
    }

    private func bindModel() {
        model.$appearancePreference
            .sink { value in
                NSApp.appearance = value == "light" ? NSAppearance(named: .aqua)
                    : value == "dark" ? NSAppearance(named: .darkAqua) : nil
            }
            .store(in: &cancellables)
        Publishers.CombineLatest3(model.$activeTimer, model.$modeColorHexes, model.$showElapsedInMenuBar)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _ in self?.updateStatusItem() }
            .store(in: &cancellables)

        model.clock.$elapsed
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.model.showElapsedInMenuBar else { return }
                self.updateStatusItem()
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        let modeColor: NSColor
        let text: String
        if let active = model.activeTimer {
            modeColor = NSColor(model.color(for: active.mode))
            let seconds = max(0, Int(model.elapsed))
            let menuBarClock = String(format: "%02d:%02d", seconds / 60, seconds % 60)
            text = model.showElapsedInMenuBar
                ? " \(active.projectCode.menuBarProjectName) \(menuBarClock)"
                : " \(active.projectCode.menuBarProjectName)"
            button.toolTip = "\(active.projectCode) · \(active.mode.label) · Quick timer ⌃⌥M"
            button.setAccessibilityValue("\(active.mode.label), project \(active.projectCode), \(formatClock(model.elapsed))")
        } else {
            button.toolTip = "Mussol Feiner · Quick timer ⌃⌥M"
            modeColor = .secondaryLabelColor
            text = model.showElapsedInMenuBar ? " 00:00" : ""
            button.setAccessibilityValue("No active timer")
        }

        let title = NSMutableAttributedString(
            string: "●",
            attributes: [
                .foregroundColor: modeColor,
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .black)
            ]
        )
        title.append(NSAttributedString(
            string: text,
            attributes: [
                .foregroundColor: NSColor.labelColor,
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
            ]
        ))
        button.attributedTitle = title
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        guard let button = statusItem.button else { return }
        if popover.contentViewController == nil { configurePopover() }
        model.setPopoverVisible(true)
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidShow(_ notification: Notification) {
        model.requestProjectFieldFocus()
    }

    func popoverDidClose(_ notification: Notification) {
        model.setPopoverVisible(false)
        popover.contentViewController = nil
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === analyticsWindow {
            model.setWorkspaceVisible(false)
            analyticsWindow = nil
        } else if window === settingsWindow {
            settingsWindow = nil
        }
        DispatchQueue.main.async { window.contentViewController = nil }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === analyticsWindow else { return }
        model.setWorkspaceVisible(window.occlusionState.contains(.visible))
    }

    @objc func showAnalytics() {
        popover.performClose(nil)
        if analyticsWindow == nil {
            let root = AnalyticsWindowView(
                model: model,
                export: { [weak self] format, interval in self?.export(format: format, interval: interval) }
            )
            let controller = NSHostingController(rootView: root)
            let window = NSWindow(contentViewController: controller)
            window.title = "Mussol Feiner"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 1100, height: 780))
            window.minSize = NSSize(width: 980, height: 680)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            window.setFrameAutosaveName("MussolFeinerAnalyticsWindow")
            analyticsWindow = window
        }
        analyticsWindow?.makeKeyAndOrderFront(nil)
        model.setWorkspaceVisible(true)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func showSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let root = SettingsView(
                model: model,
                close: { [weak self] in self?.settingsWindow?.close() }
            )
            let controller = NSHostingController(rootView: root)
            let window = NSWindow(contentViewController: controller)
            window.title = "Mussol Feiner Settings"
            window.styleMask = [.titled, .closable]
            window.setContentSize(controller.view.fittingSize)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func export(format: UIExportFormat, interval: DateInterval?) {
        let panel = NSSavePanel()
        let coreFormat = exportFormat(format)
        panel.title = interval == nil ? "Export all time data" : "Export current view"
        panel.prompt = "Export"
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = exportFilename(format: coreFormat, allData: interval == nil)
        if let type = UTType(filenameExtension: coreFormat.fileExtension) {
            panel.allowedContentTypes = [type]
        }

        let completion: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                let scope: ExportScope = interval.map(ExportScope.range) ?? .all
                let entries = try self.exportEntriesSnapshot(at: Date())
                try DataExporter.write(
                    entries: entries,
                    format: coreFormat,
                    scope: scope,
                    to: url
                )
            } catch {
                self.model.alertMessage = "Export failed: \(error.localizedDescription)"
            }
        }

        if let window = analyticsWindow, window.isVisible {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            completion(panel.runModal())
        }
    }

    /// Includes elapsed active time in exports without stopping or persisting the timer.
    private func exportEntriesSnapshot(at date: Date) throws -> [TimeEntry] {
        var entries = model.store.entries
        if let active = model.store.activeTimer, date > active.start {
            entries.append(
                try TimeEntry(
                    projectCode: active.projectCode,
                    workMode: active.workMode,
                    start: active.start,
                    end: date
                )
            )
        }
        return entries
    }

    private func exportFormat(_ format: UIExportFormat) -> ExportFormat {
        switch format {
        case .json: return .json
        case .csv: return .csv
        case .markdown: return .markdown
        }
    }

    private func exportFilename(format: ExportFormat, allData: Bool) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let scope = allData ? "all" : "view"
        return "mussol-feiner-\(scope)-\(formatter.string(from: Date())).\(format.fileExtension)"
    }

    private func configureMainMenu() {
        let menu = NSMenu(title: "Main Menu")

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Mussol Feiner")
        appMenu.addItem(menuItem(title: "Quick Timer", action: #selector(togglePopover), key: "t", modifiers: [.command, .shift], target: self))
        appMenu.addItem(menuItem(title: "Open Analytics", action: #selector(showAnalytics), key: "o", target: self))
        appMenu.addItem(menuItem(title: "Settings…", action: #selector(showSettings), key: ",", target: self))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem(title: "Quit Mussol Feiner", action: #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))
        appItem.submenu = appMenu
        menu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(menuItem(title: "Undo", action: Selector(("undo:")), key: "z"))
        editMenu.addItem(menuItem(title: "Redo", action: Selector(("redo:")), key: "z", modifiers: [.command, .shift]))
        editMenu.addItem(.separator())
        editMenu.addItem(menuItem(title: "Cut", action: #selector(NSText.cut(_:)), key: "x"))
        editMenu.addItem(menuItem(title: "Copy", action: #selector(NSText.copy(_:)), key: "c"))
        editMenu.addItem(menuItem(title: "Paste", action: #selector(NSText.paste(_:)), key: "v"))
        editMenu.addItem(menuItem(title: "Select All", action: #selector(NSStandardKeyBindingResponding.selectAll(_:)), key: "a"))
        editItem.submenu = editMenu
        menu.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(menuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), key: "w"))
        windowMenu.addItem(menuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), key: "m"))
        windowItem.submenu = windowMenu
        menu.addItem(windowItem)
        NSApp.mainMenu = menu
        NSApp.windowsMenu = windowMenu
    }

    private func menuItem(
        title: String,
        action: Selector?,
        key: String,
        modifiers: NSEvent.ModifierFlags = [.command],
        target: AnyObject? = nil
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        return item
    }
}
