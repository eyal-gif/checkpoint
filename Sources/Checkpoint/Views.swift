import AppKit
import SwiftUI
import CheckpointCore

struct PanelActions {
    var drag: (NSEvent) -> Void
    var hide: () -> Void
}

struct RootView: View {
    @ObservedObject var model: AppModel
    let actions: PanelActions

    private var compact: Bool { model.board.settings.mode == .compact && !model.editing }
    /// Title bar only. Editing and notices always show in full, so nothing important is ever hidden.
    private var rolled: Bool { model.board.settings.rolledUp && !model.editing && model.notice == nil }

    /// The panel at its designed size, zoomed as a whole so text, buttons and pixel art grow together.
    var body: some View {
        let k = CGFloat(model.board.settings.scale)
        Zoom(scale: k) { panelBody.scaleEffect(k, anchor: .topLeading) }
    }

    private var panelBody: some View {
        let p = Theme.palette
        return VStack(spacing: 0) {
            TitleBar(model: model, actions: actions)
            if !rolled {
                BandView(band: p.band)
                if let header = p.listHeader, !model.editing, !compact {
                    Text(String(format: header, model.board.quests.count))
                        .font(Theme.chromeFont).foregroundStyle(p.textOnFace)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 7).padding(.top, 4)
                }
                Group {
                    if model.editing { EditView(model: model) }
                    else if compact { CompactView(model: model) }
                    else { CardsView(model: model) }
                }
                .padding(6)
                StatusStrip(model: model)
            }
        }
        .frame(width: ((compact ? 280 : 320) * CGFloat(model.board.settings.width)).rounded())
        .fixedSize(horizontal: false, vertical: true)
        .modifier(WindowFrame(theme: model.board.settings.theme))
        .onExitCommand {
            model.editing = false
            NotificationCenter.default.post(name: .cpEndTyping, object: nil)
        }
        .background(focusShortcuts)
    }

    /// ⌘1–⌘5 jump focus between quests (work while the panel has keyboard focus).
    private var focusShortcuts: some View {
        ZStack {
            ForEach(Array(model.board.quests.prefix(Board.maxQuests).enumerated()), id: \.element.id) { i, q in
                Button("") { model.board.focus(q.id) }
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
        }
        .opacity(0).accessibilityHidden(true)
    }
}

/// Reserves `scale` times the content's own size. The content is laid out at its designed size and
/// drawn enlarged by `scaleEffect`, which on its own would leave the layout (and the window) unscaled.
struct Zoom: Layout {
    var scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let v = subviews.first else { return .zero }
        let s = v.sizeThatFits(.unspecified)
        return CGSize(width: (s.width * scale).rounded(), height: (s.height * scale).rounded())
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let v = subviews.first else { return }
        v.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(v.sizeThatFits(.unspecified)))
    }
}

/// The panel's outer look. The 0.2.0 themes keep their exact frame; newer ones can add a thick
/// shell (C64 border, phone plastic, toy shell) and rounded corners.
struct WindowFrame: ViewModifier {
    var theme: ThemeID
    @ViewBuilder func body(content: Content) -> some View {
        let p = Theme.palette
        if p.frame == .bevel && p.outer == nil && p.outerRadius == 0 {
            content.background(BackdropView(theme: theme)).bevel()
                .overlay(Rectangle().stroke(Theme.ink.opacity(0.7), lineWidth: 1))
        } else {
            let shape = RoundedRectangle(cornerRadius: p.outerRadius, style: .continuous)
            content
                .background(BackdropView(theme: theme))
                .clipShape(RoundedRectangle(cornerRadius: p.outer == nil ? p.outerRadius : max(p.outerRadius - p.outerWidth, 0), style: .continuous))
                .padding(p.outer == nil ? 0 : p.outerWidth)
                .background(p.outer ?? p.face, in: shape)
                .overlay(shape.strokeBorder(p.dark ?? p.shadow, lineWidth: 1))
        }
    }
}

// MARK: - Title bar

struct TitleBar: View {
    @ObservedObject var model: AppModel
    let actions: PanelActions

