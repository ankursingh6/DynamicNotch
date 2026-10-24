import Foundation
import AppKit
import Diagnostics
import Notifications

public enum TimerMode: Equatable, Sendable {
    case idle
    case countdown(remaining: TimeInterval)
    case paused(remaining: TimeInterval)
    case stopwatch(elapsed: TimeInterval)
    case pomodoroWork(remaining: TimeInterval)
    case pomodoroBreak(remaining: TimeInterval)
}

public enum TimerEngineState: Equatable, Sendable {
    case idle
    case running
    case paused
    case finished
}

public extension Notification.Name {
    static let timerEngineStateDidChange = Notification.Name("com.dynamicnotch.timerEngineStateDidChange")
}

@MainActor
@Observable
public final class TimerEngine {
    public static let shared = TimerEngine()

    public var mode: TimerMode = .idle
    public var engineState: TimerEngineState = .idle {
        didSet {
            NotificationCenter.default.post(name: .timerEngineStateDidChange, object: self)
        }
    }

    public var isRunningOrPaused: Bool {
        engineState == .running || engineState == .paused
    }

    public var isLiveActive: Bool {
        engineState == .running || engineState == .paused || engineState == .finished
    }

    public var progress: Double {
        guard initialDuration > 0 else { return 0 }
        switch mode {
        case .countdown(let rem), .paused(let rem), .pomodoroWork(let rem), .pomodoroBreak(let rem):
            return max(0, min(1, rem / initialDuration))
        case .stopwatch, .idle:
            return 1.0
        }
    }

    private var runTask: Task<Void, Never>? = nil
    private var autoDismissTask: Task<Void, Never>? = nil
    private var startInstant: ContinuousClock.Instant? = nil
    private var initialDuration: TimeInterval = 0
    private var pausedRemaining: TimeInterval = 0
    private var stopwatchBaseElapsed: TimeInterval = 0

    // Pomodoro
    public var pomodoroWorkDuration: TimeInterval = 1500  // 25 mins
    public var pomodoroBreakDuration: TimeInterval = 300   // 5 mins
    public var isInPomodoroWork: Bool = true

    private static let fireDateKey = "com.dynamicnotch.timer.fireDate"
    private let log = AppLogger(category: "TimerEngine")

    public var formattedTime: String {
        switch mode {
        case .idle:
            return "00:00"
        case .countdown(let rem), .paused(let rem), .pomodoroWork(let rem), .pomodoroBreak(let rem):
            return formatSeconds(max(0, Int(rem.rounded(.up))))
        case .stopwatch(let el):
            return formatSeconds(Int(el))
        }
    }

    public init() {
        recoverFromWake()
    }

    public func start(duration: TimeInterval) {
        cancel()
        initialDuration = duration
        pausedRemaining = duration
        startInstant = ContinuousClock.now
        engineState = .running
        mode = .countdown(remaining: duration)

        let targetDate = Date().addingTimeInterval(duration)
        persistFireDate(targetDate)

        runCountdown(total: duration)
    }

    public func startStopwatch() {
        cancel()
        stopwatchBaseElapsed = 0
        startInstant = ContinuousClock.now
        engineState = .running
        mode = .stopwatch(elapsed: 0)

        runStopwatch()
    }

    public func startPomodoro(work: TimeInterval = 1500, breakTime: TimeInterval = 300) {
        cancel()
        pomodoroWorkDuration = work
        pomodoroBreakDuration = breakTime
        isInPomodoroWork = true
        initialDuration = work
        startInstant = ContinuousClock.now
        engineState = .running
        mode = .pomodoroWork(remaining: work)

        persistFireDate(Date().addingTimeInterval(work))
        runCountdown(total: work)
    }

    public func pause() {
        guard engineState == .running else { return }
        runTask?.cancel()
        runTask = nil
        engineState = .paused

        switch mode {
        case .countdown(let rem), .pomodoroWork(let rem), .pomodoroBreak(let rem):
            pausedRemaining = rem
            mode = .paused(remaining: rem)
            clearFireDate()
        case .stopwatch(let el):
            stopwatchBaseElapsed = el
            mode = .paused(remaining: el)
        case .idle, .paused:
            break
        }
    }

    public func resume() {
        guard engineState == .paused else { return }
        startInstant = ContinuousClock.now
        engineState = .running

        if case .stopwatch = mode {
            runStopwatch()
        } else {
            initialDuration = pausedRemaining
            persistFireDate(Date().addingTimeInterval(pausedRemaining))
            runCountdown(total: pausedRemaining)
        }
    }

