import AppKit
import CheckpointCore

/// Menu bar icon + the floating panel. No Dock icon, no login item, no network.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var model: AppModel!
    var panel: PanelController!
    private var statusItem: NSStatusItem!
    private var sigterm: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ n: Notification) {
        // Headless modes: no menu bar item, no panel, never activates (see HeadlessCheck).
        let args = CommandLine.arguments
        if args.contains("--headless-check") { HeadlessCheck().run(); return }
        if let i = args.firstIndex(of: "--make-icon"), i + 1 < args.count {
            HeadlessCheck.makeIcon(into: URL(fileURLWithPath: args[i + 1]))
            exit(0)
        }
        let env = ProcessInfo.processInfo.environment
        let url: URL
        if let custom = env["CP_STATE"] {
            url = URL(fileURLWithPath: custom)
        } else {
            Store.migrateLegacyFolder()
            url = Store.defaultURL()
        }
        model = AppModel(store: Store(url: url))
        EditorLayoutFix.install()
        panel = PanelController(model: model)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = MenuBarIcon.flag()
        statusItem.button?.setAccessibilityLabel("Checkpoint")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        // Save before exiting on SIGTERM (logout, `kill`), not only on Quit.
        signal(SIGTERM, SIG_IGN)
        let src = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        src.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.model.saveNow() }
            exit(0)
        }
        src.resume()
        sigterm = src

        if CommandLine.arguments.contains("--showfields") {
            TypeTest(app: self).showFields()
            return
        }
        if CommandLine.arguments.contains("--typetest") {
            TypeTest(app: self).run()
            return
        }
        if CommandLine.arguments.contains("--selftest") {
            SelfTest(app: self).run()
            return
        }
        panel.show()
    }

    func applicationWillTerminate(_ n: Notification) { model?.saveNow() }

    // Rebuilt every time it opens so the checkmarks are current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let s = model.board.settings
        menu.addItem(item(panel.isVisible ? "Hide Panel" : "Show Panel", #selector(togglePanel)))
        menu.addItem(item("Edit Quests…", #selector(editQuests)))
        menu.addItem(.separator())
        menu.addItem(item("Always on Top", #selector(togglePin), on: s.alwaysOnTop))
        menu.addItem(item("Lock Position", #selector(toggleLock), on: s.positionLocked))
        menu.addItem(item("Compact Mode", #selector(toggleCompact), on: s.mode == .compact))
        menu.addItem(item("Title Bar Only", #selector(toggleRolledUp), on: s.rolledUp))
        let sizes = NSMenu()
        for step in PanelScale.steps {
            let i = item(PanelScale.label(step), #selector(pickScale(_:)), on: s.scale == step)
            i.representedObject = step
            sizes.addItem(i)
        }
        let sizeItem = NSMenuItem(title: "Size", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)
        let widths = NSMenu()
        for step in PanelWidth.steps {
            let i = item(PanelWidth.label(step), #selector(pickWidth(_:)), on: s.width == step)
            i.representedObject = step
            widths.addItem(i)
        }
        let widthItem = NSMenuItem(title: "Width", action: nil, keyEquivalent: "")
        widthItem.submenu = widths
        menu.addItem(widthItem)
        menu.addItem(item("Bring Panel Here", #selector(bringHere)))
        let themes = NSMenu()
        for g in ThemeGroup.allCases {
            if g != ThemeGroup.allCases.first { themes.addItem(.separator()) }
            let header = NSMenuItem(title: g.displayName, action: nil, keyEquivalent: "")
            header.isEnabled = false
            themes.addItem(header)
            for id in g.themes {
                let i = item(id.displayName, #selector(pickTheme(_:)), on: s.theme == id)
                i.representedObject = id.rawValue
                i.toolTip = id.reference
                themes.addItem(i)
            }
        }
        let themeItem = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        themeItem.submenu = themes
        menu.addItem(themeItem)
        menu.addItem(historyItem())
        menu.addItem(.separator())
        menu.addItem(item("Quit Checkpoint", #selector(quit), key: "q"))
    }

    /// Finished quests, newest first, grouped by day. Read-only: it shows what got done and when.
    private func historyItem() -> NSMenuItem {
        let history = model.board.history
        let sub = NSMenu()
        if history.isEmpty {
            sub.addItem(disabled("No finished quests yet"))
        } else {
            let day = DateFormatter(); day.dateStyle = .medium; day.timeStyle = .none; day.doesRelativeDateFormatting = true
            let time = DateFormatter(); time.dateStyle = .none; time.timeStyle = .short
            var lastDay = ""
            for q in history.prefix(AppDelegate.historyShown) {
                let date = Date(timeIntervalSince1970: q.finishedAt)
                let d = day.string(from: date)
                if d != lastDay {
                    if !lastDay.isEmpty { sub.addItem(.separator()) }
                    sub.addItem(disabled(d))
                    lastDay = d
                }
                let i = disabled("✓ \(q.title)  ·  \(time.string(from: date))")
                if !q.subgoal.isEmpty { i.toolTip = q.subgoal }
                sub.addItem(i)
            }
            if history.count > AppDelegate.historyShown {
                sub.addItem(.separator())
                sub.addItem(disabled("…and \(history.count - AppDelegate.historyShown) older"))
            }
            sub.addItem(.separator())
            // Confirmed inside the menu (a second click), so no alert has to bring the app forward.
            let clear = NSMenuItem(title: "Clear History", action: nil, keyEquivalent: "")
            let confirm = NSMenu()
            confirm.addItem(item("Remove \(history.count) finished quest\(history.count == 1 ? "" : "s") from the list", #selector(clearHistory)))
            clear.submenu = confirm
            sub.addItem(clear)
        }
        let i = NSMenuItem(title: history.isEmpty ? "History" : "History (\(history.count))", action: nil, keyEquivalent: "")
        i.submenu = sub
        return i
    }
    static let historyShown = 30

    private func disabled(_ title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.isEnabled = false
        return i
    }

    private func item(_ title: String, _ action: Selector, on: Bool = false, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        i.state = on ? .on : .off
        return i
    }

    @objc func togglePanel() { panel.toggle() }
    @objc func editQuests() {
        model.editing = true
        panel.show()
        panel.panel.makeKey()   // key, but the app is still not activated (non-activating panel)
    }
    @objc func togglePin() { model.board.settings.alwaysOnTop.toggle() }
    @objc func toggleLock() { model.board.settings.positionLocked.toggle() }
    @objc func toggleCompact() {
        model.board.settings.mode = model.board.settings.mode == .compact ? .cards : .compact
    }
    @objc func toggleRolledUp() { model.board.settings.rolledUp.toggle() }
    @objc func pickScale(_ sender: NSMenuItem) {
        if let step = sender.representedObject as? Double { model.board.settings.scale = PanelScale.nearest(step) }
    }
    @objc func pickWidth(_ sender: NSMenuItem) {
        if let step = sender.representedObject as? Double { model.board.settings.width = PanelWidth.nearest(step) }
    }
    @objc func clearHistory() { model.board.history = [] }
    @objc func pickTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let id = ThemeID(rawValue: raw) { model.board.settings.theme = id }
    }
    @objc func bringHere() { panel.bringToMouseScreen() }
    @objc func quit() { NSApp.terminate(nil) }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    let headless = CommandLine.arguments.contains { $0 == "--headless-check" || $0 == "--make-icon" }
    app.setActivationPolicy(headless ? .prohibited : .accessory)
    app.run()
}
