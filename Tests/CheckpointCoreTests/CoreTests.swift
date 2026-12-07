import Foundation
import CoreGraphics
import Testing
@testable import CheckpointCore

@Suite struct BoardTests {
    @Test func addCapsAtFiveAndRejectsEmpty() {
        var b = Board()
        #expect(b.add(title: "   ") == nil)
        for t in ["A", "B", "C", "D", "E"] { #expect(b.add(title: t) != nil) }
        #expect(b.add(title: "F") == nil)
        #expect(b.quests.map(\.title) == ["A", "B", "C", "D", "E"])
        #expect(b.focused?.title == "A")
    }

    @Test func editTrimsAndKeepsTitleOnEmpty() {
        var b = Board()
        let q = b.add(title: "  Ship deck \n")!
        #expect(b.quests[0].title == "Ship deck")
        b.rename(q.id, to: "")
        #expect(b.quests[0].title == "Ship deck")
        b.setSubgoal(q.id, "slide 3 ") // live typing keeps the trailing space
        #expect(b.quests[0].subgoal == "slide 3 ")
        b.normalize()                   // trimmed on load
        #expect(b.quests[0].subgoal == "slide 3")
        b.rename(q.id, to: String(repeating: "x", count: 200))
        #expect(b.quests[0].title.count == Board.maxTitleLength)
    }

    @Test func reorderAndFocus() {
        var b = Board()
        let a = b.add(title: "A")!, c = b.add(title: "C")!
        b.move(c.id, by: -1)
        #expect(b.quests.map(\.title) == ["C", "A"])
        b.move(c.id, by: -1) // already first: no-op
        #expect(b.quests.map(\.title) == ["C", "A"])
        b.focus(c.id)
        #expect(b.focusedID == c.id)
        b.focus(UUID()) // unknown id ignored
        #expect(b.focusedID == c.id)
        _ = a
    }

    @Test func finishMovesFocusAndCounts() {
        var b = Board()
        let a = b.add(title: "A")!, c = b.add(title: "C")!
        b.finish(a.id)
        #expect(b.completedCount == 1)
        #expect(b.focusedID == c.id)
        b.finish(c.id)
        #expect(b.focusedID == nil)
        #expect(b.canAdd)
        #expect(b.completedCount == 2)
    }

    @Test func removeDoesNotCount() {
        var b = Board()
        let a = b.add(title: "A")!
        b.remove(a.id)
        #expect(b.quests.isEmpty)
        #expect(b.completedCount == 0)
        #expect(b.focusedID == nil)
    }

    @Test func normalizeRepairsBadData() {
        var b = Board()
        let q = Quest(title: "A")
        b.quests = [q, q, Quest(title: "  "), Quest(title: "B"), Quest(title: "C"), Quest(title: "D"), Quest(title: "E"), Quest(title: "F")]
        b.focusedID = UUID()
        b.completedCount = -4
        b.normalize()
        #expect(b.quests.map(\.title) == ["A", "B", "C", "D", "E"])
        #expect(b.focusedID == q.id)
        #expect(b.completedCount == 0)
    }

    @Test func rtlDetection() {
        #expect(TextDirection.isRTL("לסיים את הדק"))
        #expect(TextDirection.isRTL("3. לסיים deck"))
        #expect(!TextDirection.isRTL("Ship deck לסיים"))
        #expect(!TextDirection.isRTL("123"))
    }
}

@Suite struct StoreTests {
    func tempStore() -> Store {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("cp-\(UUID().uuidString)")
        return Store(url: dir.appendingPathComponent("state.json"))
    }

    @Test func migratesLegacyFolderOnce() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("cp-mig-\(UUID().uuidString)")
        let old = base.appendingPathComponent("SideQuest95")
        try fm.createDirectory(at: old, withIntermediateDirectories: true)
        var b = Board()
        b.add(title: "Legacy quest")
        try Store(url: old.appendingPathComponent("state.json")).save(b)

        #expect(Store.migrateLegacyFolder(base: base) == true)
        #expect(!fm.fileExists(atPath: old.path))
        let (loaded, result) = Store(url: Store.defaultURL(base: base)).load()
        #expect(result == .loaded)
        #expect(loaded.quests.map(\.title) == ["Legacy quest"])
        #expect(Store.migrateLegacyFolder(base: base) == false)
    }

    @Test func migrationNeverOverwritesNewFolder() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("cp-mig-\(UUID().uuidString)")
        var oldBoard = Board(); oldBoard.add(title: "Old")
        var newBoard = Board(); newBoard.add(title: "New")
        try Store(url: base.appendingPathComponent("SideQuest95/state.json")).save(oldBoard)
        try Store(url: Store.defaultURL(base: base)).save(newBoard)

