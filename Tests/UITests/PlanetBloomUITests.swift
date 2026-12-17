import XCTest

final class PlanetBloomUITests: XCTestCase {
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
    private func waitAndCapture(_ app: XCUIApplication, _ key: String, _ name: String) {
        XCTAssertTrue(element(app, key).waitForExistence(timeout: 20), "\(key) missing in \(name)")
        sleep(2)
        capture(app, name)
    }

    @MainActor
    func testCaptureScreenshots() {
        continueAfterFailure = true
        for language in ["ar", "en"] {
            let p = "v3_\(language)_"

            // Planets: the living planet, another planet in the picker, its garden, the seed shop, a fresh seed.
            var app = launch("seed", tab: "planets", language: language)
            waitAndCapture(app, "planetCarousel", p + "01_living_planet")
            element(app, "chip_dune").tap()
            waitAndCapture(app, "planetName", p + "02_planet_picker")
            element(app, "chip_verdant").tap()
            sleep(1)
            element(app, "openGarden").tap()
            waitAndCapture(app, "gardenGrid", p + "03_garden")
            element(app, "plot_3").tap()
            waitAndCapture(app, "seed_carrot", p + "04_seed_shop")
            element(app, "seed_carrot").tap()
            sleep(2)
            capture(app, p + "05_planted")
            app.terminate()

            let rest: [(String, String, String, String)] = [
                ("seed", "focus", "growingCard", p + "06_focus_setup"),
                ("running", "focus", "sessionTimer", p + "08_focus_running"),
                ("prayer", "focus", "prayerCard", p + "09_prayer_pause"),
                ("seed", "subjects", "subjectRow", p + "10_subjects"),
                ("seed", "plan", "plannerList", p + "12_planner"),
                ("seed", "settings", "settingsForm", p + "13_settings")
            ]
            for (scenario, tab, key, name) in rest {
                app = launch(scenario, tab: tab, language: language)
                waitAndCapture(app, key, name)
                if name.hasSuffix("06_focus_setup") {
                    let sleepy = element(app, "sound_cafe")
                    for _ in 0..<6 where !(sleepy.exists && sleepy.isHittable) { app.swipeUp() }
                    if sleepy.exists { sleepy.tap() }
                    sleep(1)
                    capture(app, p + "07_sounds")
                }
                if name.hasSuffix("10_subjects") {
                    let banner = element(app, "dueBanner")
                    if banner.waitForExistence(timeout: 5) {
                        banner.tap()
                        let show = element(app, "showAnswer")
                        if show.waitForExistence(timeout: 5) {
                            show.tap()
                            _ = element(app, "cardAnswer").waitForExistence(timeout: 5)
                            capture(app, p + "11_review")
                        }
                    }
                }
                app.terminate()
            }

            // First launch.
            app = launch("onboarding", tab: "focus", language: language)
            waitAndCapture(app, "onboardingNext", p + "00_onboarding")
            app.terminate()
        }
    }

    @MainActor
    func testOnboardingLeadsToTheFirstSession() {
        let app = launch("onboarding", tab: "focus", language: "en")
        let next = element(app, "onboardingNext")
        XCTAssertTrue(next.waitForExistence(timeout: 20))
        next.tap()
        next.tap()
        XCTAssertTrue(element(app, "onboardingCity").waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(element(app, "startSession").waitForExistence(timeout: 10), "onboarding should close onto the Focus tab")
        app.terminate()
        // Shown once only.
        let again = XCUIApplication()
        again.launchArguments = ["-AppleLanguages", "(en)"]
        again.launch()
        XCTAssertFalse(element(again, "onboarding").waitForExistence(timeout: 3))
    }

    @MainActor
    func testPlantingASeedSpendsCoinsAndFillsThePlot() {
        let app = launch("empty", tab: "planets", language: "en")
        let open = element(app, "openGarden")
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        open.tap()
        let plot = element(app, "plot_0")
        XCTAssertTrue(plot.waitForExistence(timeout: 10))
        XCTAssertTrue(plot.label.contains("Empty"), "a new garden starts empty")
        plot.tap()
        let seed = element(app, "seed_carrot")
        XCTAssertTrue(seed.waitForExistence(timeout: 10))
        seed.tap()
        let planted = NSPredicate(format: "label CONTAINS %@", "Carrot")
        expectation(for: planted, evaluatedWith: plot)
        waitForExpectations(timeout: 10)
        XCTAssertEqual(element(app, "coinBalance").label, "6 seed coins", "10 starter coins minus a 4-coin carrot")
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
