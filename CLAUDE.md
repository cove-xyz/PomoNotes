# PomoNotes

A lightweight macOS menu bar app for running Pomodoro sessions with note-taking.

## Tech Stack

- **SwiftUI** with AppKit integration for menu bar functionality
- **macOS 13.0+** minimum deployment target
- **Local storage**: JSON file at `~/Library/Application Support/PomoNotes/data.json`

## Project Structure

```
PomoNotes/
├── PomoNotes.xcodeproj/
└── PomoNotes/
    ├── PomoNotesApp.swift          # Main app entry, MenuBarExtra setup
    ├── Info.plist                   # LSUIElement=true (no dock icon)
    ├── Assets.xcassets/
    ├── Models/
    │   ├── Session.swift            # Session data model (Codable)
    │   └── SessionStore.swift       # JSON persistence, week calculations
    ├── Managers/
    │   ├── TimerManager.swift       # Timer state machine, pause/resume
    │   └── WindowManager.swift      # NSWindow management for notes/weekly views
    └── Views/
        ├── MenuBarView.swift        # Dropdown menu content
        ├── NotesWindowView.swift    # Floating notes window during sessions
        └── WeeklyNotesView.swift    # Weekly summary with navigation
```

## Build & Run

```bash
# Build
cd ~/coding/PomoNotes
xcodebuild -project PomoNotes.xcodeproj -scheme PomoNotes -configuration Debug build

# Run (after build)
open ~/Library/Developer/Xcode/DerivedData/PomoNotes-*/Build/Products/Debug/PomoNotes.app

# Or open in Xcode
open PomoNotes.xcodeproj
```

## Key Features

- **Menu bar icon**: 🍅 with timer display (red text after 25 min)
- **Sessions**: Count up from 0, no forced stop at 25 min
- **Notes window**: Auto-opens on session start, editable during session
- **Weekly view**: Navigate between weeks, copy notes to clipboard
- **Launch at Login**: Uses SMAppService (macOS 13+)
- **Quit confirmation**: Warns if session is active

## Data Model

```json
{
  "sessions": [
    {
      "id": "uuid",
      "date": "2025-01-27",
      "sessionNumber": 3,
      "startTime": "2025-01-27T14:30:00Z",
      "endTime": "2025-01-27T14:57:15Z",
      "durationSeconds": 1635,
      "notes": "Worked on quarterly report"
    }
  ]
}
```

## Architecture Notes

- `TimerManager`: ObservableObject with `.idle`, `.running`, `.paused` states
- `SessionStore`: Handles JSON read/write, week range calculations (Mon-Sun)
- `WindowManager`: Creates/manages NSWindow instances for SwiftUI views
- Week calculation uses `Calendar(identifier: .gregorian)` with `firstWeekday = 2` (Monday)

## Future Considerations

- Data model designed for Google Drive sync compatibility
- No sound/notifications at 25 min (intentional)
- No editing of past session notes in v1
