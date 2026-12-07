# Checkpoint

**Three quests. One next step each. Without opening another 95 windows.**

A tiny floating panel for macOS that shows the 0–5 things you're working on and the *one* next step for each.
It stays on top, never steals focus from the app you're in, and comes in 28 retro themes.

![Checkpoint, Minesweeper 95 theme](docs/hero.png)

- **Local only.** No server, no account, no telemetry, no sync, no timers, no notifications, no login item.
- **Never steals focus.** It's a non-activating panel: clicking it doesn't pull you out of your editor or browser.
- **Hebrew / RTL aware.** Each line aligns by its own text direction, and times like 20:00 type correctly on a Hebrew keyboard.
- **28 themes**, all drawn in code. No images or assets copied from anywhere.

## Requirements

- macOS 14 (Sonoma) or later
- Swift 5.10+ — Xcode **or** just the Command Line Tools (`xcode-select --install`)

## Build and run

```bash
git clone https://github.com/eyal-gif/checkpoint.git
cd checkpoint
scripts/test.sh          # unit tests (model, storage, geometry)
scripts/build_app.sh     # -> build/next/Checkpoint.app (ad-hoc local signature)
open build/next/Checkpoint.app
```

The app is signed ad-hoc for your own Mac. It isn't notarized, so it's meant to be built from source, not downloaded
as a binary. To use your own bundle id: `CP_BUNDLE_ID=com.you.checkpoint scripts/build_app.sh`.

Your data lives in `~/Library/Application Support/Checkpoint/state.json`: quests, settings and the history of
finished quests (the latest 200). That's all it writes.

## Using it

### Menu bar flag icon

| Item | What it does |
|---|---|
| Show / Hide Panel | Shows or hides the floating panel. |
| Edit Quests… | Opens edit mode. |
| Always on Top · Lock Position | Keep the panel above other windows · stop it from being dragged. |
| Compact Mode · Title Bar Only | The same layouts as the title bar buttons (see below). |
| Size | Zooms the whole panel, text and buttons together: 100%, 115%, 130%, 150%, 175%, 200%. |
| Width | Makes the panel wider without changing text size: Normal, Wide, Wider, Widest. |
| Bring Panel Here | Moves the panel to the screen the pointer is on. |
| Theme | All 28 themes, by group. |
| History | Finished quests, newest first, grouped by day with the time. "Clear History" empties the list (the score stays). |
| Quit Checkpoint | Saves and quits. |

### Title bar

Drag it to move the panel; double-click it to switch between all quests and compact. Buttons, left to right:

- 📌 always on top · 🔒 lock position · ✎ edit (⌘E)
- Three layout buttons; the current one looks pressed:
  - **All quests**: every quest as a card, with an editable next step.
  - **Compact** (⌘.): every quest on one line; only the focused one also shows its next step. Click a row to focus it.
  - **Minimize** (⌘M): only the title bar is left, still floating. For a movie or a meeting.
- `×` hide (⌘W). Bring it back from the menu bar icon.

**Hover** over any button for a moment to read what it does.

### Quests

- **Cards**: click a card or its marker to focus it. Type the next tiny step in the ↳ line.
- **✓** finishes the quest: +100 XP (every 5 is a level) and it goes into History.
- **Edit (⌘E)**: rename, set the sub-goal, ▲▼ reorder, ✕ drop without XP or history, add up to 5 quests,
  `A−`/`A+` for size, and the theme picker. The picker can shrink to its small swatch once you've chosen.

### Keys (while the panel has keyboard focus)

| Key | Action |
|---|---|
| ⌘E | Edit |
| ⌘. | All quests ↔ compact |
| ⌘M | Minimize to the title bar and back |
| ⌘1–5 | Focus quest 1–5 |
| ⌘N | New quest |
| ⌘W | Hide |
| Esc / ⌘↩ | Done |
| ⌘− / ⌘+ | Smaller / larger (in edit mode) |
| ⌘X ⌘C ⌘V ⌘A ⌘Z | The usual editing keys, in text fields |

## Themes

Five groups, picked from edit mode (theme button at the bottom) or menu bar > Theme:

| Group | Themes |
|---|---|
| Desktop | Minesweeper 95 · Strategy 98 · Program Manager 3.1 · Platinum 8 · Basic 64 · Blue Commander |
| Consoles | Pocket Green · 8-Bit Quest · Maze Arcade · Falling Blocks · 16-Bit Blast · Pastel 16 |
| Gadgets | Y2K MP3 Player · Cassette Walk · Brick Phone · Solar Calculator · Pocket Pet · Field Guide |
| Screens & Net | LAN Party HUD · VHS Play · Teletext P100 · Buddy List · Amp Skin · Flash Intro 2002 |
| Hits | Pitch 94 · Wanted City · Lounge Lizard 87 · Uh-Oh! Pager |

![All themes](docs/themes.png)

Each theme changes the frame, title bar, buttons, focus style, pixel icons and the status strip, not just colors.
Want to add one? See [CONTRIBUTING.md](CONTRIBUTING.md#adding-a-theme).

## Behaviour and limits (honest version)

- **Focus**: showing the panel, clicking it, or pressing ✓ doesn't bring the app forward. Clicking a text field takes
  the keyboard (needed to type), but the app you're in stays frontmost. Enter, Done, or Esc hands the keyboard back.
- **Screens**: position is remembered per display, relative to its visible area. The panel stays on-screen and snaps
  to edges within 18pt. If a display disappears, it moves to one that's there. "Bring Panel Here" is the manual rescue.
- **Size and width**: zoom scales the drawn panel, so pixel art gets softer above 100%. Height always follows the content.
- **History** is a plain list in the save file. Quests finished before this feature existed were never recorded.
- **Spaces and full screen**: the panel joins all Spaces and may sit beside full-screen apps. macOS has the final say,
  so there's no promise it overlays every full-screen app or game.

## Testing

```bash
scripts/test.sh                                   # unit tests
CP_OUT=$PWD/evidence build/next/Checkpoint.app/Contents/MacOS/Checkpoint --headless-check
```

The headless check runs with no window, no menu bar item and a temporary data file, so it's safe while you work.
It loads every theme, checks WCAG contrast for its text pairs, types English and Hebrew into the real fields, and
writes snapshots per theme into `$CP_OUT`. `scripts/ui_test.sh` drives the built app with real events (more invasive).

## Contributing

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first. Changes are listed in
[CHANGELOG.md](CHANGELOG.md).

## License and trademarks

[MIT](LICENSE).

Checkpoint is an independent fan project. The themes are original designs, drawn in code, that recall the *style* of
old software, games and gadgets. Product names mentioned in theme descriptions (Windows, Mac OS, Commodore 64,
Game Boy, FIFA, Grand Theft Auto, Leisure Suit Larry, ICQ, MSN, Winamp, Nokia, Tamagotchi, Pokédex and others) are
trademarks of their owners and are used only to describe the inspiration. This project isn't affiliated with or
endorsed by any of them.
