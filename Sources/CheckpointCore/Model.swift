import Foundation

/// One main quest with a single current sub-goal.
public struct Quest: Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var subgoal: String

    public init(id: UUID = UUID(), title: String, subgoal: String = "") {
        self.id = id
        self.title = title
        self.subgoal = subgoal
    }
}

public enum ViewMode: String, Codable, CaseIterable {
    case compact, cards
}

/// Look of the panel. Raw values are what's saved, so don't rename them.
/// The first four shipped in 0.2.0; twenty more in 0.3.0; the Hits group in 0.4.0. Names are evocative, not brand names.
public enum ThemeID: String, Codable, CaseIterable {
    // Desktop
    case minesweeper   // classic gray 95 window, LED counters, flag/mine/smiley (default)
    case rts           // late-90s strategy game: parchment, wood, gold resource bar
    case win31         // 3.1-era program manager: white list, navy centered title, control-menu box
    case platinum      // late-90s Mac platinum: pinstriped title, close box, radio marks, striped bar
    case c64           // 8-bit home computer BASIC screen: blue on blue, reverse-video focus, READY.
    case dos           // blue two-pane file manager: double lines, cyan bar, function-key strip
    // Consoles & arcade
    case handheld      // 4-shade green handheld LCD: dot grid, RPG arrow, HP bar
    case nes8          // 8-bit adventure: black screen, white rounded text boxes, hearts, score
    case arcade        // maze arcade cabinet: double neon-blue walls, pellets, 1UP score
    case blocks        // falling-blocks puzzle: block border, LINES/LEVEL counters
    case mega16        // 16-bit console: black and red, chrome title, italic SCORE/TIME HUD
    case snes16        // pastel 16-bit console RPG: gray plastic, blue menu boxes, four color dots
    // Gadgets
    case y2k           // Y2K MP3 player skin: graphite, green LCD, tiny hardware buttons
    case walkman       // cassette player: charcoal body, sunset stripes, reels, tape counter
    case nokia         // monochrome brick-phone LCD: signal bars, inverted menu row, Menu softkey
    case calculator    // solar school calculator: solar cells, LCD, seven-segment display
    case pocketpet     // pocket pet toy: pink egg shell, small LCD, pet sprite, hearts
    case fieldguide    // red handheld encyclopedia: blue lens and LEDs, green screen, No.###
    // Screens & net
    case lan           // early-2000s LAN party HUD: dark olive, green-yellow readouts
    case vhs           // VCR on-screen display: blue screen, PLAY, SP counter, scanlines
    case teletext      // TV teletext page: black, P100 header, mosaic band, four colored keys
    case messenger     // 2000s instant messenger buddy list: sky-blue, buddies, Online dot
    case amp           // classic MP3 player skin: dark, gold pinstripes, green time, seek bar
    case flash         // 2002 Flash intro site: dark gradient, sparkles, glossy pills, LOADING bar
    // Hits (0.4.0)
    case pitch94       // 16-bit soccer: striped grass, white lines, navy scoreboard, HOME/AWAY score and clock
    case wantedcity    // top-down 90s crime city: asphalt, road band, mission arrow, $ cash, wanted stars
    case lounge87      // 80s EGA adventure: blue screen, white menu bar, red-bordered message boxes, Score: x of y
    case uhoh          // late-90s ICQ-style pager: green flower status, white contact list, Online group

    public var displayName: String {
        switch self {
        case .minesweeper: return "Minesweeper 95"
        case .rts: return "Strategy 98"
        case .lan: return "LAN Party HUD"
        case .y2k: return "Y2K MP3 Player"
        case .win31: return "Program Manager 3.1"
        case .platinum: return "Platinum 8"
        case .c64: return "Basic 64"
        case .dos: return "Blue Commander"
        case .handheld: return "Pocket Green"
        case .nes8: return "8-Bit Quest"
        case .arcade: return "Maze Arcade"
        case .blocks: return "Falling Blocks"
        case .mega16: return "16-Bit Blast"
        case .snes16: return "Pastel 16"
        case .walkman: return "Cassette Walk"
        case .nokia: return "Brick Phone"
        case .calculator: return "Solar Calculator"
        case .pocketpet: return "Pocket Pet"
        case .fieldguide: return "Field Guide"
        case .vhs: return "VHS Play"
        case .teletext: return "Teletext P100"
        case .messenger: return "Buddy List"
        case .amp: return "Amp Skin"
        case .flash: return "Flash Intro 2002"
        case .pitch94: return "Pitch 94"
        case .wantedcity: return "Wanted City"
        case .lounge87: return "Lounge Lizard 87"
        case .uhoh: return "Uh-Oh! Pager"
        }
    }