    var body: some View {
        let s = model.board.settings
        let p = Theme.palette
        HStack(spacing: 3) {
            if p.decor != .none { DecorView(decor: p.decor).accessibilityHidden(true) }
            DragHandle(onDrag: actions.drag, onDoubleClick: toggleMode)
                .background {
                    if p.titleLayout == .pinstripes { Pinstripes(color: p.pattern) }
                }
                .overlay(alignment: p.titleLayout == .left ? .leading : .center) {
                    HStack(spacing: 5) {
                        if p.logo.height > 0 { PixelIcon(art: p.logo, scale: 1.5) }
                        if p.pixelTitle {
                            // Narrow (compact) panels fall back to a short title instead of running under the buttons.
                            ViewThatFits(in: .horizontal) {
                                PixelText(p.title, color: p.titleText)
                                PixelText(p.shortTitle, color: p.titleText)
                            }
                        } else {
                            Text(p.title).font(Theme.titleFont).foregroundStyle(p.titleText)
                        }
                    }
                    .padding(.horizontal, p.titleChip != nil || p.titleLayout == .pinstripes ? 5 : 0)
                    .padding(.vertical, p.titleChip != nil ? 1 : 0)
                    .background(p.titleChip ?? (p.titleLayout == .pinstripes ? p.titleBar[0] : .clear))
                    .padding(.leading, p.titleLayout == .left ? 5 : 0)
                    .allowsHitTesting(false)
                }
                .accessibilityLabel("Checkpoint title bar. Drag to move.")
                .hint(s.positionLocked ? "Position is locked. Unlock it to drag the panel."
                                       : "Drag to move the panel. Double-click switches between compact and all quests.")
            if p.trailingDecor != .none { DecorView(decor: p.trailingDecor).accessibilityHidden(true) }

            Button { model.board.settings.alwaysOnTop.toggle() } label: {
                Image(systemName: s.alwaysOnTop ? "pin.fill" : "pin.slash").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(ChromeButtonStyle(active: s.alwaysOnTop))
            .hint(s.alwaysOnTop ? "Always on top is on: the panel floats above other windows. Click to let windows cover it."
                                : "Always on top is off: other windows can cover the panel. Click to keep it above them.")
            .accessibilityLabel(s.alwaysOnTop ? "Always on top, on" : "Always on top, off")

            Button { model.board.settings.positionLocked.toggle() } label: {
                Image(systemName: s.positionLocked ? "lock.fill" : "lock.open").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(ChromeButtonStyle(active: s.positionLocked))
            .hint(s.positionLocked ? "Position is locked: the panel can't be dragged. Click to unlock."
                                   : "Lock position: stops the panel from being dragged by accident.")
            .accessibilityLabel(s.positionLocked ? "Position locked" : "Position unlocked")

            Button { model.editing.toggle() } label: {
                Image(systemName: "pencil").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(ChromeButtonStyle(active: model.editing))
            .keyboardShortcut("e", modifiers: .command)
            .hint(model.editing ? "Close the editor (⌘E)."
                                : "Edit (⌘E): add, rename, reorder or drop quests, change text size and theme.")
            .accessibilityLabel("Edit quests")

            // Three layouts, one button each; the current one is shown pressed.
            layoutButton(.cards, icon: "list.bullet", label: "All quests",
                         hint: "All quests: show every quest as a card.")
            layoutButton(.compact, icon: "rectangle", label: "Compact",
                         hint: "Compact: every quest on one line; only the focused one shows its next step.")
            layoutButton(.minimized, icon: "minus", label: "Minimize to title bar",
                         hint: "Minimize: shrink to this title bar only, for a movie or a meeting. It keeps floating.")

            Button(action: actions.hide) { Text("×") }
                .buttonStyle(ChromeButtonStyle())
                .keyboardShortcut("w", modifiers: .command)
                .hint("Hide the panel (⌘W). Bring it back from the flag icon in the menu bar.")
                .accessibilityLabel("Hide panel")
        }
        .padding(3)
        .frame(height: 22)
        .background(Theme.titleBar)
        .background(layoutShortcuts)
    }

    enum PanelLayout { case cards, compact, minimized }

    private var layout: PanelLayout {
        let s = model.board.settings
        return s.rolledUp ? .minimized : (s.mode == .compact ? .compact : .cards)
    }

    private func set(_ l: PanelLayout) {
        model.editing = false
        model.board.settings.rolledUp = l == .minimized
        if l != .minimized { model.board.settings.mode = l == .compact ? .compact : .cards }
    }

    private func layoutButton(_ l: PanelLayout, icon: String, label: String, hint: String) -> some View {
        let on = layout == l && !model.editing
        return Button { set(l) } label: { Image(systemName: icon).font(.system(size: 8, weight: .bold)) }
            .buttonStyle(ChromeButtonStyle(active: on))
            .hint(on ? "\(label) (current layout)." : hint)
            .accessibilityLabel(on ? "\(label), current layout" : label)
    }

    /// Double-click on the title, and ⌘. : minimized opens back up, otherwise all quests <-> compact.
    private func toggleMode() {
        switch layout {
        case .minimized: set(model.board.settings.mode == .compact ? .compact : .cards)
        case .compact: set(.cards)
        case .cards: set(.compact)
        }
    }

    /// ⌘. and ⌘M keep working without owning a visible button each.
    private var layoutShortcuts: some View {
        ZStack {
            Button("", action: toggleMode).keyboardShortcut(".", modifiers: .command)
            Button("") { layout == .minimized ? toggleMode() : set(.minimized) }.keyboardShortcut("m", modifiers: .command)
        }
        .opacity(0).accessibilityHidden(true)
    }
}

/// AppKit view that starts a native window drag (works with a borderless panel).
struct DragHandle: NSViewRepresentable {
    var onDrag: (NSEvent) -> Void
    var onDoubleClick: () -> Void

    final class HandleView: NSView {
        var onDrag: ((NSEvent) -> Void)?
        var onDoubleClick: (() -> Void)?
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { onDoubleClick?() } else { onDrag?(event) }
        }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    func makeNSView(context: Context) -> HandleView { HandleView() }
    func updateNSView(_ v: HandleView, context: Context) {
        v.onDrag = onDrag
        v.onDoubleClick = onDoubleClick
    }
}

// MARK: - Cards (normal mode)

struct CardsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 5) {
            if model.board.quests.isEmpty {
                EmptyState(model: model)
            } else {
                ForEach(model.board.quests) { q in QuestCard(model: model, quest: q) }
            }
        }
    }
}