    public func addTime(_ interval: TimeInterval) {
        guard engineState == .running || engineState == .paused else { return }
        switch mode {
        case .countdown(let rem):
            let newRem = max(1, rem + interval)
            initialDuration = max(1, initialDuration + interval)
            mode = .countdown(remaining: newRem)
            persistFireDate(Date().addingTimeInterval(newRem))
            if engineState == .running {
                runCountdown(total: newRem)
            }
        case .paused(let rem):
            let newRem = max(1, rem + interval)
            initialDuration = max(1, initialDuration + interval)
            pausedRemaining = newRem
            mode = .paused(remaining: newRem)
            persistFireDate(Date().addingTimeInterval(newRem))
        case .pomodoroWork(let rem):
            let newRem = max(1, rem + interval)
            initialDuration = max(1, initialDuration + interval)
            mode = .pomodoroWork(remaining: newRem)
            persistFireDate(Date().addingTimeInterval(newRem))
            if engineState == .running {
                runCountdown(total: newRem)
            }
        case .pomodoroBreak(let rem):
            let newRem = max(1, rem + interval)
            initialDuration = max(1, initialDuration + interval)
            mode = .pomodoroBreak(remaining: newRem)
            persistFireDate(Date().addingTimeInterval(newRem))
            if engineState == .running {
                runCountdown(total: newRem)
            }
        case .idle, .stopwatch:
            break
        }
    }

    public func reset() {
        cancel()
        mode = .idle
        engineState = .idle
    }

    public func cancel() {
        runTask?.cancel()
        runTask = nil
        autoDismissTask?.cancel()
        autoDismissTask = nil
        clearFireDate()
        engineState = .idle
    }

    private func runCountdown(total: TimeInterval) {
        runTask?.cancel()
        autoDismissTask?.cancel()
        autoDismissTask = nil
        let clock = ContinuousClock()
        let baseInstant = ContinuousClock.now
        self.startInstant = baseInstant

        runTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { break }

                let elapsedDuration = baseInstant.duration(to: clock.now)
                let elapsedSec = Double(elapsedDuration.components.seconds) + Double(elapsedDuration.components.attoseconds) * 1e-18
                let remaining = total - elapsedSec

                if remaining <= 0 {
                    await self.finishCountdown()
                    break
                } else {
                    switch self.mode {
                    case .pomodoroWork:
                        self.mode = .pomodoroWork(remaining: remaining)
                    case .pomodoroBreak:
                        self.mode = .pomodoroBreak(remaining: remaining)
                    default:
                        self.mode = .countdown(remaining: remaining)
                    }
                }
            }
        }
    }

    private func runStopwatch() {
        runTask?.cancel()
        let clock = ContinuousClock()
        let baseInstant = ContinuousClock.now
        let baseElapsed = self.stopwatchBaseElapsed

        runTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { break }

                let elapsedDuration = baseInstant.duration(to: clock.now)
                let elapsedSec = Double(elapsedDuration.components.seconds) + Double(elapsedDuration.components.attoseconds) * 1e-18
                self.mode = .stopwatch(elapsed: baseElapsed + elapsedSec)
            }
        }
    }

    private func finishCountdown() async {
        clearFireDate()
        engineState = .finished
        mode = .countdown(remaining: 0)

        // 1. Play audible alarm chime sequence (repeats 3 times)
        playAlarmSound()

        // 2. Schedule push notification
        Task {
            await NotificationManager.shared.schedule(
                id: "timer.finished",
                title: "Timer Completed ⏱",
                body: "Time is up! Your countdown has ended.",
                after: 0.1
            )
        }

        // 3. Auto-dismiss alarm after 15 seconds if not dismissed manually
        autoDismissTask?.cancel()
        autoDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self, !Task.isCancelled, self.engineState == .finished else { return }
            self.cancel()
        }

        // Handle Pomodoro transition
        if case .pomodoroWork = mode {
            isInPomodoroWork = false
            initialDuration = pomodoroBreakDuration
            mode = .pomodoroBreak(remaining: pomodoroBreakDuration)
            engineState = .running
            persistFireDate(Date().addingTimeInterval(pomodoroBreakDuration))
            runCountdown(total: pomodoroBreakDuration)
            return
        } else if case .pomodoroBreak = mode {
            isInPomodoroWork = true
            mode = .idle
            engineState = .finished
            return
        }
    }

    private func playAlarmSound() {
        Task { @MainActor in
            for _ in 0..<3 {
                if let sound = NSSound(named: "Glass") ?? NSSound(named: "Ping") {
                    sound.play()
                }
                try? await Task.sleep(for: .milliseconds(450))
            }
        }
    }

    private func recoverFromWake() {
        guard let savedDate = UserDefaults.standard.object(forKey: Self.fireDateKey) as? Date else { return }
        let now = Date()
        let remaining = savedDate.timeIntervalSince(now)

        if remaining > 0 {
            start(duration: remaining)
        } else {
            clearFireDate()
            mode = .idle
            engineState = .idle
        }
    }

    private func persistFireDate(_ date: Date) {
        UserDefaults.standard.set(date, forKey: Self.fireDateKey)
    }

    private func clearFireDate() {
        UserDefaults.standard.removeObject(forKey: Self.fireDateKey)
    }

    private func formatSeconds(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        } else {
            return String(format: "%02d:%02d", m, s)
        }
    }
}
