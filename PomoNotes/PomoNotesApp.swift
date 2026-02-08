import SwiftUI
import AppKit

@main
struct PomoNotesApp: App {
    @StateObject private var timerManager = TimerManager()
    @StateObject private var sessionStore = SessionStore()
    @StateObject private var windowManager = WindowManager()

    var body: some Scene {
        MenuBarExtra(content: {
            MenuBarView(
                timerManager: timerManager,
                sessionStore: sessionStore,
                windowManager: windowManager
            )
        }, label: {
            HStack(spacing: 4) {
                Text("🍅")
                if timerManager.state != .idle {
                    Text(timerManager.formattedTime)
                        .monospacedDigit()
                        .foregroundColor(timerManager.isOvertime ? .red : (timerManager.state == .paused ? .secondary : .primary))
                    if timerManager.state == .paused {
                        Text("⏸")
                    }
                }
            }
        })
        .menuBarExtraStyle(.window)
    }
}
