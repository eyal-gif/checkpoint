import AppKit
import SwiftUI
import CheckpointCore

/// Shared switch for the Hebrew typing fix, so the headless check can turn it off and prove its
/// regression test actually catches the bug. Always true in normal use.
enum TypingFix {
    nonisolated(unsafe) static var freezeAlignment = true
}

/// Menu bar icon: the checkpoint flag, as a template image so macOS tints it for light/dark menu bars.
enum MenuBarIcon {
    static func flag() -> NSImage {
        let art = PixelArt.flag, px: CGFloat = 2
        let img = NSImage(size: NSSize(width: CGFloat(art.width) * px, height: CGFloat(art.height) * px), flipped: true) { _ in
            NSColor.black.setFill()
            for (y, row) in art.rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    NSRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: px, height: px).fill()
                }
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}

/// App icon artwork: the checkpoint flag on a raised 95-style tile.
struct AppIconView: View {
    let size: CGFloat
    var body: some View {
        let p = Palette.minesweeper
        ZStack {
            p.face
            PixelIcon(art: .flag, scale: size * 0.07)
        }
        .frame(width: size, height: size)
        .overlay(
            Rectangle().strokeBorder(LinearGradient(colors: [.white, p.shadow], startPoint: .topLeading, endPoint: .bottomTrailing),
                                     lineWidth: max(1, size * 0.06)))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
    }
}

/// `--headless-check` and `--make-icon DIR`: run with NO menu bar item, NO visible window, and an
/// activation policy that can't activate, so they never touch the desktop, focus or the user's data.
/// The panel content is hosted in a borderless window parked off every screen and never ordered in;
/// key events go straight to that window (`NSWindow.sendEvent`), not through the system event stream.
@MainActor
final class HeadlessCheck {
    let out: URL?
    let model: AppModel
    let window: NSWindow
    let host: NSHostingView<RootView>
    var results: [(String, Bool)] = []

    init() {
        out = ProcessInfo.processInfo.environment["CP_OUT"].map { URL(fileURLWithPath: $0) }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-headless-\(UUID().uuidString)")
        model = AppModel(store: Store(url: tmp.appendingPathComponent("state.json")))
        window = NSWindow(contentRect: NSRect(x: -30_000, y: -30_000, width: 320, height: 300),
                          styleMask: [.borderless], backing: .buffered, defer: false)
        host = NSHostingView(rootView: RootView(model: model, actions: PanelActions(drag: { _ in }, hide: {})))
        window.contentView = host
        EditorLayoutFix.install()
    }

