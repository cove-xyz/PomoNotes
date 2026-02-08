import SwiftUI

struct NotesWindowView: View {
    @ObservedObject var timerManager: TimerManager
    @ObservedObject var sessionStore: SessionStore
    @ObservedObject var windowManager: WindowManager

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Session #\(timerManager.currentSessionNumber) today")
                    .font(.headline)

                Spacer()

                HStack(spacing: 4) {
                    if timerManager.state == .paused {
                        Image(systemName: "pause.fill")
                            .foregroundColor(.secondary)
                    }
                    Text(timerManager.formattedTime)
                        .font(.system(.headline, design: .monospaced))
                        .foregroundColor(timerManager.isOvertime ? .red : .primary)
                }
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // Notes text area
            TextEditor(text: $timerManager.currentNotes)
                .font(.body)
                .padding(8)
                .frame(minHeight: 150)

            Divider()

            // Footer with button
            HStack {
                if timerManager.state == .paused {
                    Button("Resume") {
                        timerManager.resume()
                    }
                    .buttonStyle(.bordered)
                } else if timerManager.state == .running {
                    Button("Pause") {
                        timerManager.pause()
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button("Finish Session") {
                    finishSession()
                }
                .buttonStyle(.borderedProminent)
                .disabled(timerManager.state == .idle)
            }
            .padding()
        }
        .frame(minWidth: 350, minHeight: 280)
    }

    private func finishSession() {
        if let session = timerManager.finishSession() {
            sessionStore.addSession(session)
        }
        windowManager.closeNotesWindow()
    }
}
