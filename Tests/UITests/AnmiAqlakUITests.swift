import XCTest

final class AnmiAqlakUITests: XCTestCase {
    @MainActor
    private func launch(_ scenario: String, tab: String, language: String = "ar") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-scenario", scenario, "-ui-tab", tab,
                               "-AppleLanguages", "(\(language))",
                               "-AppleLocale", language == "ar" ? "ar_SA" : "en_US"]
        app.launchEnvironment["TZ"] = "Asia/Riyadh"
        app.launch()
        return app
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCaptureScreenshots() {
        continueAfterFailure = true
        let shots: [(String, String, String, String, String)] = [
            ("seed", "focus", "startSession", "v1_01_focus_setup", "ar"),
            ("running", "focus", "sessionTimer", "v1_02_focus_running", "ar"),
            ("prayer", "focus", "prayerCard", "v1_03_prayer_pause", "ar"),
            ("seed", "plan", "plannerList", "v1_04_planner", "ar"),
            ("seed", "subjects", "subjectRow", "v1_05_subjects", "ar"),
            ("seed", "mind", "mindCanvas", "v1_07_mind", "ar"),
            ("seed", "settings", "settingsForm", "v1_08_settings", "ar"),
            ("running", "focus", "sessionTimer", "v1_10_focus_running_en", "en"),
            ("seed", "mind", "mindCanvas", "v1_11_mind_en", "en")
        ]
        for (scenario, tab, key, name, language) in shots {
            let app = launch(scenario, tab: tab, language: language)
            XCTAssertTrue(element(app, key).waitForExistence(timeout: 20), "\(key) missing in \(name)")
            sleep(1)
            capture(app, name)
            if name == "v1_05_subjects" {
                let banner = element(app, "dueBanner")
                if banner.waitForExistence(timeout: 5) {
                    banner.tap()
                    let show = element(app, "showAnswer")
                    if show.waitForExistence(timeout: 5) {
                        show.tap()
                        _ = element(app, "cardAnswer").waitForExistence(timeout: 5)
                        capture(app, "v1_06_review")
                    }
                }
            }
            app.terminate()
        }
    }

    @MainActor
    func testPlannerTakesManyTasksWithoutCrashing() {
        let app = launch("empty", tab: "plan", language: "en")
        let field = element(app, "addTaskField")
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap()
        for i in 1...15 {
            field.typeText("Task \(i)\n")
        }
        XCTAssertEqual(app.state, .runningForeground)
        let rows = app.descendants(matching: .any).matching(identifier: "taskRow")
        XCTAssertGreaterThanOrEqual(rows.count, 8, "expected the list to show the new tasks")
        XCTAssertTrue(app.staticTexts["0 of 15 done"].waitForExistence(timeout: 5))
        rows.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 15 done"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testStartPauseAndEndASession() {
        let app = launch("empty", tab: "focus", language: "en")
        let start = element(app, "startSession")
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        start.tap()
        XCTAssertTrue(element(app, "sessionTimer").waitForExistence(timeout: 5))
        let pause = element(app, "pauseResume")
        pause.tap()
        XCTAssertTrue(app.staticTexts["Paused"].waitForExistence(timeout: 5))
        pause.tap()
        element(app, "endSession").tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label == %@", "End session")).allElementsBoundByIndex.last { $0.isHittable && $0.identifier != "endSession" }
        XCTAssertNotNil(confirm)
        confirm?.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5), "should return to the setup screen")
    }
}