    /// One-line description of the original each theme is built against (shown as the picker tooltip).
    public var reference: String {
        switch self {
        case .minesweeper: return "Windows 95 Minesweeper: #C0C0C0 face, 2px bevels, navy title, red LED counters around a smiley."
        case .rts: return "Late-90s RTS menus: parchment body, carved wood title, gold lettering, resource bar."
        case .lan: return "Early-2000s shooter HUD: dark olive glass, green-yellow monospaced readouts, thin lines."
        case .y2k: return "Y2K MP3 player: brushed silver, graphite strip, green LCD track display, still equalizer."
        case .win31: return "Windows 3.1 Program Manager: white client area, navy centered title, control-menu box, gray sizing frame, navy listbox selection."
        case .platinum: return "Mac OS 8 Platinum: light gray, pinstriped title with centered name, close box, radio buttons, striped blue progress bar."
        case .c64: return "Commodore 64 boot screen: dark blue screen inside a light blue border, uppercase blocky text, reverse-video cursor, READY."
        case .dos: return "Norton Commander on DOS: #0000AA blue, double-line cyan boxes, cyan selection bar, numbered function-key strip."
        case .handheld: return "Original Game Boy screen: four greens (#0F380F to #9BBC0F), LCD dot grid, RPG menu arrow and HP bar."
        case .nes8: return "NES-era adventure: black screen, white rounded double-line text boxes, red heart row, six-digit score."
        case .arcade: return "Early-80s maze cabinet: black field, double neon-blue rounded walls, pellets, red 1UP and white score."
        case .blocks: return "Game Boy/NES-era falling-blocks puzzle: dark well, beveled colored blocks, LINES and LEVEL counters."
        case .mega16: return "Mega Drive-era 16-bit: black and red, chrome gradient title, bold italic yellow SCORE / TIME labels."
        case .snes16: return "Super Nintendo-era RPG: gray console plastic, lavender buttons, blue gradient menu boxes with white rounded border."
        case .walkman: return "80s/90s cassette Walkman: charcoal body, orange-yellow sunset stripes, tape reels, mechanical counter."
        case .nokia: return "Nokia 3310-style LCD: green-gray backlight, dark pixels, signal bars, inverted menu row, Menu softkey."
        case .calculator: return "Solar school calculator: dark plastic, four solar cells, gray LCD, seven-segment digits with faint unlit segments."
        case .pocketpet: return "Tamagotchi-style egg toy: pastel pink shell, small gray LCD, original pixel pet, heart meter, three round buttons."
        case .fieldguide: return "Pokédex-style red handheld (original design): big blue lens, three LEDs, green screen, entry numbers."
        case .vhs: return "VCR on-screen display: bright blue screen, white blocky PLAY / SP, tape counter, faint scanlines."
        case .teletext: return "TV teletext page (Ch.1 style): black page, P100 header, yellow title, mosaic graphics, red/green/yellow/cyan keys."
        case .messenger: return "MSN/ICQ-era buddy list: sky-blue gradient title, rounded window, green online buddies, grouped list."
        case .amp: return "Winamp 2-era player skin: dark charcoal, gold pinstripe title, green time digits, kbps readout, seek bar."
        case .flash: return "2002 Flash intro site: dark gradient, sparkles, tiny pixel lettering, glossy orange pills, LOADING bar, skip intro."
        case .pitch94: return "FIFA 94-era 16-bit soccer: mown-stripe grass, white pitch lines, navy scoreboard with HOME/AWAY score and match clock."
        case .wantedcity: return "Original GTA-era top-down city: dark asphalt, dashed road, yellow mission arrow, big green $ cash, wanted stars, multiplier."
        case .lounge87: return "Leisure Suit Larry-era Sierra EGA adventure: blue screen, white menu bar, white message boxes with red border, Score: x of y."
        case .uhoh: return "ICQ 99/2000-era contact list: green title, white list grouped under Online, green flower for online, red for away."
        }
    }

