import AppKit
import SwiftUI

/// Hover descriptions for the panel's buttons.
///
/// AppKit tooltips (`.help`) only appear while their app is active, and Checkpoint never activates,
/// so they never showed. This draws its own: a tracking area that works in an inactive app, and a
/// small click-through panel near the pointer. It never takes focus or mouse events.
extension View {
    func hint(_ text: String) -> some View { background(HintArea(text: text)) }
}

struct HintArea: NSViewRepresentable {
    let text: String

    final class AreaView: NSView {
        var text = "" {
            didSet { if text != oldValue { HintWindow.shared.hide(owner: self) } }
        }
        private var area: NSTrackingArea?

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let a = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                   owner: self, userInfo: nil)
            addTrackingArea(a)
            area = a
        }

        override func mouseEntered(with event: NSEvent) { HintWindow.shared.show(text, owner: self) }
        override func mouseExited(with event: NSEvent) { HintWindow.shared.hide(owner: self) }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil { HintWindow.shared.hide(owner: self) }
        }
        /// Sits behind the button and must never eat its clicks.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeNSView(context: Context) -> AreaView { AreaView() }
    func updateNSView(_ v: AreaView, context: Context) { v.text = text }
}

@MainActor
final class HintWindow {
    static let shared = HintWindow()
    static let delay: TimeInterval = 0.6
    static let maxTextWidth: CGFloat = 240

    /// Follows the panel's zoom so the description is as readable as the panel itself.
    var scale: CGFloat = 1

    private let panel: NSPanel
    private let label = NSTextField(wrappingLabelWithString: "")
    private weak var owner: NSView?
    private var work: DispatchWorkItem?

    private init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]

        let box = NSView()
        box.wantsLayer = true
        box.layer?.cornerRadius = 4
        box.layer?.borderWidth = 1
        // Classic tooltip colors, fixed so they read the same on every theme and in dark mode.
        box.layer?.backgroundColor = NSColor(calibratedRed: 1, green: 1, blue: 0.88, alpha: 1).cgColor
        box.layer?.borderColor = NSColor(calibratedWhite: 0.25, alpha: 1).cgColor
        label.textColor = NSColor(calibratedWhite: 0.08, alpha: 1)
        label.isSelectable = false
        box.addSubview(label)
        panel.contentView = box
    }

    func show(_ text: String, owner: NSView) {
        work?.cancel()
        panel.orderOut(nil)
        guard !text.isEmpty else { return }
        self.owner = owner
        let w = DispatchWorkItem { [weak self] in self?.present(text) }
        work = w
        DispatchQueue.main.asyncAfter(deadline: .now() + HintWindow.delay, execute: w)
    }

    /// Hides the hint. With an owner, only if that owner's hint is the one pending or showing.
    func hide(owner: NSView? = nil) {
        if let owner, owner !== self.owner { return }
        work?.cancel()
        work = nil
        self.owner = nil
        panel.orderOut(nil)
    }

    private func present(_ text: String) {
        guard let owner, owner.window?.isVisible == true else { return }
        let pad: CGFloat = 6
        label.font = .systemFont(ofSize: (12 * scale).rounded())
        label.stringValue = text
        label.preferredMaxLayoutWidth = HintWindow.maxTextWidth * scale
        let text = label.fittingSize
        let size = NSSize(width: ceil(text.width) + pad * 2, height: ceil(text.height) + pad * 2)
        label.frame = NSRect(x: pad, y: pad, width: ceil(text.width), height: ceil(text.height))

        // Below and to the right of the pointer, like a system tooltip; flipped if it would leave the screen.
        let mouse = NSEvent.mouseLocation
        var origin = NSPoint(x: mouse.x + 12, y: mouse.y - 20 - size.height)
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main {
            let v = screen.visibleFrame
            if origin.x + size.width > v.maxX { origin.x = mouse.x - 12 - size.width }
            if origin.y < v.minY { origin.y = mouse.y + 16 }
            origin.x = min(max(origin.x, v.minX), v.maxX - size.width)
            origin.y = min(max(origin.y, v.minY), v.maxY - size.height)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }
}
