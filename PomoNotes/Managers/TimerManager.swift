import Foundation
import Combine

enum TimerState {
    case idle
    case running
    case paused
}

class TimerManager: ObservableObject {
    @Published var state: TimerState = .idle
    @Published var elapsedSeconds: Int = 0
    @Published var currentNotes: String = ""
    @Published var currentSessionNumber: Int = 1

    private var timer: Timer?
    private var sessionStartTime: Date?
    private var pausedElapsed: Int = 0

    let pomodoroLimit = 25 * 60 // 25 minutes in seconds

    var isOvertime: Bool {
        elapsedSeconds >= pomodoroLimit
    }

    var formattedTime: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    var formattedCountdown: String {
        if isOvertime {
            let over = elapsedSeconds - pomodoroLimit
            let minutes = over / 60
            let seconds = over % 60
            return String(format: "+%d:%02d", minutes, seconds)
        } else {
            let remaining = pomodoroLimit - elapsedSeconds
            let minutes = remaining / 60
            let seconds = remaining % 60
            return String(format: "%d:%02d", minutes, seconds)
        }
    }


    func startSession(sessionNumber: Int) {
        state = .running
        elapsedSeconds = 0
        pausedElapsed = 0
        currentNotes = ""
        currentSessionNumber = sessionNumber
        sessionStartTime = Date()

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.elapsedSeconds += 1
        }
    }

    func pause() {
        guard state == .running else { return }
        state = .paused
        pausedElapsed = elapsedSeconds
        timer?.invalidate()
        timer = nil
    }

    func resume() {
        guard state == .paused else { return }
        state = .running

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.elapsedSeconds += 1
        }
    }

    func finishSession() -> Session? {
        timer?.invalidate()
        timer = nil

        guard let startTime = sessionStartTime else {
            reset()
            return nil
        }

        let endTime = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: startTime)

        var session = Session(
            date: dateString,
            sessionNumber: currentSessionNumber,
            startTime: startTime,
            notes: currentNotes
        )
        session.endTime = endTime
        session.durationSeconds = elapsedSeconds

        reset()
        return session
    }

    func reset() {
        state = .idle
        elapsedSeconds = 0
        pausedElapsed = 0
        currentNotes = ""
        sessionStartTime = nil
        timer?.invalidate()
        timer = nil
    }

    func discardSession() {
        reset()
    }
}