    public var group: ThemeGroup {
        switch self {
        case .minesweeper, .rts, .win31, .platinum, .c64, .dos: return .desktop
        case .handheld, .nes8, .arcade, .blocks, .mega16, .snes16: return .consoles
        case .y2k, .walkman, .nokia, .calculator, .pocketpet, .fieldguide: return .gadgets
        case .lan, .vhs, .teletext, .messenger, .amp, .flash: return .screens
        case .pitch94, .wantedcity, .lounge87, .uhoh: return .hits
        }
    }

    /// Looks saved by older builds (SideQuest 95) map onto the new set, so an upgrade never
    /// drops back to an error or loses the user's choice entirely.
    public static func migrating(_ raw: String) -> ThemeID? {
        if let t = ThemeID(rawValue: raw) { return t }
        switch raw {
        case "win95", "sidequest", "quiet": return .minesweeper
        default: return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let t = ThemeID.migrating(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown theme \(raw)"))
        }
        self = t
    }
}

/// Saved panel position for one display, stored relative to that display's visible frame
/// so it survives resolution / dock changes.
public struct SavedPosition: Codable, Equatable {
    public var dx: Double   // panel minX - visibleFrame minX
    public var dyTop: Double // visibleFrame maxY - panel maxY (distance from top)

    public init(dx: Double, dyTop: Double) {
        self.dx = dx
        self.dyTop = dyTop
    }
}

/// Picker groups, so 24 themes stay findable.
public enum ThemeGroup: String, CaseIterable {
    case desktop, consoles, gadgets, screens, hits

    public var displayName: String {
        switch self {
        case .desktop: return "Desktop"
        case .consoles: return "Consoles"
        case .gadgets: return "Gadgets"
        case .screens: return "Screens & Net"
        case .hits: return "Hits"
        }
    }

    public var themes: [ThemeID] { ThemeID.allCases.filter { $0.group == self } }
}

public struct Settings: Codable, Equatable {
    public var alwaysOnTop = true
    public var positionLocked = false
    public var mode: ViewMode = .cards
    public var theme: ThemeID = .minesweeper
    /// Keyed by display ID (CGDirectDisplayID as string).
    public var positions: [String: SavedPosition] = [:]
    public var lastDisplay: String?
    /// Whole-panel zoom (text, buttons and art together). Always one of `PanelScale.steps`.
    public var scale: Double = PanelScale.normal
    /// Rolled up to the title bar only (movie, meeting). Stays floating; the view mode is kept for when it unrolls.
    public var rolledUp = false
    /// Off: the theme picker in edit mode shrinks to its swatch (picking once is usually enough). Still clickable.
    public var showThemePicker = true
    /// Panel width, separate from zoom: wider leaves more room for long titles. Always one of `PanelWidth.steps`.
    public var width: Double = PanelWidth.normal

    public init() {}
}

/// Panel width steps (multiples of the normal width). Text size does not change, only the room for it.
public enum PanelWidth {
    public static let normal = 1.0
    public static let steps: [Double] = [1.0, 1.25, 1.5, 2.0]

    public static func nearest(_ value: Double) -> Double {
        guard value.isFinite else { return normal }
        return steps.min { abs($0 - value) < abs($1 - value) } ?? normal
    }

    public static func label(_ value: Double) -> String {
        switch nearest(value) {
        case 1.25: return "Wide"
        case 1.5: return "Wider"
        case 2.0: return "Widest"
        default: return "Normal"
        }
    }
}

/// A finished quest, kept so the menu can show what got done and when.
public struct FinishedQuest: Codable, Equatable {
    public var title: String
    public var subgoal: String
    /// Seconds since 1970.
    public var finishedAt: Double

