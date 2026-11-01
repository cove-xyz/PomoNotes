# PomoNotes

macOS menu bar focus timer with a running notes log and a weekly review.
v2 (2026-10-31) is a from-scratch rewrite of the v1 Xcode/SwiftUI app.

## Build

```bash
./build.sh            # → build/PomoNotes.app
./build.sh install    # → ~/Applications/PomoNotes.app, relaunches it
```

There's no Xcode project. `build.sh` calls `swiftc` from the Command Line Tools
against the **macOS 26.5 SDK**, on purpose. In the 27 SDK, SwiftUI's `@State`
is a macro, and the CLT don't ship SwiftUI's macro plugin. The installed Xcode
is 16.2, which is too old for either SDK. So don't use `@Observable`,
`#Preview` or any other macro. Use `ObservableObject` and `@Published`.

`PomoNotes --snapshot <dir>` renders the popover (idle and running), the week
view and the menu bar rings to PNGs from a *copy* of the data in `<dir>/data/`.
Use it to check UI changes. The real screen is often locked during agent
sessions.

## Files

| | |
|---|---|
| `Sources/Store.swift` | `Session` (v1-compatible), `ActiveSession`, persistence, week math |
| `Sources/App.swift` | status item and ring glyph, popover, week window, sleep/lock handling, ⌃⌥P hotkey |
| `Sources/PopoverView.swift` | idle and running UI, log a past session, settings menu |
| `Sources/WeekView.swift` | weekly review: day bars, editable notes, delete, Copy Week |
| `Sources/Snapshot.swift` | `--snapshot` renderer |
| `scripts/make-icon.swift` | regenerates `Resources/AppIcon.icns` |

## Data

`~/Library/Application Support/PomoNotes/`
- `data.json`: finished sessions. The key names are v1's and must stay that way
  (`id, date, sessionNumber, startTime, endTime, durationSeconds, notes`). If the
  file can't be decoded, it's copied to `data.unreadable-<ts>.json` before
  anything writes to it.
- `active.json`: the session in progress, saved on every change. Elapsed time
  is `banked` plus (now − `runningSince`), never a tick count. A 15s heartbeat
  (`lastSeen`) means a session restored after a quit or crash only counts time
  up to the last heartbeat, and it comes back paused.
- `data.v1-backup-2026-10-31.json`: a copy taken before v2 first ran.

## Behaviour decisions

- Sessions count up past the focus length (default 25 min, set in the ⋯ menu).
  Past the target, the menu bar shows `+m:ss` in red. There's **no sound or
  notification** at the target. That's intentional and carried over from v1.
- Sleep or a locked screen pauses the session automatically. On wake or unlock,
  the popover opens so you can resume or finish.
- Weeks run Monday–Sunday (`Store.calendar`, `firstWeekday = 2`).
- Drag the popover off the menu bar to detach it as a floating notes window.
