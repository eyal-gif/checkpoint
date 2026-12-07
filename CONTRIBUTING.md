# Contributing to Checkpoint

Thanks for helping. Checkpoint is small on purpose: a focus panel that stays out of your way. Please keep changes in
that spirit.

## Ground rules

- **Local only.** No network calls, accounts, analytics or telemetry. PRs that add any will be declined.
- **Never steal focus.** The panel is a non-activating `NSPanel`. Don't activate the app or make it frontmost.
- **Original art only.** No images, sprites, fonts, logos or sounds copied from other products. Everything is drawn
  in code (`PixelArt`, `PixelFont`, shapes). Theme *names* must be original too; real product names may appear only
  in `ThemeID.reference` as a description of the inspiration.
- **Hebrew / RTL must keep working.** Quest text stays in proportional system fonts.
- **Saved values never change.** `ThemeID` raw values are written to users' state files. Add new cases, don't rename.

## Setup

macOS 14+, Swift 5.10+ (Xcode or Command Line Tools).

```bash
scripts/test.sh                 # unit tests (CheckpointCore)
scripts/build_app.sh            # builds build/next/Checkpoint.app
CP_OUT=/tmp/cp build/next/Checkpoint.app/Contents/MacOS/Checkpoint --headless-check
```

`--headless-check` must end with no `FAIL` lines. It uses a temporary state file and no window, so it never touches
your real quests. To try the app with throwaway data, run the binary directly (quit your normal copy first):
`CP_STATE=$(mktemp -d)/state.json build/next/Checkpoint.app/Contents/MacOS/Checkpoint`.

## Project layout

| Path | What |
|---|---|
| `Sources/CheckpointCore/` | Model, storage, panel geometry. No AppKit, fully unit-tested. `ThemeID` and groups live in `Model.swift`. |
| `Sources/Checkpoint/Theme.swift` | `Palette` (all style knobs), the original 4 themes, button and frame styles. |
| `Sources/Checkpoint/Themes20.swift`, `ThemesHits.swift` | Later themes and their pixel art. |
| `Sources/Checkpoint/Retro.swift` | Pixel font, seven-segment digits, XP bar, title decor, bands, backdrops. |
| `Sources/Checkpoint/StatusViews.swift` | The bottom strip, one style per theme. |
| `Sources/Checkpoint/Hints.swift` | Hover descriptions (system tooltips never show in an app that doesn't activate). |
| `Sources/Checkpoint/EditorLayoutFix.swift` | Keeps punctuation typed on a Hebrew keyboard from being drawn out of place. |
| `Sources/Checkpoint/HeadlessCheck.swift` | Automated checks: theme integrity, contrast, typing, snapshots. |
| `Tests/CheckpointCoreTests/` | Unit tests. |

## Adding a theme

1. Add a case to `ThemeID` in `Sources/CheckpointCore/Model.swift`, with `displayName`, `reference` (40+ chars, what
   it's built against) and `group`.
2. Add a `static let` palette (see `ThemesHits.swift` for compact examples) and map it in `Palette.of(_:)`.
3. Reuse an existing `StatusStyle`, `Band`, `Backdrop` and `Decor` where you can. Add new ones only if the theme needs them.
4. Update the theme counts in `Tests/CheckpointCoreTests/CoreTests.swift`.
5. Run `scripts/test.sh` and the headless check. Contrast must reach 4.5:1 for text (3:1 for secondary text and
   pixel titles). Look at the snapshots it writes (`cards`, `compact`, `compact-hebrew`, `edit`, `picker`).
6. Attach the `cards.png` snapshot to your PR.

## Pull requests

- One topic per PR. Describe what changed and how you checked it.
- Include test output (`scripts/test.sh`) and, for UI changes, before/after snapshots.
- Add a line to `CHANGELOG.md`.

## Reporting bugs

Open an issue with your macOS version, the theme, what you did, what you expected and what happened.
A screenshot helps. Don't paste the contents of your `state.json` if it holds anything private.