struct QuestCard: View {
    @ObservedObject var model: AppModel
    let quest: Quest
    private var focused: Bool { model.board.focusedID == quest.id }

    var body: some View {
        let p = Theme.palette
        let ink = p.cardInk(focused: focused)
        let row = HStack(alignment: .top, spacing: 6) {
            Button { model.board.focus(quest.id) } label: {
                PixelIcon(art: focused ? p.focusMark : p.idleMark, scale: 1.4)
                    .frame(width: 14, height: 16)
            }
            .buttonStyle(.plain)
            .hint(focused ? "This is the quest you're focused on." : "Focus on this quest.")
            .accessibilityLabel(focused ? "\(quest.title), current focus" : "Focus on \(quest.title)")

            VStack(alignment: .leading, spacing: 3) {
                Text(quest.title)
                    .font(Theme.questFont)
                    .foregroundStyle(ink)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .direction(for: quest.title)
                HStack(spacing: 4) {
                    Text(TextDirection.isRTL(quest.subgoal.isEmpty ? quest.title : quest.subgoal) ? "↲" : "↳")
                        .font(Theme.bodyFont).foregroundStyle(p.cardArrow(focused: focused))
                    CommitField(placeholder: "Next tiny step…", value: quest.subgoal, font: Theme.bodyFont,
                                directionHint: quest.title, ink: ink, placeholderInk: p.cardMuted(focused: focused)) {
                        model.board.setSubgoal(quest.id, $0)
                    }
                }
                .direction(for: quest.subgoal.isEmpty ? quest.title : quest.subgoal)
            }

            Button { model.finish(quest.id) } label: { Text("✓") }
                .buttonStyle(ChromeButtonStyle())
                .hint("Finish this quest: removes it and gives +100 XP.")
                .accessibilityLabel("Finish \(quest.title)")
        }
        .padding(6)

        Group {
            switch p.focus {
            case .sunken:
                row
                    .background(focused ? Theme.card : Theme.face)
                    .bevel(sunken: focused)
                    .overlay(alignment: .leading) {
                        if focused { Rectangle().fill(Theme.teal).frame(width: 3) }
                    }
            case .invert:
                row.background(p.cardFill(focused: focused), in: RoundedRectangle(cornerRadius: p.radius, style: .continuous))
            case .box:
                row.box(p.card, emphasized: focused)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.board.focus(quest.id) }
    }
}

struct EmptyState: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(spacing: 6) {
            Text("No quests loaded.").font(Theme.questFont).foregroundStyle(Theme.palette.textOnFace)
            Text("Insert disk 1 of 3.").font(Theme.chromeFont).foregroundStyle(Theme.palette.faceInk.map { $0.opacity(0.8) } ?? Theme.muted)
            Button("New quest") { model.editing = true }
                .buttonStyle(ChromeButtonStyle())
                .hint("Open the editor and type your first quest (⌘N).")
                .keyboardShortcut("n", modifiers: .command)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}

// MARK: - Compact

/// Every quest on one line each; only the focused one also shows its next step.
/// Click a row to focus it. For a single line of screen space, minimize instead.
struct CompactView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if model.board.quests.isEmpty {
            EmptyState(model: model)
        } else {
            VStack(spacing: 2) {
                ForEach(model.board.quests) { q in row(q) }
            }
        }
    }

    @ViewBuilder private func row(_ q: Quest) -> some View {
        let p = Theme.palette
        let focused = model.board.focusedID == q.id
        let ink = p.cardInk(focused: focused)
        let content = HStack(spacing: 6) {
            Button { model.board.focus(q.id) } label: {
                PixelIcon(art: focused ? p.focusMark : p.idleMark, scale: 1.4).frame(width: 14, height: 16)
            }
            .buttonStyle(.plain)
            .hint(focused ? "This is the quest you're focused on." : "Focus on this quest.")
            .accessibilityLabel(focused ? "\(q.title), current focus" : "Focus on \(q.title)")
            VStack(alignment: .leading, spacing: 1) {
                Text(q.title).font(Theme.questFont).foregroundStyle(ink).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .direction(for: q.title)
                if focused {
                    Text((TextDirection.isRTL(q.subgoal.isEmpty ? q.title : q.subgoal) ? "↲ " : "↳ ") + (q.subgoal.isEmpty ? "…" : q.subgoal))
                        .font(Theme.bodyFont).foregroundStyle(p.cardMuted(focused: true)).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .direction(for: q.subgoal.isEmpty ? q.title : q.subgoal)
                }
            }
            Button { model.finish(q.id) } label: { Text("✓") }
                .buttonStyle(ChromeButtonStyle())
                .hint("Finish this quest: removes it and gives +100 XP.")
                .accessibilityLabel("Finish \(q.title)")
        }
        Group {
            switch p.focus {
            case .sunken: content.padding(.horizontal, 3).padding(.vertical, 2).background(focused ? Theme.card : Theme.face)
            case .invert: content.padding(4).background(p.cardFill(focused: focused), in: RoundedRectangle(cornerRadius: p.radius, style: .continuous))
            case .box: content.padding(4).box(p.card, emphasized: focused)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.board.focus(q.id) }
    }
}

