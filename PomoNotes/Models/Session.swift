import Foundation

struct Session: Codable, Identifiable {
    let id: UUID
    let date: String // "2025-01-27" format
    let sessionNumber: Int
    let startTime: Date
    var endTime: Date?
    var durationSeconds: Int?
    var notes: String

    init(id: UUID = UUID(), date: String, sessionNumber: Int, startTime: Date, notes: String = "") {
        self.id = id
        self.date = date
        self.sessionNumber = sessionNumber
        self.startTime = startTime
        self.notes = notes
    }

    var formattedDuration: String {
        guard let duration = durationSeconds else { return "00:00" }
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct SessionData: Codable {
    var sessions: [Session]

    init(sessions: [Session] = []) {
        self.sessions = sessions
    }
}
