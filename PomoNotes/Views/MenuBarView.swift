import SwiftUI
import ServiceManagement

struct MenuBarView: View {
    @ObservedObject var timerManager: TimerManager
    @ObservedObject var sessionStore: SessionStore
    @ObservedObject var windowManager: WindowManager
    @Environment(\.dismiss) private var dismiss
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var showLogSession = false
    @State private var logMinutes = ""
    @State private var logNotes = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if timerManager.state != .idle {
                // Active session info
                HStack {
                    Text("Session #\(timerManager.currentSessionNumber)")
                    Spacer()
                    Text(timerManager.formattedTime)
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(timerManager.isOvertime ? .red : .primary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                Divider()

                // Pause/Resume button
                Button(action: {
                    if timerManager.state == .paused {
                        timerManager.resume()
                    } else {
                        timerManager.pause()
                    }
                }) {
                    Text(timerManager.state == .paused ? "Resume" : "Pause")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

                // Finish Session button
                Button(action: {
                    if let session = timerManager.finishSession() {
                        sessionStore.addSession(session)
                    }
                    windowManager.closeNotesWindow()
                }) {
                    Text("Finish Session")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

                // Open Notes Window
                Button(action: {
                    windowManager.openNotesWindow(
                        timerManager: timerManager,
                        sessionStore: sessionStore,
                        windowManager: windowManager
                    )
                }) {
                    Text("Open Notes Window")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

            } else {
                // Idle state - Start Session button
                Button(action: {
                    startNewSession()
                }) {
                    Text("Start Session")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)

                // Log Session button / inline form
                if showLogSession {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Minutes", text: $logMinutes)
                            .textFieldStyle(.roundedBorder)
                        TextField("Notes (optional)", text: $logNotes)
                            .textFieldStyle(.roundedBorder)
                        HStack {
                            Button("Save") {
                                saveLoggedSession()
                            }
                            .disabled(Int(logMinutes) == nil || Int(logMinutes)! <= 0)
                            Button("Cancel") {
                                showLogSession = false
                                logMinutes = ""
                                logNotes = ""
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                } else {
                    Button(action: {
                        showLogSession = true
                    }) {
                        Text("Log Session")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }

            // View This Week's Notes
            Button(action: {
                windowManager.openWeeklyWindow(sessionStore: sessionStore)
            }) {
                Text("View This Week's Notes")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            // Launch at Login toggle
            Button(action: {
                toggleLaunchAtLogin()
            }) {
                HStack {
                    Text("Launch at Login")
                    Spacer()
                    if launchAtLogin {
                        Image(systemName: "checkmark")
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider()

            // Quit button
            Button(action: {
                if timerManager.state != .idle {
                    // Show confirmation
                    let alert = NSAlert()
                    alert.messageText = "Session in progress"
                    alert.informativeText = "Quit anyway? Your current session will be discarded."
                    alert.alertStyle = .warning
                    alert.addButton(withTitle: "Quit")
                    alert.addButton(withTitle: "Cancel")

                    if alert.runModal() == .alertFirstButtonReturn {
                        timerManager.discardSession()
                        NSApplication.shared.terminate(nil)
                    }
                } else {
                    NSApplication.shared.terminate(nil)
                }
            }) {
                Text("Quit")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .padding(.vertical, 8)
        .frame(width: 200)
    }

    private func saveLoggedSession() {
        guard let minutes = Int(logMinutes), minutes > 0 else { return }

        let now = Date()
        let durationSeconds = minutes * 60
        let startTime = now.addingTimeInterval(TimeInterval(-durationSeconds))
        let sessionNumber = sessionStore.getSessionCountForToday() + 1

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: now)

        var session = Session(date: dateString, sessionNumber: sessionNumber, startTime: startTime, notes: logNotes)
        session.endTime = now
        session.durationSeconds = durationSeconds

        sessionStore.addSession(session)

        showLogSession = false
        logMinutes = ""
        logNotes = ""
    }

    private func startNewSession() {
        let sessionNumber = sessionStore.getSessionCountForToday() + 1
        timerManager.startSession(sessionNumber: sessionNumber)
        windowManager.openNotesWindow(
            timerManager: timerManager,
            sessionStore: sessionStore,
            windowManager: windowManager
        )
    }

    private func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            print("Failed to toggle launch at login: \(error)")
        }
    }
}