// MARK: - Edit mode

struct EditView: View {
    @ObservedObject var model: AppModel
    @State private var newTitle = ""

    var body: some View {
        VStack(spacing: 5) {
            ForEach(Array(model.board.quests.enumerated()), id: \.element.id) { i, q in
                HStack(spacing: 4) {
                    VStack(spacing: 3) {
                        CommitField(placeholder: "Quest", value: q.title, font: Theme.questFont, allowEmpty: false) {
                            model.board.rename(q.id, to: $0)
                        }
                        CommitField(placeholder: "Current sub-goal", value: q.subgoal, font: Theme.bodyFont,
                                    directionHint: q.title) {
                            model.board.setSubgoal(q.id, $0)
                        }
                    }
                    .padding(4).box(Theme.card, sunken: true)
                    VStack(spacing: 2) {
                        Button { model.board.move(q.id, by: -1) } label: { Text("▲") }
                            .buttonStyle(ChromeButtonStyle()).disabled(i == 0)
                            .hint("Move this quest up.")
                            .accessibilityLabel("Move \(q.title) up")
                        Button { model.board.move(q.id, by: 1) } label: { Text("▼") }
                            .buttonStyle(ChromeButtonStyle()).disabled(i == model.board.quests.count - 1)
                            .hint("Move this quest down.")
                            .accessibilityLabel("Move \(q.title) down")
                    }
                    Button { model.board.remove(q.id) } label: { Text("✕") }
                        .buttonStyle(ChromeButtonStyle())
                        .hint("Drop this quest without finishing it (no XP).")
                        .accessibilityLabel("Delete \(q.title)")
                }
            }
            if model.board.canAdd {
                HStack(spacing: 4) {
                    NewQuestField(text: $newTitle, onSubmit: add)
                        .padding(4).box(Theme.card, sunken: true)
                    Button("Add", action: add).buttonStyle(ChromeButtonStyle())
                        .disabled(Board.clean(newTitle).isEmpty)
                        .hint("Add the quest you typed (or press Enter). Up to \(Board.maxQuests) quests.")
                }
            } else {
                Text("\(Board.maxQuests)/\(Board.maxQuests) slots full. Finish one to start another.")
                    .font(Theme.chromeFont).foregroundStyle(Theme.palette.faceInk ?? Theme.muted)
            }
            if model.themeGallery { ThemeGallery(model: model) }
            HStack(spacing: 4) {
                ThemePicker(model: model)
                Spacer(minLength: 0)
                SizeButtons(model: model)
                Button("Done") {
                    model.editing = false
                    NotificationCenter.default.post(name: .cpEndTyping, object: nil)
                }
                    .buttonStyle(ChromeButtonStyle())
                    .keyboardShortcut(.return, modifiers: .command)
                    .hint("Close the editor (⌘↩ or Esc). Changes are saved as you type.")
            }
        }
    }