        #expect(Store.migrateLegacyFolder(base: base) == false)
        #expect(Store(url: Store.defaultURL(base: base)).load().0.quests.map(\.title) == ["New"])
        #expect(fm.fileExists(atPath: base.appendingPathComponent("SideQuest95/state.json").path))
    }

    @Test func roundTrip() throws {
        let s = tempStore()
        #expect(s.load().1 == .fresh)
        var b = Board()
        b.add(title: "פודקאסט", subgoal: "לערוך פתיח")
        b.add(title: "Deck")
        b.settings.alwaysOnTop = false
        b.settings.positions["1"] = SavedPosition(dx: 10, dyTop: 20)
        try s.save(b)
        let (loaded, result) = s.load()
        #expect(result == .loaded)
        #expect(loaded == b)
    }

    @Test func corruptFileIsMovedAsideNotDeleted() throws {
        let s = tempStore()
        try FileManager.default.createDirectory(at: s.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{not json".utf8).write(to: s.url)
        let (b, result) = s.load()
        #expect(b == Board())
        guard case .recovered(let backup) = result else { Issue.record("expected recovery"); return }
        #expect(FileManager.default.fileExists(atPath: backup.path))
        #expect(!FileManager.default.fileExists(atPath: s.url.path))
        // App keeps working after recovery
        try s.save(b)
        #expect(s.load().1 == .loaded)
    }

    @Test func partialFileLoadsWithDefaults() throws {
        let s = tempStore()
        try FileManager.default.createDirectory(at: s.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"quests":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"A","subgoal":""}]}"#.utf8).write(to: s.url)
        let (b, result) = s.load()
        #expect(result == .loaded)
        #expect(b.quests.count == 1)
        #expect(b.focused?.title == "A")
        #expect(b.settings.alwaysOnTop)
    }

    @Test func foreignJSONIsTreatedAsCorrupt() throws {
        let s = tempStore()
        try FileManager.default.createDirectory(at: s.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: s.url)
        guard case .recovered = s.load().1 else { Issue.record("{} should be backed up, not overwritten"); return }
    }

    @Test func secondCorruptionGetsItsOwnBackup() throws {
        let s = tempStore()
        let dir = s.url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("bad1".utf8).write(to: s.url); _ = s.load()
        try Data("bad2".utf8).write(to: s.url); _ = s.load()
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("state.corrupt-") }
        #expect(backups.count == 2)
    }

    @Test func unreadableFileIsReportedNotTreatedAsFresh() throws {
        let s = tempStore()
        try FileManager.default.createDirectory(at: s.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: s.url)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: s.url.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: s.url.path) }
        guard case .unreadable = s.load().1 else { Issue.record("expected unreadable"); return }
    }

    @Test func saveIsAtomicNoTempLeftovers() throws {
        let s = tempStore()
        for i in 0..<20 { var b = Board(); b.add(title: "Q\(i)"); try s.save(b) }
        let files = try FileManager.default.contentsOfDirectory(atPath: s.url.deletingLastPathComponent().path)
        #expect(files == ["state.json"])
    }
}

@Suite struct GeometryTests {
    // Laptop: 1512x982 with menu bar 33pt and dock 70pt at bottom
    let laptop = CGRect(x: 0, y: 70, width: 1512, height: 879)
    // External 4K-ish scaled display to the right
    let big = CGRect(x: 1512, y: -200, width: 2560, height: 1415)
    let size = CGSize(width: 320, height: 200)

    @Test func clampKeepsInsideVisibleFrame() {
        let f = PanelGeometry.clamp(CGRect(x: -50, y: 2000, width: 320, height: 200), to: laptop)
        #expect(f.minX == 0)
        #expect(f.maxY == laptop.maxY)
        #expect(laptop.contains(f))
    }

    @Test func clampShrinksOversizedPanel() {
        let f = PanelGeometry.clamp(CGRect(x: 0, y: 0, width: 4000, height: 4000), to: laptop)
        #expect(f == laptop)
    }

    @Test func snapNearEdgeOnly() {
        let near = PanelGeometry.snap(CGRect(x: 1512 - 320 - 5, y: 400, width: 320, height: 200), to: laptop)
        #expect(near.maxX == laptop.maxX - PanelGeometry.margin)
        #expect(near.minY == 400) // not near top/bottom: untouched
        let middle = CGRect(x: 600, y: 400, width: 320, height: 200)
        #expect(PanelGeometry.snap(middle, to: laptop) == middle)
    }

    @Test func lostPanelDetectedAfterDisplayRemoved() {
        let onBig = CGRect(x: 3000, y: 500, width: 320, height: 200)
        #expect(!PanelGeometry.isLost(onBig, visibleFrames: [laptop, big]))
        #expect(PanelGeometry.isLost(onBig, visibleFrames: [laptop]))
        #expect(PanelGeometry.bestScreen(for: onBig, visibleFrames: [laptop, big]) == 1)
        #expect(PanelGeometry.bestScreen(for: onBig, visibleFrames: [laptop]) == nil)
    }

