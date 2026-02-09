import SwiftUI
import AppKit

@main
struct PomoNotesApp: App {
    @StateObject private var timerManager = TimerManager()
    @StateObject private var sessionStore = SessionStore()
    @StateObject private var windowManager = WindowManager()

    var menuBarTitle: String {
        if timerManager.state == .idle {
            return "🍅"
        }
        let pauseStr = timerManager.state == .paused ? " ⏸" : ""
        return "🍅 \(timerManager.formattedCountdown)\(pauseStr)"
    }

    var body: some Scene {
        MenuBarExtra(menuBarTitle, content: {
            MenuBarView(
                timerManager: timerManager,
                sessionStore: sessionStore,
                windowManager: windowManager
            )
        })
        .menuBarExtraStyle(.window)
    }
}
