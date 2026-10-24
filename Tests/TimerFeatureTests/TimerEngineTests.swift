import XCTest
@testable import TimerFeature

@MainActor
final class TimerEngineTests: XCTestCase {
    func testInitialState() {
        let engine = TimerEngine()
        XCTAssertEqual(engine.mode, .idle)
        XCTAssertEqual(engine.engineState, .idle)
        XCTAssertEqual(engine.formattedTime, "00:00")
    }

    func testStartCountdown() {
        let engine = TimerEngine()
        engine.start(duration: 60)
        XCTAssertEqual(engine.engineState, .running)
        if case .countdown(let rem) = engine.mode {
            XCTAssertGreaterThan(rem, 50)
            XCTAssertLessThanOrEqual(rem, 60)
        } else {
            XCTFail("Expected countdown mode")
        }
    }

    func testPauseAndResume() {
        let engine = TimerEngine()
        engine.start(duration: 100)
        engine.pause()
        XCTAssertEqual(engine.engineState, .paused)

        engine.resume()
        XCTAssertEqual(engine.engineState, .running)

        engine.cancel()
        XCTAssertEqual(engine.engineState, .idle)
    }

    func testStopwatch() {
        let engine = TimerEngine()
        engine.startStopwatch()
        XCTAssertEqual(engine.engineState, .running)
        if case .stopwatch = engine.mode {
            // Success
        } else {
            XCTFail("Expected stopwatch mode")
        }
        engine.reset()
        XCTAssertEqual(engine.engineState, .idle)
    }

    func testPomodoro() {
        let engine = TimerEngine()
        engine.startPomodoro(work: 1500, breakTime: 300)
        XCTAssertEqual(engine.engineState, .running)
        if case .pomodoroWork = engine.mode {
            // Success
        } else {
            XCTFail("Expected pomodoroWork mode")
        }
        engine.cancel()
    }
}
