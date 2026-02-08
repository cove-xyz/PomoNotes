import AppKit
import SwiftUI

class WindowManager: ObservableObject {
    private var notesWindow: NSWindow?
    private var weeklyWindow: NSWindow?

    func openNotesWindow(timerManager: TimerManager, sessionStore: SessionStore, windowManager: WindowManager) {
        if let window = notesWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let contentView = NotesWindowView(
            timerManager: timerManager,
            sessionStore: sessionStore,
            windowManager: windowManager
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Pomodoro Session"
        window.contentView = NSHostingView(rootView: contentView)
        window.center()
        window.setFrameAutosaveName("NotesWindow")
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        notesWindow = window
    }

    func closeNotesWindow() {
        notesWindow?.close()
        notesWindow = nil
    }

    func openWeeklyWindow(sessionStore: SessionStore) {
        if let window = weeklyWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let contentView = WeeklyNotesView(sessionStore: sessionStore, windowManager: self)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Weekly Notes"
        window.contentView = NSHostingView(rootView: contentView)
        window.center()
        window.setFrameAutosaveName("WeeklyWindow")
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        weeklyWindow = window
    }

    func closeWeeklyWindow() {
        weeklyWindow?.close()
        weeklyWindow = nil
    }
}