    private func add() {
        if model.board.add(title: newTitle) != nil { newTitle = "" }
    }
}

/// Panel zoom: A− / A+ step through `PanelScale.steps`. Text, buttons and art grow together.
struct SizeButtons: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let scale = model.board.settings.scale
        let smaller = PanelScale.smaller(than: scale), larger = PanelScale.larger(than: scale)
        HStack(spacing: 2) {
            Button { model.board.settings.scale = smaller } label: { Text("A−") }
                .buttonStyle(ChromeButtonStyle()).disabled(smaller == scale)
                .keyboardShortcut("-", modifiers: .command)
                .hint("Smaller text and panel (⌘−). Now \(PanelScale.label(scale)).")
                .accessibilityLabel("Smaller size, now \(PanelScale.label(scale))")
            Button { model.board.settings.scale = larger } label: { Text("A+") }
                .buttonStyle(ChromeButtonStyle()).disabled(larger == scale)
                .keyboardShortcut("=", modifiers: .command)
                .hint("Larger text and panel (⌘+). Now \(PanelScale.label(scale)).")
                .accessibilityLabel("Larger size, now \(PanelScale.label(scale))")
        }
    }
}

/// "New quest" input. Like CommitField, its alignment only follows the text when not typing,
/// because changing alignment mid-edit ends the edit after one character.
struct NewQuestField: View {
    @Binding var text: String
    let onSubmit: () -> Void
    @FocusState private var focused: Bool
    @State private var typingRTL: Bool?

