import SwiftUI

struct WeeklyNotesView: View {
    @ObservedObject var sessionStore: SessionStore
    @ObservedObject var windowManager: WindowManager
    @State private var copyButtonText = "Copy Week's Notes"
    @State private var weekOffset: Int = 0 // 0 = current week, -1 = last week, etc.

    private var weekSessions: [Session] {
        sessionStore.getSessionsForWeek(offset: weekOffset)
    }

    private var sessionsByDay: [(date: String, displayDate: String, sessions: [Session])] {
        let grouped = Dictionary(grouping: weekSessions) { $0.date }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        let displayFormatter = DateFormatter()
        displayFormatter.dateFormat = "EEEE, MMM d"

        return grouped.keys.sorted().compactMap { dateString -> (String, String, [Session])? in
            guard let date = formatter.date(from: dateString) else { return nil }
            let displayDate = displayFormatter.string(from: date)
            let sessions = grouped[dateString]?.sorted { $0.sessionNumber < $1.sessionNumber } ?? []
            return (dateString, displayDate, sessions)
        }
    }

    private var weekRangeString: String {
        guard let range = sessionStore.getWeekRange(offset: weekOffset) else { return "This Week" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return "\(formatter.string(from: range.start)) – \(formatter.string(from: range.end))"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: { weekOffset -= 1 }) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.borderless)

                Spacer()

                VStack(spacing: 2) {
                    Text("Week of \(weekRangeString)")
                        .font(.headline)
                    Text("\(weekSessions.count) sessions")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: { weekOffset += 1 }) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.borderless)
                .disabled(weekOffset >= 0)
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // Sessions list
            if weekSessions.isEmpty {
                VStack {
                    Spacer()
                    Text("No sessions this week")
                        .foregroundColor(.secondary)
                        .font(.title3)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        ForEach(sessionsByDay, id: \.date) { day in
                            VStack(alignment: .leading, spacing: 8) {
                                // Day header
                                Text("\(day.displayDate) (\(day.sessions.count) sessions)")
                                    .font(.headline)

                                Divider()

                                // Sessions for this day
                                ForEach(day.sessions) { session in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Session \(session.sessionNumber) (\(session.formattedDuration))")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)

                                        if !session.notes.isEmpty {
                                            Text(session.notes)
                                                .font(.body)
                                        } else {
                                            Text("No notes")
                                                .font(.body)
                                                .italic()
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                    .padding(.leading, 8)
                                }
                            }
                            .padding(.bottom, 8)
                        }
                    }
                    .padding()
                }
            }

            Divider()

            // Footer
            HStack {
                Button(copyButtonText) {
                    copyWeekNotes()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Close") {
                    windowManager.closeWeeklyWindow()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(minWidth: 450, minHeight: 400)
        .onAppear {
            sessionStore.loadSessions()
        }
    }

    private func copyWeekNotes() {
        let text = generateCopyText()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        copyButtonText = "Copied!"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            copyButtonText = "Copy Week's Notes"
        }
    }

    private func generateCopyText() -> String {
        var lines: [String] = []

        lines.append("Week of \(weekRangeString) | \(weekSessions.count) sessions")
        lines.append("")

        for day in sessionsByDay {
            lines.append("\(day.displayDate) (\(day.sessions.count) sessions)")

            for session in day.sessions {
                let notes = session.notes.isEmpty ? "No notes" : session.notes
                lines.append("- Session \(session.sessionNumber) (\(session.formattedDuration)): \(notes)")
            }

            lines.append("")
        }

        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
