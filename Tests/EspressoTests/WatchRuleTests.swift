import XCTest
@testable import Espresso

final class WatchRuleTests: XCTestCase {
    func testTurnsOnAndOffWithTheApp() {
        var r = WatchRule()
        XCTAssertEqual(r.update(running: true, isActive: false, startedByWatcher: false), .turnOn)
        XCTAssertEqual(r.update(running: true, isActive: true, startedByWatcher: true), .none)
        XCTAssertEqual(r.update(running: false, isActive: true, startedByWatcher: true), .turnOff)
    }

    func testStaysOffAfterYouSwitchItOffUntilTheAppOpensAgain() {
        var r = WatchRule()
        _ = r.update(running: true, isActive: false, startedByWatcher: false)
        r.wentOff(.user)
        XCTAssertEqual(r.update(running: true, isActive: false, startedByWatcher: false), .none)
        _ = r.update(running: false, isActive: false, startedByWatcher: false)
        XCTAssertEqual(r.update(running: true, isActive: false, startedByWatcher: false), .turnOn)
    }

    /// You're on Zoom and pick "30 minutes". When it runs out, Zoom is still open, so the Mac must stay awake.
    func testTimerRunningOutDuringACallKeepsTheMacAwake() {
        var r = WatchRule()
        _ = r.update(running: true, isActive: true, startedByWatcher: false)
        r.wentOff(.timerEnded)
        XCTAssertEqual(r.update(running: true, isActive: false, startedByWatcher: false), .turnOn)
    }

    func testDoesNotTouchATimerYouStartedYourself() {
        var r = WatchRule()
        _ = r.update(running: true, isActive: true, startedByWatcher: false)
        XCTAssertEqual(r.update(running: false, isActive: true, startedByWatcher: false), .none)
    }
}

final class TimeFormatTests: XCTestCase {
    func testShort() {
        XCTAssertEqual(TimeFormat.short(0), "0:00")
        XCTAssertEqual(TimeFormat.short(59.2), "1:00")
        XCTAssertEqual(TimeFormat.short(3600), "1:00:00")
    }

    func testLabel() {
        XCTAssertEqual(TimeFormat.label(minutes: 0), "Indefinitely")
        XCTAssertEqual(TimeFormat.label(minutes: 60), "1 hour")
        XCTAssertEqual(TimeFormat.label(minutes: 90), "1 hour 30 min")
        XCTAssertEqual(TimeFormat.label(minutes: 720), "12 hours")
    }
}

/// Uses the real power assertion on the test Mac.
final class AwakeControllerTests: XCTestCase {
    func testAssertionIsHeldWhileOnAndReleasedWhenOff() throws {
        let awake = AwakeController(prefs: .shared)
        awake.activate(for: nil)
        try XCTSkipUnless(awake.isActive, "This Mac refused the assertion")
        XCTAssertTrue(try assertions().contains("Espresso is keeping your Mac awake"))
        awake.toggle()
        XCTAssertFalse(awake.isActive)
        XCTAssertFalse(try assertions().contains("Espresso is keeping your Mac awake"))
    }

    func testTimerEndsByItself() {
        let awake = AwakeController(prefs: .shared)
        awake.activate(for: 1)
        RunLoop.main.run(until: Date().addingTimeInterval(2.6))
        XCTAssertFalse(awake.isActive)
    }

    func testSaysWhyItWentOff() {
        let awake = AwakeController(prefs: .shared)
        var reasons: [OffReason] = []
        awake.onOff = { reasons.append($0) }
        awake.deactivate() // already off, so nothing to report
        awake.activate(for: 1)
        RunLoop.main.run(until: Date().addingTimeInterval(2.6))
        awake.activate(for: nil)
        awake.toggle()
        XCTAssertEqual(reasons, [.timerEnded, .user])
    }

    private func assertions() throws -> String {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = ["-g", "assertions"]
        p.standardOutput = out
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