    public init(title: String, subgoal: String = "", finishedAt: Double) {
        self.title = title
        self.subgoal = subgoal
        self.finishedAt = finishedAt
    }
}

/// Panel zoom steps. Kept to a short list so every size is one that has been looked at.
public enum PanelScale {
    public static let normal = 1.0
    public static let steps: [Double] = [1.0, 1.15, 1.3, 1.5, 1.75, 2.0]

    /// Nearest allowed step, so a hand-edited or damaged value can't make the panel tiny or huge.
    public static func nearest(_ value: Double) -> Double {
        guard value.isFinite else { return normal }
        return steps.min { abs($0 - value) < abs($1 - value) } ?? normal
    }

    public static func larger(than value: Double) -> Double {
        let v = nearest(value)
        return steps.first { $0 > v } ?? v
    }

    public static func smaller(than value: Double) -> Double {
        let v = nearest(value)
        return steps.last { $0 < v } ?? v
    }

    public static func label(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}

/// Everything the app persists. Version field lets us migrate later.
public struct Board: Codable, Equatable {
    public static let maxQuests = 5
    public static let maxTitleLength = 80

    public var version = 1
    public var quests: [Quest] = []
    public var focusedID: UUID?
    public var completedCount = 0
    /// Finished quests, newest first, capped at `maxHistory`. Local only, like everything else.
    public var history: [FinishedQuest] = []
    public static let maxHistory = 200
    public var settings = Settings()

    public init() {}

    public var focused: Quest? { quests.first { $0.id == focusedID } }

    /// XP bars in the themes: every 5 finished quests is a level. Purely cosmetic.
    public static let questsPerLevel = 5
    public var xp: Int { completedCount * 100 }
    public var level: Int { completedCount / Board.questsPerLevel + 1 }
    public var levelProgress: Double { Double(completedCount % Board.questsPerLevel) / Double(Board.questsPerLevel) }
    public var canAdd: Bool { quests.count < Board.maxQuests }

    public static func clean(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
        return String(t.prefix(maxTitleLength))
    }

    /// Light cleaning for live typing: keeps spaces where the user is typing, drops newlines, caps length.
    /// Full trimming happens on add and on load (normalize).
    public static func draft(_ s: String) -> String {
        String(s.replacingOccurrences(of: "\n", with: " ").prefix(maxTitleLength))
    }

    /// Adds a quest. Returns nil when full or the title is empty.
    @discardableResult
    public mutating func add(title: String, subgoal: String = "") -> Quest? {
        let t = Board.clean(title)
        guard canAdd, !t.isEmpty else { return nil }
        let q = Quest(title: t, subgoal: Board.clean(subgoal))
        quests.append(q)
        if focusedID == nil { focusedID = q.id }
        return q
    }

    /// Renames a quest. Empty titles are rejected (keeps the old title).
    public mutating func rename(_ id: UUID, to title: String) {
        guard !Board.clean(title).isEmpty, let i = index(id) else { return }
        quests[i].title = Board.draft(title)
    }

    public mutating func setSubgoal(_ id: UUID, _ text: String) {
        guard let i = index(id) else { return }
        quests[i].subgoal = Board.draft(text)
    }

    public mutating func focus(_ id: UUID) {
        if index(id) != nil { focusedID = id }
    }

    /// Moves a quest up (-1) or down (+1).
    public mutating func move(_ id: UUID, by delta: Int) {
        guard let i = index(id) else { return }
        let j = i + delta
        guard quests.indices.contains(j) else { return }
        quests.swapAt(i, j)
    }

    /// Drops a quest without counting it (abandoned, not finished).
    public mutating func remove(_ id: UUID) {
        guard let i = index(id) else { return }
        quests.remove(at: i)
        if focusedID == id { focusedID = quests.first?.id }
    }

