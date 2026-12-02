# PomoNotes

A focus timer that lives in the menu bar and keeps a log of what you did in
each session.

<p>
  <img src="docs/running.png" width="330" alt="A focus session in progress, with notes">
  <img src="docs/week.png" width="330" alt="Weekly review: a bar per day and every session's notes">
</p>

Native Swift (AppKit + SwiftUI), no dependencies, built with the Command Line Tools.

- **Click the ring (or press ⌃⌥P anywhere), then Start Focus.** A ring fills in
  the menu bar and the countdown sits beside it. When you reach the focus
  length, it keeps counting up in red. Nothing beeps.
- **Type notes as you go.** The popover's notes field is your log for the
  session. ⌘↩ finishes and saves it. Drag the popover away from the menu bar
  if you want it to stay open as a small floating window.
- **It can't lose a session.** Notes and time are saved continuously. If you
  quit, crash or restart, the session comes back paused. Sleep or locking your
  screen pauses it automatically, and the popover opens when you come back.
- **Weekly review (⌘W).** You get a bar for each day, every session with its
  notes (click to edit, hover to delete), and *Copy Week* for a plain-text
  summary to paste into Slack or a doc.
- **Log Past Session** records time you didn't run the timer for.

## Install

```bash
./build.sh install
```

It needs macOS 14 or later and the Command Line Tools. The first launch adds
it to Login Items. Turn that off in the ⋯ menu.

Data lives in `~/Library/Application Support/PomoNotes/data.json`, in the
same format as v1.

## License

MIT. See [LICENSE](LICENSE).
