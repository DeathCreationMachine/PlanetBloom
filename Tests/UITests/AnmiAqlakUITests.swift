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
    private func waitAndCapture(_ app: XCUIApplication, _ key: String, _ name: String) {
        XCTAssertTrue(element(app, key).waitForExistence(timeout: 20), "\(key) missing in \(name)")
        sleep(2)
        capture(app, name)
    }

    @MainActor
    func testCaptureScreenshots() {
        continueAfterFailure = true
        for language in ["ar", "en"] {
            let suffix = language == "ar" ? "" : "_en"
            let n = language == "ar" ? 0 : 20

            // Living planet, then the picker on another planet, then its garden and the seed shop.
            var app = launch("seed", tab: "planets", language: language)
            waitAndCapture(app, "planetCarousel", String(format: "v2_%02d_living_planet%@", 2 + n, suffix))
            if language == "ar" {
                element(app, "chip_dune").tap()
                waitAndCapture(app, "planetName", String(format: "v2_%02d_planet_picker", 1))
                element(app, "chip_verdant").tap()
                sleep(1)
            }
            element(app, "openGarden").tap()
            waitAndCapture(app, "gardenGrid", String(format: "v2_%02d_garden%@", 3 + n, suffix))
            if language == "ar" {
                element(app, "plot_3").tap()
                waitAndCapture(app, "seed_carrot", "v2_04_seed_shop")
                element(app, "seed_carrot").tap()
                sleep(2)
                capture(app, "v2_04b_planted")
            }
            app.terminate()
            if language == "en" { break }

            let rest: [(String, String, String, String)] = [
                ("seed", "focus", "growingCard", "v2_05_focus_setup"),
                ("running", "focus", "sessionTimer", "v2_06_focus_running"),
                ("prayer", "focus", "prayerCard", "v2_07_prayer_pause"),
                ("seed", "plan", "plannerList", "v2_09_planner"),
                ("seed", "subjects", "subjectRow", "v2_10_subjects"),
                ("seed", "settings", "settingsForm", "v2_12_settings")
            ]
            for (scenario, tab, key, name) in rest {
                app = launch(scenario, tab: tab, language: language)
                waitAndCapture(app, key, name)
                if name == "v2_10_subjects" {
                    let banner = element(app, "dueBanner")
                    if banner.waitForExistence(timeout: 5) {
                        banner.tap()
                        let show = element(app, "showAnswer")
                        if show.waitForExistence(timeout: 5) {
                            show.tap()
                            _ = element(app, "cardAnswer").waitForExistence(timeout: 5)
                            capture(app, "v2_11_review")
                        }
                    }
                }
                if name == "v2_05_focus_setup" {
                    let sleepy = element(app, "sound_sleepy")
                    for _ in 0..<6 where !(sleepy.exists && sleepy.isHittable) { app.swipeUp() }
                    if sleepy.exists { sleepy.tap() }
                    sleep(1)
                    capture(app, "v2_08_sounds")
                }
                app.terminate()
            }
        }
        // English: the focus timer too.
        let app = launch("running", tab: "focus", language: "en")
        waitAndCapture(app, "sessionTimer", "v2_24_focus_running_en")
        app.terminate()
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