    var body: some View {
        let rtl = (TypingFix.freezeAlignment ? typingRTL : nil) ?? TextDirection.isRTL(text)
        TextField("", text: $text)
            .textFieldStyle(.plain).font(Theme.questFont).foregroundStyle(Theme.ink)
            .multilineTextAlignment(rtl ? .trailing : .leading)
            .environment(\.layoutDirection, .leftToRight)
            .background(alignment: .leading) {
                if text.isEmpty {
                    Text("New quest… (Enter)").font(Theme.questFont).foregroundStyle(Theme.muted)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityLabel("New quest")
            .focused($focused)
            .onChange(of: focused) { _, f in typingRTL = f ? TextDirection.isRTL(text) : nil }
            .onChange(of: text) { _, t in
                if t.count > Board.maxTitleLength { text = String(t.prefix(Board.maxTitleLength)) }
            }
            .onSubmit(onSubmit)
    }
}

/// Text field that saves as you type but keeps its own text, so clearing a title to retype it
/// doesn't snap back to the old value. Syncs from the model when not being edited.
struct CommitField: View {
    let placeholder: String
    let value: String
    var font: Font = Theme.bodyFont
    var allowEmpty = true
    /// Used to pick alignment while the field is empty (e.g. the quest title for its sub-goal).
    var directionHint: String? = nil
    var ink: Color? = nil
    var placeholderInk: Color? = nil
    let commit: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool
    /// Alignment is frozen while typing. Changing a live NSTextField's alignment ends its editing
    /// session, which is why only one character got through when it flipped Hebrew <-> English.
    @State private var typingRTL: Bool?

    private var naturalRTL: Bool { TextDirection.isRTL(text.isEmpty ? (directionHint ?? "") : text) }

    var body: some View {
        let rtl = (TypingFix.freezeAlignment ? typingRTL : nil) ?? naturalRTL
        // macOS ignores placeholder colors on plain fields, so draw a readable one ourselves.
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .font(font)
            .foregroundStyle(ink ?? Theme.ink)
            // Align by the text itself (or the hint) so Hebrew sits right and English left.
            .multilineTextAlignment(rtl ? .trailing : .leading)
            .environment(\.layoutDirection, .leftToRight)
            .background(alignment: rtl ? .trailing : .leading) {
                if text.isEmpty {
                    Text(placeholder).font(font).foregroundStyle(placeholderInk ?? Theme.muted).allowsHitTesting(false)
                }
            }
            .accessibilityLabel(placeholder)
            .focused($focused)
            .onAppear { text = value }
            .onChange(of: value) { _, v in if !focused { text = v } }
            .onChange(of: text) { _, t in
                if t.count > Board.maxTitleLength { text = String(t.prefix(Board.maxTitleLength)); return }
                if allowEmpty || !Board.clean(t).isEmpty { commit(t) }
            }
            .onSubmit {
                focused = false
                NotificationCenter.default.post(name: .cpEndTyping, object: nil)
            }
            .onChange(of: focused) { _, f in
                typingRTL = f ? naturalRTL : nil
                if !f { text = value }
            }
    }
}

// MARK: - Theme picker

/// Current theme as a button: a small swatch and its name. Opens the gallery above it.
/// Once a theme is chosen it can shrink to the swatch alone (`showThemePicker` off); it never leaves the panel.
struct ThemePicker: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let id = model.board.settings.theme
        Button { model.themeGallery.toggle() } label: {
            HStack(spacing: 4) {
                ThemeSwatch(id: id, width: 26, height: 16)
                if model.board.settings.showThemePicker || model.themeGallery {
                    Text(id.displayName).lineLimit(1)
                    Text(model.themeGallery ? "▾" : "▸")
                }
            }
        }
        .buttonStyle(ChromeButtonStyle(active: model.themeGallery))
        .hint(model.themeGallery ? "Close the theme gallery."
                                 : "Theme: \(id.displayName). Click to choose from \(ThemeID.allCases.count) themes.")
        .accessibilityLabel("Theme \(id.displayName). Choose theme")
    }
}

/// 28 themes in five groups (six each, four in Hits): group tabs, then a 3-wide grid of live mini previews.
/// Clicking a tile switches and saves right away; quests, focus and position are untouched.
struct ThemeGallery: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let p = Theme.palette
        let current = model.board.settings.theme
        let group = model.themeGroup ?? current.group
        VStack(spacing: 4) {
            HStack(spacing: 3) {
                ForEach(ThemeGroup.allCases, id: \.self) { g in
                    Button(g.displayName) { model.themeGroup = g }
                        .buttonStyle(ChromeButtonStyle(active: g == group))
                        .hint("Show the \(g.displayName) themes.")
                        .accessibilityLabel("\(g.displayName) themes\(g == group ? ", shown" : "")")
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(94), spacing: 4), count: 3), spacing: 4) {
                ForEach(group.themes, id: \.self) { id in
                    let on = id == current
                    Button { model.board.settings.theme = id } label: {
                        VStack(spacing: 2) {
                            ThemeSwatch(id: id, width: 90, height: 38)
                                .overlay(Rectangle().strokeBorder(on ? p.accent : .clear, lineWidth: 2).padding(-2))
                            Text(id.displayName)
                                .font(.system(size: 9, weight: on ? .heavy : .semibold))
                                .foregroundStyle(p.textOnFace)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(width: 94)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hint("\(id.displayName). \(id.reference)")
                    .accessibilityLabel("Theme \(id.displayName)\(on ? ", selected" : "")")
                }
            }
            let full = model.board.settings.showThemePicker
            Button(full ? "Shrink picker to icon" : "Show theme name on picker") {
                if full { model.themeGallery = false }
                model.board.settings.showThemePicker.toggle()
            }
            .buttonStyle(ChromeButtonStyle())
            .hint(full ? "Picked your theme? This shrinks the picker to its small icon. Click the icon any time to open this gallery again."
                       : "Show the theme's name next to the picker icon again.")
        }
        .padding(4)
        .box(p.face, sunken: true)
    }
}