    @Test func savedPositionSurvivesResolutionChange() {
        let f = CGRect(x: 2000, y: 900, width: 320, height: 200)
        let p = PanelGeometry.position(of: f, in: big)
        #expect(PanelGeometry.frame(size: size, at: p, in: big) == f)
        // Same display, smaller resolution: stays inside
        let smaller = CGRect(x: 1512, y: -200, width: 1280, height: 700)
        let g = PanelGeometry.frame(size: size, at: p, in: smaller)
        #expect(smaller.contains(g))
    }

    @Test func defaultIsTopRight() {
        let f = PanelGeometry.defaultFrame(size: size, in: laptop)
        #expect(f.maxX == laptop.maxX - PanelGeometry.margin)
        #expect(f.maxY == laptop.maxY - PanelGeometry.margin)
    }

    @Test func resizeKeepsTopLeft() {
        let f = CGRect(x: 100, y: 500, width: 320, height: 200)
        let g = PanelGeometry.resize(f, to: CGSize(width: 260, height: 80))
        #expect(g.minX == f.minX)
        #expect(g.maxY == f.maxY)
    }
}

@Suite struct ThemeTests {
    @Test func oldFileWithoutThemeGetsDefault() throws {
        let json = #"{"version":1,"quests":[{"id":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","title":"A","subgoal":""}],"settings":{"alwaysOnTop":false}}"#
        let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        #expect(b.settings.theme == .minesweeper)
        #expect(b.settings.alwaysOnTop == false)
        #expect(b.quests.count == 1)
    }

    @Test func unknownThemeFallsBackWithoutLosingQuests() throws {
        let json = #"{"version":1,"quests":[{"id":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","title":"A","subgoal":"s"}],"settings":{"theme":"vaporwave3000","mode":"compact"}}"#
        let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        #expect(b.settings.theme == .minesweeper)
        #expect(b.settings.mode == .compact)
        #expect(b.quests.first?.subgoal == "s")
    }

    @Test func themeRoundTripsThroughStore() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = Store(url: dir.appendingPathComponent("state.json"))
        for id in ThemeID.allCases {
            var b = Board()
            b.add(title: "פרק 96", subgoal: "step")
            b.settings.theme = id
            try store.save(b)
            let (loaded, result) = store.load()
            #expect(result == .loaded)
            #expect(loaded.settings.theme == id)
            #expect(loaded.quests == b.quests)
        }
    }

    @Test func oldThemeNamesMigrateWithoutLosingData() throws {
        for (old, new) in [("win95", ThemeID.minesweeper), ("sidequest", .minesweeper), ("quiet", .minesweeper)] {
            let json = #"{"version":1,"focusedID":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","completedCount":4,"quests":[{"id":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","title":"פרק 96","subgoal":"לסגור פתיח"}],"settings":{"theme":"\#(old)","mode":"compact","alwaysOnTop":false,"positionLocked":true,"lastDisplay":"1","positions":{"1":{"dx":12,"dyTop":40}}}}"#
            let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
            #expect(b.settings.theme == new)
            #expect(b.quests.first?.subgoal == "לסגור פתיח")
            #expect(b.focusedID == b.quests.first?.id)
            #expect(b.completedCount == 4)
            #expect(b.settings.mode == .compact && !b.settings.alwaysOnTop && b.settings.positionLocked)
            #expect(b.settings.positions["1"] == SavedPosition(dx: 12, dyTop: 40))
        }
    }
}