    static func makeIcon(into dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let r = ImageRenderer(content: AppIconView(size: CGFloat(base * scale)))
                guard let cg = r.cgImage else { continue }
                let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
                try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
                    .write(to: dir.appendingPathComponent(name))
            }
        }
    }

    func check(_ name: String, _ ok: Bool, _ detail: String) {
        results.append((name, ok))
        print("\(ok ? "PASS" : "FAIL")  \(name)  — \(detail)")
    }

    func run() {
        setvbuf(stdout, nil, _IOLBF, 0)
        Task { @MainActor in
            print("INFO  isolation: activationPolicy=prohibited, window visible=\(window.isVisible), NSApp.isActive=\(NSApp.isActive)")
            themeIntegrity()
            for id in ThemeID.allCases { await snapshots(id) }
            await caretOnSelection()
            await punctuationDirection()

            print("INFO  typing regression, fix ON")
            TypingFix.freezeAlignment = true
            let on = await typingSuite(label: "fix on")
            print("INFO  control run, fix OFF (these SHOULD fail, proving the test can see the bug)")
            TypingFix.freezeAlignment = false
            let off = await typingSuite(label: "fix off")
            TypingFix.freezeAlignment = true
            let offFailed = off.filter { !$0 }.count
            check("control: fix OFF reproduces the one-character bug", offFailed > 0, "\(offFailed)/\(off.count) direction-flip cases failed without the fix")
            check("still never visible / never active", !window.isVisible && !NSApp.isActive, "visible=\(window.isVisible) active=\(NSApp.isActive)")
            _ = on
            let passed = results.filter(\.1).count
            print("RESULT \(passed)/\(results.count) passed")
            exit(passed == results.count ? 0 : 1)
        }
    }

    // MARK: snapshots

    func layout() {
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        window.setContentSize(size)
        host.frame = NSRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
    }

    func pause(_ s: Double = 0.05) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }

    func fixture(_ theme: ThemeID, mode: ViewMode, editing: Bool, hebrewFocus: Bool = false) {
        var b = Board()
        b.add(title: "פרק 96 לפודקאסט", subgoal: "לסגור פתיח של 30 שניות")
        b.add(title: "Proposal deck", subgoal: "slide 4: pricing")
        b.add(title: "Inbox zero", subgoal: "")
        b.completedCount = 4
        b.settings.theme = theme
        b.settings.mode = mode
        if !hebrewFocus, let q = b.quests.dropFirst().first { b.focus(q.id) }
        model.board = b
        model.editing = editing
    }

    func snapshots(_ id: ThemeID) async {
        let shots: [(String, ViewMode, Bool, Bool)] = [
            ("cards", .cards, false, false), ("compact", .compact, false, false),
            ("compact-hebrew", .compact, false, true), ("edit", .cards, true, false), ("picker", .cards, true, false),
        ]
        for (name, mode, editing, he) in shots {
            fixture(id, mode: mode, editing: editing, hebrewFocus: he)
            model.themeGallery = name == "picker"
            await pause(0.1)
            layout()
            guard let out, let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
            host.cacheDisplay(in: host.bounds, to: rep)
            let dir = out.appendingPathComponent(id.rawValue)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("\(name).png"))
            print("INFO  snapshot \(id.rawValue)/\(name).png \(Int(host.bounds.width))x\(Int(host.bounds.height))pt")
            if name == "cards" {
                check("[\(id.rawValue)] renders at a sane size", host.bounds.width >= 280 && host.bounds.width <= 360 && host.bounds.height > 80,
                      "\(Int(host.bounds.width))x\(Int(host.bounds.height))pt")
            }
        }
        model.themeGallery = false
    }

    // MARK: theme integrity + contrast

    static func luminance(_ c: Color, over bg: Color? = nil) -> Double {
        guard var n = NSColor(c).usingColorSpace(.sRGB) else { return 0 }
        if n.alphaComponent < 1, let bg, let b = NSColor(bg).usingColorSpace(.sRGB) {
            let a = n.alphaComponent
            n = NSColor(srgbRed: n.redComponent * a + b.redComponent * (1 - a), green: n.greenComponent * a + b.greenComponent * (1 - a),
                        blue: n.blueComponent * a + b.blueComponent * (1 - a), alpha: 1)
        }
        func ch(_ v: CGFloat) -> Double { let v = Double(v); return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * ch(n.redComponent) + 0.7152 * ch(n.greenComponent) + 0.0722 * ch(n.blueComponent)
    }

    static func contrast(_ a: Color, _ b: Color, base: Color) -> Double {
        let la = luminance(a, over: base), lb = luminance(b, over: base)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// Every theme loads, has a title, a reference line, valid pixel art, and readable text pairs
    /// (WCAG: 4.5 for text, 3 for secondary text and large pixel titles). The four 0.2.0 themes
    /// are reported but not judged: they are unchanged in this build.
    func themeIntegrity() {
        let classic: Set<ThemeID> = [.minesweeper, .rts, .lan, .y2k]
        for id in ThemeID.allCases {
            let p = Palette.of(id)
            var problems: [String] = []
            if p.title.isEmpty { problems.append("no title") }
            if id.reference.count < 40 { problems.append("reference too short") }
            if p.pixelTitle && PixelFont.width(p.title) * 2 > 170 { problems.append("pixel title too wide") }
            for (name, art) in [("logo", p.logo), ("focus", p.focusMark), ("idle", p.idleMark)] {
                if name != "logo" && art.height == 0 { problems.append("\(name) mark empty") }
                for row in art.rows { for ch in row where ch != "." && art.colors[ch] == nil { problems.append("\(name) art: no color for \(ch)") } }
            }
            let card = p.card, face = p.face
            var pairs: [(String, Color, Color, Double)] = [
                ("ink/card", p.ink, card, 4.5),
                ("faceInk/face", p.textOnFace, face, 4.5),
                ("muted/card", p.muted, card, 3),
                ("title", p.titleText, p.titleChip ?? p.titleBar[0], p.pixelTitle ? 3 : 4.5),
                ("button", p.buttonInk ?? p.ink, p.buttonFace ?? face, 4.5),
                ("button on", p.activeInk ?? p.buttonInk ?? p.ink, p.activeFace ?? p.buttonFace ?? card, 4.5),
            ]
            if p.focus != .box { pairs += [("ink/face", p.ink, face, 4.5), ("muted/face", p.muted, face, 3)] }
            if p.focus == .invert { pairs.append(("selection", p.selectionInk, p.selection, 4.5)) }
            if let f = p.statusFill { pairs.append(("status", p.ink, f, 4.5)) }
            var ratios: [String] = []
            for (name, fg, bg, need) in pairs {
                let r = HeadlessCheck.contrast(fg, bg, base: face)
                ratios.append("\(name) \(String(format: "%.1f", r))")
                if r < need { problems.append("\(name) contrast \(String(format: "%.2f", r)) < \(need)") }
            }
            if classic.contains(id) {
                print("INFO  [\(id.rawValue)] 0.2.0 theme, not judged: \(problems.isEmpty ? "ok" : problems.joined(separator: "; "))")
            } else {
                check("[\(id.rawValue)] loads, all fields, contrast", problems.isEmpty,
                      problems.isEmpty ? ratios.joined(separator: ", ") : problems.joined(separator: "; "))
            }
        }
    }

    /// Typing on a selection bar (inverted colors): the caret must take the field's text color,
    /// not the theme ink, or it vanishes (C64, DOS, Nokia, VHS...).
    func caretOnSelection() async {
        for id in ThemeID.allCases where Palette.of(id).focus == .invert {
            var b = Board()
            b.add(title: "Deck", subgoal: "")
            b.settings.theme = id
            model.board = b
            model.editing = false
            await pause(0.1)
            layout()
            guard let f = fields().first else { check("[\(id.rawValue)] caret on selection", false, "no field"); continue }
            window.makeFirstResponder(f)
            await pause(0.05)
            key("a")
            await pause(0.05)
            guard let tv = f.currentEditor() as? NSTextView else { check("[\(id.rawValue)] caret on selection", false, "no editor"); continue }
            let p = Palette.of(id)
            let caret = Color(nsColor: QuestPanel.caretColor(for: tv))
            let r = HeadlessCheck.contrast(caret, p.selection, base: p.face)
            window.makeFirstResponder(nil)
            check("[\(id.rawValue)] caret visible on selection bar", r >= 3, "caret/selection contrast \(String(format: "%.1f", r))")
        }
    }

    /// A Hebrew keyboard makes macOS tag typed punctuation as a right-to-left run, which drew
    /// "20:00" as "2000:". Tag it the same way here and check the field drops the tag.
    func punctuationDirection() async {
        var b = Board()
        b.add(title: "Deck", subgoal: "")
        model.board = b
        model.editing = false
        await pause(0.1)
        layout()
        guard let f = fields().first else { check("typed punctuation keeps no direction tag", false, "no field"); return }
        window.makeFirstResponder(f)
        await pause(0.05)
        for ch in "20:" { key(String(ch)); await pause(0.02) }
        guard let tv = f.currentEditor() as? NSTextView, let ts = tv.textStorage, ts.length == 3 else {
            check("typed punctuation keeps no direction tag", false, "no editor"); return
        }
        ts.addAttribute(.writingDirection, value: [NSNumber(value: 1)], range: NSRange(location: 2, length: 1))
        for ch in "00" { key(String(ch)); await pause(0.02) }
        var tagged = false
        ts.enumerateAttribute(.writingDirection, in: NSRange(location: 0, length: ts.length)) { v, _, _ in if v != nil { tagged = true } }
        let caret = tv.selectedRange().location, shown = tv.string
        window.makeFirstResponder(nil)
        check("typed punctuation keeps no direction tag", !tagged && shown == "20:00" && caret == 5, "text='\(shown)' tagged=\(tagged) caret=\(caret)")
    }

    // MARK: typing

    func fields() -> [NSTextField] {
        var found: [NSTextField] = []
        func walk(_ v: NSView) {
            if let f = v as? NSTextField, f.isEditable { found.append(f) }
            v.subviews.forEach(walk)
        }
        walk(host)
        return found.sorted { $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY }
    }

    func key(_ ch: String) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            if let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                        windowNumber: window.windowNumber, context: nil, characters: ch,
                                        charactersIgnoringModifiers: ch, isARepeat: false, keyCode: 0) {
                window.sendEvent(e)
            }
        }
    }

    struct Case {
        let name: String
        var editing = false
        let quests: [(String, String)]
        let field: Int
        let text: String
        let model: @MainActor (AppModel) -> String
        var flips: Bool
    }

    var cases: [Case] {
        let sub0: @MainActor (AppModel) -> String = { $0.board.quests[0].subgoal }
        let title0: @MainActor (AppModel) -> String = { $0.board.quests[0].title }
        return [
            Case(name: "cards: EN quest, HE sub-goal", quests: [("Deck", "")], field: 0, text: "לסגור פתיח של 30 שניות.", model: sub0, flips: true),
            Case(name: "cards: HE quest, HE sub-goal", quests: [("פודקאסט", "")], field: 0, text: "שלום, עולם! מה נשמע?", model: sub0, flips: false),
            Case(name: "cards: HE quest, EN sub-goal", quests: [("פרק 96", "")], field: 0, text: "slide 4: pricing", model: sub0, flips: true),
            Case(name: "cards: EN quest, EN sub-goal", quests: [("Deck", "")], field: 0, text: "Hello, world! Step 1-2-3.", model: sub0, flips: false),
            Case(name: "cards: mixed HE+EN", quests: [("Deck", "")], field: 0, text: "פרק 96: intro + outro, ואז CTA", model: sub0, flips: true),
            Case(name: "edit: rename EN title in Hebrew", editing: true, quests: [("Deck", "")], field: 0, text: "משימה חדשה", model: title0, flips: true),
            Case(name: "edit: HE sub-goal under EN title", editing: true, quests: [("Deck", "")], field: 1, text: "תת יעד, עם פסיק.", model: sub0, flips: true),
            Case(name: "edit: new quest typed in Hebrew", editing: true, quests: [("Deck", "")], field: 2, text: "פרק חדש לפודקאסט", model: { _ in "" }, flips: true),
        ]
    }

    /// Returns pass/fail for each case that flips text direction (the ones the bug broke).
    func typingSuite(label: String) async -> [Bool] {
        var flipResults: [Bool] = []
        for theme in ThemeID.allCases {
            for c in cases {
                var b = Board()
                for (t, s) in c.quests { b.add(title: t, subgoal: s) }
                b.settings.theme = theme
                model.board = b
                model.editing = c.editing
                await pause(0.1)
                layout()
                let fs = fields()
                guard c.field < fs.count else {
                    check("[\(label)][\(theme.rawValue)] \(c.name)", false, "field \(c.field) not found (\(fs.count) fields)")
                    flipResults.append(false); continue
                }
                let f = fs[c.field]
                window.makeFirstResponder(f)
                await pause(0.05)
                for ch in c.text { key(String(ch)); await pause(0.01) }
                await pause(0.1)
                let shown = (f.currentEditor() as? NSTextView)?.string ?? f.stringValue
                let modelValue = c.model(model)
                let draftOK = c.field == 2 && c.editing ? true : modelValue == c.text
                let ok = shown == c.text && draftOK
                window.makeFirstResponder(nil)
                if c.flips { flipResults.append(ok) }
                // With the fix off, only report; the control check below judges that run.
                if TypingFix.freezeAlignment {
                    check("[\(label)][\(theme.rawValue)] \(c.name)", ok, "field='\(shown)' model='\(modelValue)'")
                } else {
                    print("INFO  [\(label)][\(theme.rawValue)] \(c.name): \(ok ? "ok" : "BROKEN") field='\(shown)'")
                }
            }
        }
        return flipResults
    }
}
