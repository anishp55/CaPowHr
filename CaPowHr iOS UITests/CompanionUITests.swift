//
//  CompanionUITests.swift
//  CaPowHr iOS UITests
//
//  docs/specs/ios-companion.md AC31 (and AC36's graphs on screen). Drives the
//  iPhone app with the DEBUG demo feed (-companionDemo 1), so no watch is
//  needed. Demo timeline: cycling to 20 s, nothing 21–28 s (stale ~24–29 s),
//  paused 33–38 s, Run 43–56 s, ended at 60 s.
//

import XCTest

final class CompanionUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(demo: Bool) {
        app.launchArguments = ["-skipHealthAuthorization", "1"]
        if demo { app.launchArguments += ["-companionDemo", "1"] }
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitFor(_ identifier: String, timeout: TimeInterval, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element(identifier).waitForExistence(timeout: timeout),
                      "\(identifier) didn't appear within \(Int(timeout)) s", file: file, line: line)
    }

    private func waitForLabel(_ identifier: String, matching regex: String, timeout: TimeInterval,
                              file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "label MATCHES %@", regex)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element(identifier))
        let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
        XCTAssertEqual(result, .completed,
                       "\(identifier) label '\(element(identifier).label)' never matched \(regex)", file: file, line: line)
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// AC22: the start screen offers the four workouts.
    func testAC22_startScreenOffersFourWorkouts() {
        launch(demo: false)
        for raw in ["indoorCycle", "indoorRun", "indoorWalk", "indoorRow"] {
            waitFor("start.\(raw)", timeout: 10)
        }
        screenshot("start")
    }

    /// AC31 / AC23 / AC36: the demo ride goes live, stale, paused, Run, ended.
    func testAC31_demoRideScreens() {
        launch(demo: true)

        // Live cycling: power and HR with zones and graphs.
        waitForLabel("hero.value", matching: "^[0-9]+ W$", timeout: 10)
        waitForLabel("hero.zone", matching: "^Z[1-7]$", timeout: 5)
        waitFor("hero.graph", timeout: 5)
        waitForLabel("hr.value", matching: "^[0-9]+ bpm$", timeout: 5)
        waitForLabel("hr.zone", matching: "^Z[1-5]$", timeout: 5)
        waitFor("hr.graph", timeout: 5)
        screenshot("live-cycling")

        // The 5 s gap: "Waiting for watch…".
        waitFor("ride.stale", timeout: 30)
        screenshot("stale")

        // Paused.
        waitFor("ride.paused", timeout: 20)
        screenshot("paused")

        // Run: speed leads, no power graph, HR graph stays.
        waitForLabel("hero.value", matching: "^[0-9]+\\.[0-9] (mph|km/h)$", timeout: 20)
        XCTAssertFalse(element("hero.graph").exists, "Run shouldn't show a power graph")
        XCTAssertTrue(element("hr.graph").exists)
        screenshot("run")

        // Ended, then Done returns to the start screen.
        waitFor("ride.ended", timeout: 25)
        screenshot("ended")
        element("ride.done").tap()
        waitFor("start.indoorCycle", timeout: 5)
    }
}
