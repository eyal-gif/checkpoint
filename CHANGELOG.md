# Changelog

## Unreleased

- History: the menu lists finished quests (newest first, by day, with the time). "Clear History" (confirmed in the menu) empties it; the score stays. Kept locally in the same save file, up to 200.
- Width: the menu can make the panel wider (Normal, Wide, Wider, Widest) without changing text size.
- Fixed: with a Hebrew keyboard, typing a time such as "20:00" was drawn as "2000:" (the saved text was right).
- **Size**: zoom the whole panel (text, buttons, art) from 100% to 200%. `A−` / `A+` in edit mode, ⌘− / ⌘+, or menu bar > Size.
- **Minimize to the title bar** (⌘M, or menu bar > Title Bar Only) for a movie or a meeting. It keeps floating,
  and editing or a notice always shows in full.
- **Compact shows every quest**, one line each; the focused one also shows its next step. Click a row to focus it
  (this replaces the ⇅ button). It used to show only the focused quest.
- The title bar has one button per layout (all quests, compact, minimized) instead of a single toggle; the current
  layout is shown pressed.
- **Hover descriptions on every button.** System tooltips only appear while an app is active and Checkpoint never
  activates, so they never showed. Hints are now drawn by the app in a small click-through panel.
- The theme picker in edit mode can shrink to its small icon once you've chosen ("Shrink picker to icon").
  Clicking the icon opens the gallery again.

## 0.4.0 (2026-12-06)

- **Hits** theme group, 4 new themes (28 total): Pitch 94 (16-bit soccer), Wanted City (top-down crime city),
  Lounge Lizard 87 (80s EGA adventure), Uh-Oh! Pager (ICQ-style contact list). Original names and art, drawn in code.
- New building blocks: mown-grass backdrop, road band, scoreboard / wanted-stars / adventure-score / pager status strips.
- Pixel font gains `$` and `'`.
- Prepared for open source: MIT license, contributing guide, CI, bundle id overridable with `CP_BUNDLE_ID`.

## 0.3.0 (2026-10-28)

- **24 themes** (the 4 from 0.2.0 unchanged, plus 20 new), in four groups: Desktop · Consoles · Gadgets · Screens & Net.
  Each changes the frame, title bar, buttons, focus style, pixel icons and status strip, not just colors.
- Theme picker in edit mode: group tabs plus a grid of live mini previews. Also menu bar > Theme.
- XP levels: every 5 finished quests is a level. Cosmetic only.
- Quest text always uses proportional fonts (a monospaced fallback spreads Hebrew letters apart).
- Headless check judges every theme (loads, all fields, valid art, WCAG contrast) and the caret on selection bars.

## 0.2.0 (2026-10-28)

- Renamed SideQuest 95 to **Checkpoint**. Old theme names (`win95`, `sidequest`, `quiet`) open as Minesweeper 95.
  The old `~/Library/Application Support/SideQuest95` folder is moved to `Checkpoint` once (never overwrites).
- Four themes: Minesweeper 95, Strategy 98, LAN Party HUD, Y2K MP3 Player.
- Fixed: changing a live text field's alignment ended the edit after one Hebrew character. Alignment is frozen while typing.
- Headless check (no window, temp data) that types into the real fields with the fix on (must pass) and off (must break).
