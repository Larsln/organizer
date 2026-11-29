import XCTest

/// Walks through the app against the running local backend: sign in, build a small inventory in
/// a household of its own, and use everything the app is for. The household is deleted again at
/// the end.
///
/// Uses the account `e2e-test@organizer.test`, which exists only in the local backend.
@MainActor
final class InventoryFlowTests: XCTestCase {
    private let app = XCUIApplication()
    private let household = "UI-Test \(Int(Date().timeIntervalSince1970) % 100_000)"

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["--reset-session", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
    }

    override func tearDown() async throws {
        // What the screen looked like when the test ended, for looking into a failure.
        shot("zz_end")
    }

    func testBuildAndUseAnInventory() throws {
        signInAndCreateHousehold(checkingWrongPassword: true)
        shot("02_home_empty")

        // ── Cabinet, box, items ─────────────────────────────────────────────────
        addFromMenu("add-cabinet")
        fillPlaceForm(name: "Kellerregal")
        tap(label: "Kellerregal")
        XCTAssertTrue(app.staticTexts["Hier liegt noch nichts."].waitForExistence(timeout: 15))

        addFromMenu("add-box")
        fillPlaceForm(name: "Werkzeugkiste")
        tap(label: "Werkzeugkiste")
        XCTAssertTrue(element("box-place").waitForExistence(timeout: 15))
        shot("03_box_empty")

        addFromMenu("add-items")
        let itemName = element("quickadd-name")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        itemName.typeText("Zollstock")
        element("quickadd-more").tap()
        element("quickadd-more").tap()
        element("quickadd-category").tap()
        press(element("category-Büro"))
        shot("04_quick_add")
        element("quickadd-submit").tap()
        XCTAssertTrue(app.staticTexts["3 × Zollstock"].waitForExistence(timeout: 20))
        itemName.typeText("Wasserwaage\n")
        XCTAssertTrue(app.staticTexts["Wasserwaage"].waitForExistence(timeout: 20))
        shot("05_quick_add_added")
        element("quickadd-done").tap()
        XCTAssertTrue(app.staticTexts["3/3"].waitForExistence(timeout: 15))
        shot("06_box")

        // ── Item: stock, property, take out ─────────────────────────────────────
        tap(label: "Zollstock")
        XCTAssertTrue(app.staticTexts["von 3 am Platz"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Büro"].exists, "the chosen category is saved with the item")

        element("field-add").tap()
        element("field-preset-Volumen").tap()
        let value = element("field-value")
        value.tap()
        value.typeText("250")
        element("field-save").tap()
        XCTAssertTrue(app.staticTexts["250 ml"].waitForExistence(timeout: 15))

        element("item-takeout").tap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        shot("07_take_out")
        element("takeout-submit").tap()
        XCTAssertTrue(app.staticTexts["Unterwegs"].waitForExistence(timeout: 15))
        shot("08_item")

        // ── Out list: put it back ───────────────────────────────────────────────
        backToHome()
        element("home-out").tap()
        let back = element("out-back-Zollstock")
        XCTAssertTrue(back.waitForExistence(timeout: 15))
        shot("09_out")
        back.tap()
        element("return-submit").tap()
        XCTAssertTrue(app.staticTexts["Alles ist an seinem Platz"].waitForExistence(timeout: 15))
        backToHome()
        XCTAssertFalse(element("home-out").exists)

        // ── Search in place ─────────────────────────────────────────────────────
        let search = element("home-search")
        focus(search)
        search.typeText("Zoll")
        XCTAssertTrue(app.staticTexts["Zollstock"].waitForExistence(timeout: 15))
        shot("10_search")
        tap(label: "Zollstock")
        XCTAssertTrue(app.staticTexts["von 3 am Platz"].waitForExistence(timeout: 15))

        // ── Giving one away lowers the stock and shows in the history ───────────
        element("item-takeout").tap()
        app.buttons["Ist weg"].tap()
        app.buttons["Verschenkt"].tap()
        element("takeout-submit").tap()
        XCTAssertTrue(app.staticTexts["von 2 am Platz"].waitForExistence(timeout: 15))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Verschenkt"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["zurückgelegt"].exists)
        shot("11_history")

        // ── Moving ──────────────────────────────────────────────────────────────
        element("item-move").tap()
        let target = element("move-target-Kellerregal")
        XCTAssertTrue(target.waitForExistence(timeout: 15))
        shot("12_move")
        target.tap()
        app.swipeDown()
        XCTAssertTrue(app.staticTexts["Kellerregal"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["Werkzeugkiste"].exists)

        // ── Label ───────────────────────────────────────────────────────────────
        app.buttons["Etikett drucken"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Drucken"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["Vorschau des Etiketts"].exists)
        shot("13_print")
        app.swipeDown(velocity: .fast)

        // ── Dark appearance ─────────────────────────────────────────────────────
        XCUIDevice.shared.appearance = .dark
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        shot("14_item_dark")
        backToHome()
        // The search is still open with its hits; closing it brings the overview back.
        element("home-search-close").tap()
        XCTAssertTrue(element("home-household").waitForExistence(timeout: 10))
        shot("15_home_dark")
        XCUIDevice.shared.appearance = .light

        // ── Clean up ────────────────────────────────────────────────────────────
        deleteHousehold()
    }

    /// The rest of what the app does with places and stock: a whole box out and back, refilling,
    /// correcting, renaming, writing off, opening by typed code, deleting with contents, and the
    /// household's categories.
    func testPlacesStockAndSettings() throws {
        signInAndCreateHousehold()

        addFromMenu("add-cabinet")
        fillPlaceForm(name: "Regal")
        tap(label: "Regal")
        XCTAssertTrue(app.staticTexts["Hier liegt noch nichts."].waitForExistence(timeout: 15))
        addFromMenu("add-box")
        fillPlaceForm(name: "Kiste A")
        XCTAssertTrue(app.staticTexts["Kiste A"].waitForExistence(timeout: 15))
        addFromMenu("add-items")
        let itemName = element("quickadd-name")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        itemName.typeText("Schrauben")
        for _ in 0..<4 { element("quickadd-more").tap() }
        element("quickadd-submit").tap()
        XCTAssertTrue(app.staticTexts["5 × Schrauben"].waitForExistence(timeout: 20))
        element("quickadd-done").tap()
        XCTAssertTrue(app.staticTexts["1 Kiste · 1 Gegenstand"].waitForExistence(timeout: 15))

        // ── A whole box out and back ────────────────────────────────────────────
        tap(label: "Kiste A")
        XCTAssertTrue(element("box-place").waitForExistence(timeout: 15))
        app.buttons["Entnehmen"].firstMatch.tap()
        press(app.buttons["Kiste entnehmen"].firstMatch)
        let putBack = app.buttons["Zurückstellen"]
        XCTAssertTrue(putBack.waitForExistence(timeout: 15))
        shot("20_box_out")
        putBack.tap()
        XCTAssertTrue(app.buttons["Entnehmen"].firstMatch.waitForExistence(timeout: 15))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // ── Refill, correct, rename ─────────────────────────────────────────────
        tap(label: "Schrauben")
        XCTAssertTrue(app.staticTexts["von 5 am Platz"].waitForExistence(timeout: 15))
        app.buttons["Auffüllen"].firstMatch.tap()
        answerAlert(with: "3", confirm: "Hinzufügen")
        XCTAssertTrue(app.staticTexts["von 8 am Platz"].waitForExistence(timeout: 15))

        chooseFromMore("Anzahl korrigieren")
        answerAlert(with: "6", confirm: "Speichern")
        XCTAssertTrue(app.staticTexts["von 6 am Platz"].waitForExistence(timeout: 15))

        chooseFromMore("Bearbeiten")
        let editName = app.textFields["Name"].firstMatch
        XCTAssertTrue(editName.waitForExistence(timeout: 10))
        editName.tap()
        editName.typeText(" M4")
        app.buttons["Speichern"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Schrauben M4"].waitForExistence(timeout: 15))

        // ── Taken out, then never coming back ───────────────────────────────────
        element("item-takeout").tap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        element("quantity-more").tap()
        element("takeout-submit").tap()
        let outRow = element("stock-out-row")
        XCTAssertTrue(outRow.waitForExistence(timeout: 15))
        outRow.tap()
        app.buttons["Als weg verbuchen"].firstMatch.tap()
        let book = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "verbuchen")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10))
        book.tap()
        XCTAssertTrue(app.staticTexts["von 4 am Platz"].waitForExistence(timeout: 15))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Verloren"].waitForExistence(timeout: 10))
        shot("21_written_off")

        // ── Opening by a typed code ─────────────────────────────────────────────
        backToHome()
        element("home-scan").tap()
        let typed = element("scan-typed")
        XCTAssertTrue(typed.waitForExistence(timeout: 10))
        typed.tap()
        typed.typeText("ORG:C:1")
        element("scan-submit").tap()
        XCTAssertTrue(app.staticTexts["1 Kiste · 1 Gegenstand"].waitForExistence(timeout: 15))
        shot("22_opened_by_code")

        // ── Deleting a cabinet with everything in it ────────────────────────────
        chooseFromMore("Löschen")
        press(app.buttons["Mit Inhalt löschen"].firstMatch)
        XCTAssertTrue(app.staticTexts["Noch keine Schränke"].waitForExistence(timeout: 20))

        // ── Categories ──────────────────────────────────────────────────────────
        element("home-household").tap()
        press(element("menu-household-settings"))
        tap(label: "Kategorien und Schlagworte")
        XCTAssertTrue(app.staticTexts["Auto"].waitForExistence(timeout: 15))
        // The field for a new category is below the list of the existing ones.
        let newCategory = app.textFields["Neue Kategorie"].firstMatch
        for _ in 0..<4 where !newCategory.exists { app.swipeUp() }
        XCTAssertTrue(newCategory.waitForExistence(timeout: 10))
        newCategory.tap()
        newCategory.typeText("Camping\n")
        XCTAssertTrue(app.staticTexts["Camping"].waitForExistence(timeout: 15))
        shot("23_categories")
        backToHome()

        deleteHousehold()
    }

    /// Signs in and opens a household made for this test run.
    private func signInAndCreateHousehold(checkingWrongPassword: Bool = false) {
        // ── Sign in: a wrong password keeps the address ─────────────────────────
        let email = element("auth-email")
        XCTAssertTrue(email.waitForExistence(timeout: 20))
        shot("01_login")
        email.tap()
        email.typeText("e2e-test@organizer.test")
        let password = element("auth-password")
        if checkingWrongPassword {
            password.tap()
            password.typeText("wrong-password")
            element("auth-submit").tap()
            XCTAssertTrue(element("auth-error").waitForExistence(timeout: 15))
            XCTAssertEqual(email.value as? String, "e2e-test@organizer.test")
        }
        password.tap()
        password.typeText("e2e-test-local-only")
        element("auth-submit").tap()

        // ── A household of its own ──────────────────────────────────────────────
        let create = element("household-create")
        let homeTitle = element("home-household")
        XCTAssertTrue(waitForEither(create, homeTitle, timeout: 25))
        if homeTitle.exists {
            homeTitle.tap()
            press(element("menu-switch-household"))
            XCTAssertTrue(create.waitForExistence(timeout: 10))
        }
        create.tap()
        let nameField = app.alerts.firstMatch.textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.typeText(household)
        app.alerts.firstMatch.buttons["Anlegen"].tap()
        XCTAssertTrue(app.staticTexts[household].waitForExistence(timeout: 20))
    }

    /// Deletes the household of this test run from its settings.
    private func deleteHousehold() {
        element("home-household").tap()
        press(element("menu-household-settings"))
        let delete = app.buttons["Haushalt löschen"]
        XCTAssertTrue(delete.waitForExistence(timeout: 15))
        app.swipeUp()
        delete.tap()
        app.buttons["Endgültig löschen"].tap()
        XCTAssertTrue(app.staticTexts[household].waitForNonExistence(timeout: 20))
    }

    /// Opens the "more" menu of a detail page and chooses an entry.
    private func chooseFromMore(_ title: String) {
        app.buttons["Mehr"].firstMatch.tap()
        press(app.buttons[title].firstMatch)
    }

    /// Replaces the text of the field in the alert that is showing and confirms.
    private func answerAlert(with text: String, confirm: String) {
        let field = app.alerts.firstMatch.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        if let current = field.value as? String, !current.isEmpty, current != field.placeholderValue {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText(text)
        app.alerts.firstMatch.buttons[confirm].tap()
    }

    // MARK: Helpers

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitForEither(_ first: XCUIElement, _ second: XCUIElement, timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if first.exists || second.exists { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    /// Taps an element once it can be tapped. Menu entries exist a moment before they have
    /// settled on screen; tapping them too early goes nowhere.
    private func press(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(target.waitForExistence(timeout: 15), "\(target) does not exist", file: file, line: line)
        let end = Date().addingTimeInterval(1.2)
        while !target.isHittable, Date() < end {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        if target.isHittable {
            target.tap()
        } else {
            // Entries of a menu bubble report that they cannot be tapped although they are on
            // screen. A tap addressed to the spot in the window reaches them.
            let frame = target.frame
            app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
        }
    }

    /// Taps the first button or text that carries a label.
    private func tap(label: String, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "label CONTAINS %@", label)
        let button = app.buttons.matching(predicate).firstMatch
        if button.waitForExistence(timeout: 15) {
            press(button, file: file, line: line)
            return
        }
        press(app.staticTexts.matching(predicate).firstMatch, file: file, line: line)
    }

    /// Taps a text field until the keyboard is up.
    private func focus(_ field: XCUIElement) {
        for _ in 0..<3 {
            field.tap()
            if app.keyboards.firstMatch.waitForExistence(timeout: 3) { return }
        }
        XCTFail("the keyboard did not come up for \(field)")
    }

    private func addFromMenu(_ entry: String) {
        let plus = element("add-button")
        XCTAssertTrue(plus.waitForExistence(timeout: 15))
        plus.tap()
        press(element(entry))
    }

    private func fillPlaceForm(name: String) {
        let field = element("place-name")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(name)
        element("place-save").tap()
    }

    private func backToHome() {
        for _ in 0..<6 where !element("home-search").exists {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            guard back.exists else { break }
            back.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        }
        XCTAssertTrue(element("home-search").waitForExistence(timeout: 10))
    }

    /// Saves a screenshot next to the test results and, when asked, into a folder on the Mac.
    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let directory = ProcessInfo.processInfo.environment["SHOT_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
        }
    }
}
