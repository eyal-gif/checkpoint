import AppKit
import Combine
import SwiftUI
import CheckpointCore

/// Borderless, non-activating panel: clicking it never activates Checkpoint or pulls
/// you out of the app you're working in. It only takes keyboard focus when you click a text field.
final class QuestPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        animationBehavior = .none
        // Visible on every Space and allowed next to full-screen apps (macOS decides the rest).
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        setAccessibilityTitle("Checkpoint")
    }

    override var canBecomeKey: Bool { true }   // needed so text fields can take typing
    override var canBecomeMain: Bool { false }

    /// ⌘X/C/V/A/Z and ⇧⌘Z for the text fields. Normally the app's Edit menu routes these, but this
    /// is a menu-bar-only app whose panel never activates it, so they did nothing. Handle them here.
    static let editKeys: [String: Selector] = [
        "x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
        "a": #selector(NSText.selectAll(_:)), "z": Selector(("undo:")), "Z": Selector(("redo:")),
    ]

    func handleEditKey(_ e: NSEvent) -> Bool {
        guard e.type == .keyDown,
              e.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.shift, .capsLock]) == .command,
              let ch = e.charactersIgnoringModifiers?.lowercased(),
              let sel = QuestPanel.editKeys[e.modifierFlags.contains(.shift) && ch == "z" ? "Z" : ch],
              let fr = firstResponder as? NSTextView else { return false }   // only while typing in a field
        return fr.tryToPerform(sel, with: self)
    }

    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        handleEditKey(e) || super.performKeyEquivalent(with: e)
    }

    override func sendEvent(_ e: NSEvent) {
        // A hover description must never linger over what the user is clicking or typing.
        if [.leftMouseDown, .rightMouseDown, .keyDown, .scrollWheel].contains(e.type) { HintWindow.shared.hide() }
        if handleEditKey(e) { return }
        super.sendEvent(e)
        tintCaret()
    }

    override func makeFirstResponder(_ r: NSResponder?) -> Bool {
        defer { tintCaret() }
        return super.makeFirstResponder(r)
    }

    /// The field editor's caret is black by default, invisible on dark themes. It follows the
    /// field's own text color, so it also shows on selection bars with inverted colors.
    private func tintCaret() {
        guard let tv = firstResponder as? NSTextView else { return }
        let ink = QuestPanel.caretColor(for: tv)
        if tv.insertionPointColor != ink { tv.insertionPointColor = ink }
    }

    static func caretColor(for tv: NSTextView) -> NSColor {
        (tv.typingAttributes[.foregroundColor] as? NSColor) ?? NSColor(Theme.ink)
    }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let panel = QuestPanel()
    let model: AppModel
    private(set) var hosting: NSHostingView<RootView>!
    /// Off-screen twin of the content, used only to measure the size SwiftUI wants.
    private var measurer: NSHostingController<RootView>!
    private var settleWork: DispatchWorkItem?
    private var adjusting = false
    /// While displays are being rearranged, macOS moves the panel itself; don't save those moves.
    private var suppressRememberUntil = Date.distantPast
    private var bag: Set<AnyCancellable> = []

    init(model: AppModel) {
        self.model = model
        super.init()
        let root = RootView(model: model, actions: PanelActions(
            drag: { [weak self] event in self?.drag(event) },
            hide: { [weak self] in self?.hide() }))
        hosting = NSHostingView(rootView: root)
        measurer = NSHostingController(rootView: root)
        hosting.sizingOptions = []
        panel.contentView = hosting
        panel.delegate = self
        applySettings()
        panel.setFrame(initialFrame(), display: false)
        fitToContent()

        // Re-apply window flags and size whenever the board/settings change.
        model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applySettings(); self?.fitToContent() }
            .store(in: &bag)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.screensChanged() }
            .store(in: &bag)
        NotificationCenter.default.publisher(for: .cpEndTyping)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.giveKeyboardBack() }
            .store(in: &bag)
    }

    // MARK: show / hide

    var isVisible: Bool { panel.isVisible }

    /// Shows the panel without activating the app or stealing keyboard focus.
    func show() { panel.orderFrontRegardless() }
    func hide() {
        HintWindow.shared.hide()
        if panel.isKeyWindow { model.editing = false }
        model.saveNow()
        panel.orderOut(nil)
    }

    /// After typing, hand the keyboard back to the app you were in (we never activated, so
    /// ordering the panel out and back in lets the active app's window become key again).
    func giveKeyboardBack() {
        model.saveNow()
        guard panel.isKeyWindow, !model.editing else { return }
        panel.makeFirstResponder(nil)
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }
    func toggle() { isVisible ? hide() : show() }

    // MARK: settings → window flags

    func applySettings() {
        let s = model.board.settings
        panel.level = s.alwaysOnTop ? .floating : .normal
        panel.isMovable = !s.positionLocked
        panel.isMovableByWindowBackground = !s.positionLocked
    }

    // MARK: size

    func fitToContent() {
        let size = measurer.sizeThatFits(in: CGSize(width: 10_000, height: 10_000))
        guard size.width > 0, size.height > 0 else { return }
        HintWindow.shared.scale = CGFloat(model.board.settings.scale)
        var f = PanelGeometry.resize(panel.frame, to: size)
        if let v = visibleFrame(for: f) { f = PanelGeometry.clamp(f, to: v) }
        if f != panel.frame { setFrame(f) }
    }

    // MARK: dragging, snapping, remembering position

    private func drag(_ event: NSEvent) {
        guard !model.board.settings.positionLocked else { return }
        panel.performDrag(with: event)
    }

    func windowDidMove(_ notification: Notification) {
        guard !adjusting else { return }
        // Snap + save once the drag settles, so we never fight the user's hand mid-drag.
        settleWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.settle() }
        settleWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: w)
    }

    func settle() {
        if NSScreen.screens.isEmpty { return }
        if Date() < suppressRememberUntil { ensureOnScreen(); return }
        guard let screen = bestScreen(for: panel.frame) else { ensureOnScreen(); return }
        let snapped = PanelGeometry.snap(panel.frame, to: screen.visibleFrame)
        if snapped != panel.frame { setFrame(snapped) }
        remember(on: screen)
    }

    private func remember(on screen: NSScreen) {
        let id = screen.displayID
        let pos = PanelGeometry.position(of: panel.frame, in: screen.visibleFrame)
        if model.board.settings.positions[id] != pos || model.board.settings.lastDisplay != id {
            model.board.settings.positions[id] = pos
            model.board.settings.lastDisplay = id
        }
    }

    /// Called on display connect/disconnect, resolution or Dock changes.
    /// Brings a lost panel back to its remembered spot (or top-right of the main screen).
    func ensureOnScreen() {
        guard !NSScreen.screens.isEmpty else { return }   // all displays asleep/gone: wait for them
        let frames = NSScreen.screens.map(\.visibleFrame)
        if PanelGeometry.isLost(panel.frame, visibleFrames: frames) {
            setFrame(restoredFrame(size: panel.frame.size))
        } else if let screen = bestScreen(for: panel.frame) {
            let clamped = PanelGeometry.clamp(panel.frame, to: screen.visibleFrame)
            if clamped != panel.frame { setFrame(clamped) }
        }
    }

    /// Display plugged in/out, resolution or Dock change. If the display we were last placed on
    /// (by the user) is present, go back to that exact spot; otherwise make sure we're reachable.
    func screensChanged() {
        suppressRememberUntil = Date().addingTimeInterval(1.5)
        placeAfterScreenChange()
        // macOS may reposition windows a moment later; settle once more after it's done.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.placeAfterScreenChange() }
    }

    private func placeAfterScreenChange() {
        let s = model.board.settings
        if let id = s.lastDisplay, let p = s.positions[id],
           let screen = NSScreen.screens.first(where: { $0.displayID == id }) {
            let f = PanelGeometry.frame(size: panel.frame.size, at: p, in: screen.visibleFrame)
            if f != panel.frame { setFrame(f) }
        } else {
            ensureOnScreen()
        }
    }

    /// "Bring panel back": moves it to the screen under the mouse pointer, top-right.
    func bringToMouseScreen() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
                ?? NSScreen.main ?? NSScreen.screens.first else { return }
        setFrame(PanelGeometry.defaultFrame(size: panel.frame.size, in: screen.visibleFrame))
        remember(on: screen)
        show()
    }

    private func initialFrame() -> NSRect { restoredFrame(size: panel.frame.size) }

    private func restoredFrame(size: CGSize) -> NSRect {
        let s = model.board.settings
        let screens = NSScreen.screens
        // 1) the display we were last on, 2) any display with a saved spot, 3) default on main.
        let candidates = [s.lastDisplay].compactMap { $0 } + screens.map(\.displayID)
        for id in candidates {
            if let screen = screens.first(where: { $0.displayID == id }), let p = s.positions[id] {
                return PanelGeometry.frame(size: size, at: p, in: screen.visibleFrame)
            }
        }
        guard let main = NSScreen.main ?? screens.first else { return panel.frame }
        return PanelGeometry.defaultFrame(size: size, in: main.visibleFrame)
    }

    private func setFrame(_ f: NSRect) {
        adjusting = true
        panel.setFrame(f, display: true)
        adjusting = false
    }

    private func bestScreen(for frame: NSRect) -> NSScreen? {
        let screens = NSScreen.screens
        return PanelGeometry.bestScreen(for: frame, visibleFrames: screens.map(\.visibleFrame)).map { screens[$0] }
    }

    private func visibleFrame(for frame: NSRect) -> NSRect? { bestScreen(for: frame)?.visibleFrame }
}

extension Notification.Name {
    /// Posted when the user finishes typing (Enter in a field, Done, Esc).
    static let cpEndTyping = Notification.Name("cpEndTyping")
}

extension NSScreen {
    var displayID: String {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue ?? "unknown"
    }
}