@Suite struct ThemeCatalogTests {
    @Test func twentyEightThemesInFiveGroups() {
        #expect(ThemeID.allCases.count == 28)
        for g in ThemeGroup.allCases where g != .hits { #expect(g.themes.count == 6, "\(g) has \(g.themes.count)") }
        #expect(ThemeGroup.hits.themes == [.pitch94, .wantedcity, .lounge87, .uhoh])
        #expect(Set(ThemeID.allCases.map(\.rawValue)).count == 28)
        #expect(Set(ThemeID.allCases.map(\.displayName)).count == 28)
        #expect(ThemeID.allCases.allSatisfy { !$0.displayName.isEmpty && $0.reference.count >= 40 })
    }

    @Test func savedNamesOfTheFirstFourNeverChange() {
        #expect(ThemeID.allCases.first == .minesweeper)
        for raw in ["minesweeper", "rts", "lan", "y2k"] { #expect(ThemeID(rawValue: raw) != nil) }
        #expect(Settings().theme == .minesweeper)
    }

    @Test func newThemeChoiceSurvivesSaveWithQuestsFocusAndPosition() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = Store(url: dir.appendingPathComponent("state.json"))
        var b = Board()
        let q = b.add(title: "פרק 96", subgoal: "לסגור פתיח")!
        b.add(title: "Deck", subgoal: "slide 4")
        b.focus(b.quests[1].id)
        b.completedCount = 7
        b.settings.theme = .teletext
        b.settings.positions["2"] = SavedPosition(dx: 30, dyTop: 12)
        b.settings.lastDisplay = "2"
        try store.save(b)
        let (loaded, result) = store.load()
        #expect(result == .loaded)
        #expect(loaded == b)
        #expect(loaded.quests.first?.id == q.id)
    }

    @Test func fileFromANewerBuildWithAnUnknownThemeKeepsEverythingElse() throws {
        let json = #"{"version":1,"focusedID":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","completedCount":9,"quests":[{"id":"8D1B6A4E-1C2B-4F7E-9C1A-1D2E3F4A5B6C","title":"A","subgoal":"s"}],"settings":{"theme":"vectrex","mode":"compact","positions":{"1":{"dx":1,"dyTop":2}}}}"#
        let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        #expect(b.settings.theme == .minesweeper)
        #expect(b.completedCount == 9 && b.focusedID == b.quests.first?.id)
        #expect(b.settings.positions["1"] == SavedPosition(dx: 1, dyTop: 2))
    }

    @Test func levelMath() {
        var b = Board()
        #expect(b.level == 1 && b.levelProgress == 0 && b.xp == 0)
        b.completedCount = 4
        #expect(b.level == 1 && b.levelProgress == 0.8 && b.xp == 400)
        b.completedCount = 5
        #expect(b.level == 2 && b.levelProgress == 0)
        b.completedCount = 12
        #expect(b.level == 3 && abs(b.levelProgress - 0.4) < 1e-9)
    }

    @Test func newSettingsDefaultWhenMissingFromOlderFiles() throws {
        let json = #"{"version":1,"quests":[],"settings":{"alwaysOnTop":false}}"#
        let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        #expect(b.settings.scale == PanelScale.normal && !b.settings.rolledUp && b.settings.showThemePicker)
    }

    @Test func newSettingsRoundTrip() throws {
        var b = Board()
        b.settings.scale = 1.5
        b.settings.rolledUp = true
        b.settings.showThemePicker = false
        let back = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(b))
        #expect(back.settings == b.settings)
    }

    @Test func finishingAQuestRecordsHistoryNewestFirst() throws {
        var b = Board()
        let a = b.add(title: "First", subgoal: "step")!, c = b.add(title: "שני")!
        b.finish(a.id, at: Date(timeIntervalSince1970: 100))
        b.finish(c.id, at: Date(timeIntervalSince1970: 200))
        #expect(b.history.map(\.title) == ["שני", "First"])
        #expect(b.history[1].subgoal == "step" && b.history[1].finishedAt == 100)
        let back = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(b))
        #expect(back.history == b.history)
        let d = b.add(title: "Dropped")!
        b.remove(d.id)
        #expect(b.history.count == 2)
    }

    @Test func historyIsCappedAndMissingInOlderFiles() throws {
        var b = Board()
        for i in 0..<(Board.maxHistory + 5) {
            let q = b.add(title: "Q\(i)")!
            b.finish(q.id, at: Date(timeIntervalSince1970: Double(i)))
        }
        #expect(b.history.count == Board.maxHistory && b.history.first?.title == "Q\(Board.maxHistory + 4)")
        let old = try JSONDecoder().decode(Board.self, from: Data(#"{"version":1,"quests":[],"completedCount":3}"#.utf8))
        #expect(old.history.isEmpty && old.completedCount == 3 && old.settings.width == PanelWidth.normal)
    }

    @Test func widthIsAlwaysAnAllowedStep() throws {
        for (raw, want) in [("0.1", 1.0), ("9", 2.0), ("1.3", 1.25), ("\"x\"", 1.0)] {
            let json = #"{"version":1,"quests":[],"settings":{"width":\#(raw)}}"#
            let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
            #expect(b.settings.width == want)
        }
    }

    @Test func scaleIsAlwaysAnAllowedStep() throws {
        for (raw, want) in [("0.01", 1.0), ("99", 2.0), ("1.27", 1.3), ("-3", 1.0), ("\"big\"", 1.0)] {
            let json = #"{"version":1,"quests":[],"settings":{"scale":\#(raw)}}"#
            let b = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
            #expect(b.settings.scale == want)
        }
        #expect(PanelScale.larger(than: 1.0) == 1.15 && PanelScale.larger(than: 2.0) == 2.0)
        #expect(PanelScale.smaller(than: 1.15) == 1.0 && PanelScale.smaller(than: 1.0) == 1.0)
        #expect(PanelScale.nearest(.nan) == 1.0 && PanelScale.label(1.15) == "115%")
    }
}