/// Mini preview of a theme, drawn from its palette (not from the active theme).
struct ThemeSwatch: View {
    let id: ThemeID
    var width: CGFloat
    var height: CGFloat

    var body: some View {
        let p = Palette.of(id)
        let titleH = max(4, height * 0.2)
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                LinearGradient(colors: p.titleBar.count > 1 ? p.titleBar : [p.titleBar[0], p.titleBar[0]],
                               startPoint: .leading, endPoint: .trailing)
                if p.titleLayout == .pinstripes { Pinstripes(color: p.pattern) }
                if width > 40, p.logo.height > 0 { PixelIcon(art: p.logo, scale: 1).padding(.leading, 2) }
            }
            .frame(height: titleH)
            .clipped()
            ZStack {
                p.face
                if width > 40 {
                    VStack(spacing: 2) {
                        miniCard(p, focused: true)
                        miniCard(p, focused: false)
                    }
                    .padding(.horizontal, 4)
                } else {
                    miniCard(p, focused: true).padding(.horizontal, 2)
                }
            }
            Rectangle().fill(p.statusFill ?? (p.status == .lcd ? p.lcdBack : p.accent.opacity(0.85))).frame(height: max(2, height * 0.1))
        }
        .frame(width: width, height: height)
        .padding(p.outer == nil ? 0 : 2)
        .background(p.outer ?? .clear)
        .clipShape(RoundedRectangle(cornerRadius: min(p.outerRadius, 6), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: min(p.outerRadius, 6), style: .continuous).strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
        .accessibilityHidden(true)
    }

    private func miniCard(_ p: Palette, focused: Bool) -> some View {
        let fill = p.focus == .invert ? (focused ? p.selection : p.face) : (focused || p.focus == .box ? p.card : p.face)
        let ink = p.focus == .invert && focused ? p.selectionInk : p.ink
        return HStack(spacing: 2) {
            Rectangle().fill(focused ? p.accent : p.muted).frame(width: 3, height: 3)
            VStack(alignment: .leading, spacing: 1) {
                Capsule().fill(ink).frame(width: width * 0.4, height: 2)
                Capsule().fill(ink.opacity(0.6)).frame(width: width * 0.28, height: 1.5)
            }
            Spacer(minLength: 0)
        }
        .padding(2)
        .background(fill)
        .overlay(Rectangle().strokeBorder(p.focus == .box ? (focused ? p.accent : p.shadow) : .clear, lineWidth: 1))
    }
}

// MARK: - Status strip

struct StatusStrip: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let p = Theme.palette
        let classic = p.frame == .bevel && p.statusFill == nil
        let content = HStack(spacing: 4) {
            if let n = model.notice {
                Text(n).lineLimit(2)
                Spacer(minLength: 0)
                Button("OK") { model.notice = nil }.buttonStyle(ChromeButtonStyle()).hint("Dismiss this message.")
            } else if let s = model.status {
                Text(s).lineLimit(1)
                Spacer(minLength: 0)
            } else {
                ThemedStatus(board: model.board)
            }
        }
        .font(Theme.chromeFont)
        .foregroundStyle(p.statusFill == nil ? p.textOnFace : p.ink)
        .padding(.horizontal, 5).padding(.vertical, 2)

        Group {
            if classic { content.bevel(sunken: true) }
            else { content.padding(.vertical, 1).box(p.statusFill ?? .clear, sunken: true) }
        }
        .padding([.horizontal, .bottom], 4)
        .accessibilityElement(children: .combine)
    }
}