    /// Finishes (removes) a quest and counts it. Focus moves to the first remaining quest.
    public mutating func finish(_ id: UUID, at date: Date = Date()) {
        guard let i = index(id) else { return }
        let q = quests.remove(at: i)
        completedCount += 1
        history.insert(FinishedQuest(title: q.title, subgoal: q.subgoal, finishedAt: date.timeIntervalSince1970), at: 0)
        if history.count > Board.maxHistory { history.removeLast(history.count - Board.maxHistory) }
        if focusedID == id { focusedID = quests.first?.id }
    }

    /// Repairs anything a hand-edited or old file could break.
    public mutating func normalize() {
        var seen = Set<UUID>()
        quests = quests.filter { seen.insert($0.id).inserted }
        quests = quests.map { Quest(id: $0.id, title: Board.clean($0.title), subgoal: Board.clean($0.subgoal)) }
            .filter { !$0.title.isEmpty }
        if quests.count > Board.maxQuests { quests = Array(quests.prefix(Board.maxQuests)) }
        if focused == nil { focusedID = quests.first?.id }
        if completedCount < 0 { completedCount = 0 }
        history = history.map { FinishedQuest(title: Board.clean($0.title), subgoal: Board.clean($0.subgoal), finishedAt: $0.finishedAt) }
            .filter { !$0.title.isEmpty && $0.finishedAt.isFinite }
        if history.count > Board.maxHistory { history = Array(history.prefix(Board.maxHistory)) }
    }

    private func index(_ id: UUID) -> Int? { quests.firstIndex { $0.id == id } }
}

public enum TextDirection {
    /// True when the first strong character is Hebrew/Arabic. Used to align each line on its own.
    public static func isRTL(_ s: String) -> Bool {
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 0x0590...0x08FF, 0xFB1D...0xFDFF, 0xFE70...0xFEFF: return true
            case 0x41...0x5A, 0x61...0x7A, 0xC0...0x024F: return false
            default: continue
            }
        }
        return false
    }
}

public enum Quips {
    public static let finish = [
        "Quest complete! +100 XP",
        "Achievement unlocked: actually finished something",
        "Saved to floppy. Don't eject.",
        "It is now safe to turn off your computer. (Don't.)",
        "Level cleared. No cheat codes used.",
        "Rewind complete. Be kind.",
    ]
}

// Tolerant decoding: missing keys fall back to defaults, so older/partial files still load.
extension Settings {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        alwaysOnTop = try c.decodeIfPresent(Bool.self, forKey: .alwaysOnTop) ?? alwaysOnTop
        positionLocked = try c.decodeIfPresent(Bool.self, forKey: .positionLocked) ?? positionLocked
        mode = (try? c.decodeIfPresent(ViewMode.self, forKey: .mode)) ?? mode
        theme = (try? c.decodeIfPresent(ThemeID.self, forKey: .theme)) ?? theme
        positions = (try? c.decodeIfPresent([String: SavedPosition].self, forKey: .positions)) ?? [:]
        lastDisplay = try c.decodeIfPresent(String.self, forKey: .lastDisplay)
        scale = PanelScale.nearest((try? c.decodeIfPresent(Double.self, forKey: .scale)) ?? scale)
        rolledUp = (try? c.decodeIfPresent(Bool.self, forKey: .rolledUp)) ?? rolledUp
        showThemePicker = (try? c.decodeIfPresent(Bool.self, forKey: .showThemePicker)) ?? showThemePicker
        width = PanelWidth.nearest((try? c.decodeIfPresent(Double.self, forKey: .width)) ?? width)
    }
}

extension Board {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard c.contains(.quests) || c.contains(.version) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Not a Checkpoint save file"))
        }
        self.init()
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        quests = try c.decodeIfPresent([Quest].self, forKey: .quests) ?? []
        focusedID = try c.decodeIfPresent(UUID.self, forKey: .focusedID)
        completedCount = try c.decodeIfPresent(Int.self, forKey: .completedCount) ?? 0
        history = (try? c.decodeIfPresent([FinishedQuest].self, forKey: .history)) ?? []
        settings = (try? c.decodeIfPresent(Settings.self, forKey: .settings)) ?? Settings()
    }
}
