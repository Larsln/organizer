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
    private static let german = ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]

    override func setUp() async throws {
        continueAfterFailure = false
        // The offline flow starts the app with a reserve of three label numbers, to see it run out.
        let small = name.contains("testWorkingWithoutTheServer") ? ["--small-reserve"] : []
        // The first-start flow sees the app as it is right after installing: no server named.
        let fresh = name.contains("testNamingTheServer") ? ["--no-server"] : []
        app.launchArguments = ["--reset-session"] + small + fresh + Self.german
        app.launch()
    }

    /// Ends the app and starts it again; what it kept on the device is still there unless the
    /// arguments say otherwise.
    private func relaunch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = arguments + Self.german
        app.launch()
    }

    override func tearDown() async throws {
        // What the screen looked like when the test ended, for looking into a failure.
        let test = name.split(separator: " ").last.map { $0.trimmingCharacters(in: .punctuationCharacters) } ?? "test"
        shot("zz_end_\(test)")
        if let directory = ProcessInfo.processInfo.environment["SHOT_DIR"] {
            try? app.debugDescription.write(
                to: URL(fileURLWithPath: directory).appendingPathComponent("zz_end_\(test).txt"), atomically: true, encoding: .utf8)
        }
    }

    func testBuildAndUseAnInventory() throws {
        signInAndCreateHousehold(checkingWrongPassword: true)
        shot("02_home_empty")

        // ── Cabinet, box, items ─────────────────────────────────────────────────
        addFromMenu("Schrank anlegen")
        fillPlaceForm(name: "Kellerregal")
        tap(label: "Kellerregal")
        XCTAssertTrue(app.staticTexts["Hier liegt noch nichts."].waitForExistence(timeout: 15))

        addFromMenu("Kiste anlegen")
        fillPlaceForm(name: "Werkzeugkiste")
        tap(label: "Werkzeugkiste")
        XCTAssertTrue(element("box-place").waitForExistence(timeout: 15))
        shot("03_box_empty")

        addFromMenu("Gegenstände hinzufügen")
        let itemName = element("quickadd-name")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        itemName.typeText("Zollstock")
        element("quickadd-more").settledTap()
        element("quickadd-more").settledTap()
        element("quickadd-category").settledTap()
        press(app.buttons["Büro"].firstMatch)
        shot("04_quick_add")
        element("quickadd-submit").settledTap()
        XCTAssertTrue(app.staticTexts["3 × Zollstock"].waitForExistence(timeout: 20))

        // Three pieces need three labels: the print sheet starts with that number.
        element("quickadd-print-Zollstock").settledTap()
        XCTAssertTrue(app.buttons["3 Etiketten drucken"].waitForExistence(timeout: 10))
        shot("05_print_three")
        dragPrintSheetAway()
        XCTAssertTrue(app.buttons["3 Etiketten drucken"].waitForNonExistence(timeout: 10))

        // A category that is missing can be added right where one is chosen.
        element("quickadd-category").settledTap()
        press(app.buttons["Neue Kategorie …"].firstMatch)
        answerAlert(with: "Messen", confirm: "Hinzufügen")
        XCTAssertTrue(app.buttons["Messen"].waitForExistence(timeout: 15), "the new category is chosen at once")
        itemName.settledTap()
        itemName.typeText("Wasserwaage\n")
        XCTAssertTrue(app.staticTexts["Wasserwaage"].waitForExistence(timeout: 20))

        // Everything that was put away prints as one job.
        element("quickadd-print-all").settledTap()
        XCTAssertTrue(app.buttons["4 Etiketten drucken"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["4 Etiketten für 2 Gegenstände"].exists)
        XCTAssertTrue(element("print-save-tape").exists)
        shot("05_print_all")
        dragPrintSheetAway()
        XCTAssertTrue(app.buttons["4 Etiketten drucken"].waitForNonExistence(timeout: 10))
        shot("05_quick_add_added")
        element("quickadd-done").settledTap()
        XCTAssertTrue(app.staticTexts["3/3"].waitForExistence(timeout: 15))
        shot("06_box")

        // ── Item: stock, property, take out ─────────────────────────────────────
        tap(label: "Zollstock")
        XCTAssertTrue(app.staticTexts["von 3 am Platz"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Büro"].exists, "the chosen category is saved with the item")

        element("field-add").settledTap()
        element("field-preset-Volumen").settledTap()
        let value = element("field-value")
        value.settledTap()
        value.typeText("250")
        element("field-save").settledTap()
        // Saving and reloading the page takes several requests; a busy machine needs longer.
        XCTAssertTrue(app.staticTexts["250 ml"].waitForExistence(timeout: 40))

        element("item-takeout").settledTap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        shot("07_take_out")
        element("takeout-submit").settledTap()
        XCTAssertTrue(app.staticTexts["Unterwegs"].waitForExistence(timeout: 15))
        shot("08_item")

        // ── Out list: put it back ───────────────────────────────────────────────
        backToHome()
        element("home-out").settledTap()
        let back = element("out-back-Zollstock")
        XCTAssertTrue(back.waitForExistence(timeout: 15))
        shot("09_out")
        back.settledTap()
        element("return-submit").settledTap()
        XCTAssertTrue(app.staticTexts["Alles ist an seinem Platz"].waitForExistence(timeout: 15))
        backToHome()
        XCTAssertFalse(element("home-out").exists)

        // ── Search in place ─────────────────────────────────────────────────────
        let search = app.searchFields.firstMatch
        focus(search)
        search.typeText("Zoll")
        XCTAssertTrue(app.staticTexts["Zollstock"].waitForExistence(timeout: 15))
        shot("10_search")
        tap(label: "Zollstock")
        XCTAssertTrue(app.staticTexts["von 3 am Platz"].waitForExistence(timeout: 15))

        // ── Giving one away lowers the stock and shows in the history ───────────
        element("item-takeout").settledTap()
        app.buttons["Ist weg"].settledTap()
        app.buttons["Verschenkt"].settledTap()
        element("takeout-submit").settledTap()
        XCTAssertTrue(app.staticTexts["von 2 am Platz"].waitForExistence(timeout: 15))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Verschenkt"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["zurückgelegt"].exists)
        shot("11_history")

        // ── Moving ──────────────────────────────────────────────────────────────
        element("item-move").settledTap()
        let target = element("move-target-Kellerregal")
        XCTAssertTrue(target.waitForExistence(timeout: 15))
        XCTAssertTrue(
            element("move-target-Werkzeugkiste").waitForExistence(timeout: 10),
            "the cabinet is open down to where the item lies")
        shot("12_move")
        target.settledTap()
        app.swipeDown()
        XCTAssertTrue(app.staticTexts["Kellerregal"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["Werkzeugkiste"].exists)

        // ── Label ───────────────────────────────────────────────────────────────
        app.buttons["Etikett drucken"].firstMatch.settledTap()
        XCTAssertTrue(app.buttons["Drucken"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["Vorschau des Etiketts"].exists)
        app.steppers.firstMatch.buttons.element(boundBy: 1).settledTap()
        XCTAssertTrue(app.buttons["2 Etiketten drucken"].waitForExistence(timeout: 10))
        shot("13_print")
        app.swipeDown(velocity: .fast)

        // ── Dark look ───────────────────────────────────────────────────────────
        backToHome()
        // The search is still open with its hits; closing it brings the overview back.
        closeSearch()
        XCTAssertTrue(element("cabinet-row-Kellerregal").waitForExistence(timeout: 10))
        // The app is started again with the dark look forced; it stays signed in.
        app.terminate()
        app.launchArguments = ["--dark", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        XCTAssertTrue(element("cabinet-row-Kellerregal").waitForExistence(timeout: 25))
        shot("14_home_dark")
        tap(label: "Kellerregal")
        XCTAssertTrue(app.staticTexts["Zollstock"].waitForExistence(timeout: 15))
        shot("15_cabinet_dark")
        tap(label: "Zollstock")
        element("item-takeout").settledTap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        shot("16_take_out_dark")
        app.swipeDown(velocity: .fast)
        backToHome()
        element("home-scan").settledTap()
        XCTAssertTrue(element("scan-typed").waitForExistence(timeout: 10))
        shot("17_scan")
        app.buttons["Schließen"].firstMatch.settledTap()

        // ── Clean up ────────────────────────────────────────────────────────────
        deleteHousehold()
    }

    /// The rest of what the app does with places and stock: a whole box out and back, refilling,
    /// correcting, renaming, writing off, opening by typed code, deleting with contents, and the
    /// household's categories.
    func testPlacesStockAndSettings() throws {
        signInAndCreateHousehold()

        addFromMenu("Schrank anlegen")
        fillPlaceForm(name: "Regal")
        tap(label: "Regal")
        XCTAssertTrue(app.staticTexts["Hier liegt noch nichts."].waitForExistence(timeout: 15))
        addFromMenu("Kiste anlegen")
        fillPlaceForm(name: "Kiste A")
        XCTAssertTrue(app.staticTexts["Kiste A"].waitForExistence(timeout: 15))
        addFromMenu("Gegenstände hinzufügen")
        let itemName = element("quickadd-name")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        itemName.typeText("Schrauben")
        for _ in 0..<4 { element("quickadd-more").settledTap() }
        element("quickadd-submit").settledTap()
        XCTAssertTrue(app.staticTexts["5 × Schrauben"].waitForExistence(timeout: 20))
        element("quickadd-done").settledTap()
        XCTAssertTrue(app.staticTexts["1 Kiste · 1 Gegenstand"].waitForExistence(timeout: 15))

        // ── A whole box out and back ────────────────────────────────────────────
        tap(label: "Kiste A")
        XCTAssertTrue(element("box-place").waitForExistence(timeout: 15))
        app.buttons["Entnehmen"].firstMatch.settledTap()
        press(app.buttons["Kiste entnehmen"].firstMatch)
        let putBack = app.buttons["Zurückstellen"]
        XCTAssertTrue(putBack.waitForExistence(timeout: 15))
        shot("20_box_out")
        putBack.settledTap()
        XCTAssertTrue(app.buttons["Entnehmen"].firstMatch.waitForExistence(timeout: 15))
        backButton.settledTap()

        // ── Refill, correct, rename ─────────────────────────────────────────────
        tap(label: "Schrauben")
        XCTAssertTrue(app.staticTexts["von 5 am Platz"].waitForExistence(timeout: 15))
        app.buttons["Auffüllen"].firstMatch.settledTap()
        answerAlert(with: "3", confirm: "Hinzufügen")
        XCTAssertTrue(app.staticTexts["von 8 am Platz"].waitForExistence(timeout: 15))

        chooseFromMore("Anzahl korrigieren")
        answerAlert(with: "6", confirm: "Speichern")
        XCTAssertTrue(app.staticTexts["von 6 am Platz"].waitForExistence(timeout: 15))

        chooseFromMore("Bearbeiten")
        let editName = app.textFields["Name"].firstMatch
        XCTAssertTrue(editName.waitForExistence(timeout: 10))
        XCTAssertTrue(element("edit-photo-add").exists, "the form shows the photos and a tile to add one")
        editName.settledTap()
        editName.typeText(" M4")
        // The form offers a chip for a category that does not exist yet and ticks it.
        element("category-new").settledTap()
        answerAlert(with: "Kleinteile", confirm: "Hinzufügen")
        XCTAssertTrue(app.buttons["Kleinteile"].waitForExistence(timeout: 15))
        shot("form_item_new_category")
        app.buttons["Speichern"].firstMatch.settledTap()
        XCTAssertTrue(app.staticTexts["Schrauben M4"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Kleinteile"].waitForExistence(timeout: 15), "the new category is saved with the item")

        // ── Moving into a box: its cabinet opens to show it ─────────────────────
        element("item-move").settledTap()
        let cabinetTarget = element("move-target-Regal")
        XCTAssertTrue(cabinetTarget.waitForExistence(timeout: 15))
        XCTAssertFalse(element("move-target-Kiste A").exists, "boxes stay folded into their cabinet")
        // The arrow at the end of the row opens the cabinet.
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: window.frame.maxX - 44, dy: cabinetTarget.frame.midY)).tap()
        let nested = element("move-target-Kiste A")
        XCTAssertTrue(nested.waitForExistence(timeout: 10))
        shot("20a_move_tree")
        nested.settledTap()
        XCTAssertTrue(app.staticTexts["Kiste A"].waitForExistence(timeout: 15))

        // ── Taken out, then never coming back ───────────────────────────────────
        element("item-takeout").settledTap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        // The amount by keyboard: a tap on the number asks for it.
        element("quantity-value").settledTap()
        answerAlert(with: "2", confirm: "Übernehmen")
        element("takeout-submit").settledTap()
        let outRow = element("stock-out-row")
        XCTAssertTrue(outRow.waitForExistence(timeout: 15))
        outRow.settledTap()
        app.buttons["Als weg verbuchen"].firstMatch.settledTap()
        let book = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "verbuchen")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10))
        book.settledTap()
        XCTAssertTrue(app.staticTexts["von 4 am Platz"].waitForExistence(timeout: 15))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Verloren"].waitForExistence(timeout: 10))
        shot("21_written_off")

        // ── The last pieces go, and the item leaves the lists ───────────────────
        app.swipeDown()
        element("item-takeout").settledTap()
        app.buttons["Ist weg"].settledTap()
        app.buttons["Alle 4"].firstMatch.settledTap()
        let hide = element("takeout-hide")
        XCTAssertTrue(hide.waitForExistence(timeout: 10))
        // The switch itself sits at the trailing end of its row.
        // The row appears while the sheet grows; a tap that comes too early lands beside it.
        let gone = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "verschwindet danach aus den Listen")).firstMatch
        for _ in 0..<3 where !gone.exists {
            hide.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            _ = gone.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(gone.exists)
        shot("21a_last_pieces")
        element("takeout-submit").settledTap()
        XCTAssertTrue(element("item-left-lists").waitForExistence(timeout: 15))
        shot("21b_left_the_lists")

        backToHome()
        element("home-household").settledTap()
        press(app.buttons["Haushaltseinstellungen"].firstMatch)
        tap(label: "Aufgebraucht und ausgeblendet")
        XCTAssertTrue(element("used-up-Schrauben M4").waitForExistence(timeout: 15))
        shot("21c_used_up")

        // ── Opening by a typed code ─────────────────────────────────────────────
        backToHome()
        element("home-scan").settledTap()
        let typed = element("scan-typed")
        XCTAssertTrue(typed.waitForExistence(timeout: 10))
        typed.settledTap()
        typed.typeText("ORG:C:1")
        element("scan-submit").settledTap()
        // The used-up item is no longer among the contents. Finding the code takes a request
        // and the page several more; a busy machine needs longer.
        XCTAssertTrue(app.staticTexts["1 Kiste"].waitForExistence(timeout: 40))
        XCTAssertFalse(app.staticTexts["Schrauben M4"].exists)
        shot("22_opened_by_code")

        // ── Deleting a cabinet with everything in it ────────────────────────────
        chooseFromMore("Löschen")
        press(app.buttons["Mit Inhalt löschen"].firstMatch)
        XCTAssertTrue(app.staticTexts["Noch keine Schränke"].waitForExistence(timeout: 20))

        // ── Categories ──────────────────────────────────────────────────────────
        element("home-household").settledTap()
        press(app.buttons["Haushaltseinstellungen"].firstMatch)
        tap(label: "Kategorien und Schlagworte")
        XCTAssertTrue(app.staticTexts["Auto"].waitForExistence(timeout: 15))
        // The field for a new category is below the list of the existing ones.
        let newCategory = app.textFields["Neue Kategorie"].firstMatch
        for _ in 0..<4 where !newCategory.exists { app.swipeUp() }
        XCTAssertTrue(newCategory.waitForExistence(timeout: 10))
        newCategory.settledTap()
        newCategory.typeText("Camping\n")
        XCTAssertTrue(app.staticTexts["Camping"].waitForExistence(timeout: 15))
        shot("23_categories")
        backToHome()

        deleteHousehold()
    }

    /// Right after installing, the app asks which server holds the inventory, refuses an
    /// address where none answers, and goes on to signing in once one does.
    func testNamingTheServer() throws {
        let address = element("auth-server")
        XCTAssertTrue(address.waitForExistence(timeout: 20))
        XCTAssertFalse(element("auth-email").exists)
        shot("server_01_ask")

        let nowhere = "http://localhost:1"
        focus(address)
        address.typeText(nowhere)
        element("auth-server-connect").settledTap()
        XCTAssertTrue(element("auth-error").waitForExistence(timeout: 30))
        shot("server_02_refused")

        focus(address)
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: nowhere.count) + "http://localhost:8300")
        element("auth-server-connect").settledTap()
        XCTAssertTrue(element("auth-email").waitForExistence(timeout: 30))
        shot("server_03_sign_in")

        signIn()
        XCTAssertTrue(waitForEither(element("household-create"), element("home-title"), timeout: 25))
    }

    /// What the app keeps on the device carries it without the server: looking things up,
    /// putting new things away with a number from the reserve, changing stock. When the reserve
    /// is used up the app says so. Back in reach of the server, everything arrives there.
    func testWorkingWithoutTheServer() throws {
        signInAndCreateHousehold()
        addFromMenu("Schrank anlegen")
        fillPlaceForm(name: "Regal")
        tap(label: "Regal")
        XCTAssertTrue(app.staticTexts["Hier liegt noch nichts."].waitForExistence(timeout: 15))
        addFromMenu("Gegenstände hinzufügen")
        let itemName = element("quickadd-name")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        itemName.typeText("Schrauben")
        for _ in 0..<4 { element("quickadd-more").settledTap() }
        element("quickadd-submit").settledTap()
        XCTAssertTrue(app.staticTexts["5 × Schrauben"].waitForExistence(timeout: 20))
        element("quickadd-done").settledTap()
        backToHome()
        XCTAssertFalse(element("sync-notice").exists, "in step with the server there is nothing to say")
        // Time for the app to top up its reserve of numbers before the server goes away.
        RunLoop.current.run(until: Date().addingTimeInterval(4))

        // ── No server ───────────────────────────────────────────────────────────
        relaunch(["--offline", "--small-reserve"])
        let notice = element("sync-notice")
        XCTAssertTrue(element("cabinet-row-Regal").waitForExistence(timeout: 20), "the inventory shows from the device")
        XCTAssertTrue(notice.waitForExistence(timeout: 20))
        XCTAssertTrue(notice.label.contains("Offline"), notice.label)
        XCTAssertTrue(notice.label.contains("Noch 3 Nummern"), notice.label)
        shot("30_offline_home")

        tap(label: "Regal")
        XCTAssertTrue(element("item-row-Schrauben").waitForExistence(timeout: 15))
        addFromMenu("Gegenstände hinzufügen")
        XCTAssertTrue(itemName.waitForExistence(timeout: 10))
        XCTAssertTrue(element("numbers-note").waitForExistence(timeout: 10), "few numbers left: the sheet says so")
        itemName.typeText("Dübel\n")
        XCTAssertTrue(app.staticTexts["Dübel"].waitForExistence(timeout: 20))
        itemName.settledTap()
        itemName.typeText("Nägel\n")
        XCTAssertTrue(app.staticTexts["Nägel"].waitForExistence(timeout: 20))
        shot("31_offline_quick_add")

        // The third new thing takes the last number: the app reminds that more need the server.
        itemName.settledTap()
        itemName.typeText("Haken\n")
        let usedUp = app.alerts["Vorrat an Nummern aufgebraucht"]
        XCTAssertTrue(usedUp.waitForExistence(timeout: 20))
        shot("32_numbers_used_up")
        usedUp.buttons["OK"].settledTap()
        XCTAssertTrue(app.staticTexts["Haken"].waitForExistence(timeout: 10))
        itemName.settledTap()
        itemName.typeText("Zange")
        XCTAssertFalse(element("quickadd-submit").isEnabled, "nothing new without a number")
        XCTAssertTrue(element("numbers-note").label.contains("aufgebraucht"), element("numbers-note").label)
        shot("33_no_numbers_left")
        element("quickadd-done").settledTap()
        XCTAssertTrue(element("item-row-Haken").waitForExistence(timeout: 15))
        XCTAssertFalse(element("item-row-Zange").exists)

        // Stock changes offline as well.
        tap(label: "Schrauben")
        XCTAssertTrue(app.staticTexts["von 5 am Platz"].waitForExistence(timeout: 15))
        element("item-takeout").settledTap()
        XCTAssertTrue(element("takeout-submit").waitForExistence(timeout: 10))
        element("takeout-submit").settledTap()
        XCTAssertTrue(element("stock-out-row").waitForExistence(timeout: 15))
        app.buttons["Auffüllen"].firstMatch.settledTap()
        answerAlert(with: "3", confirm: "Hinzufügen")
        XCTAssertTrue(app.staticTexts["von 8 am Platz"].waitForExistence(timeout: 15))
        shot("34_offline_item")
        backToHome()

        // Three new things, one taken out, one refilled.
        let waiting = NSPredicate(format: "label CONTAINS %@", "5 Änderungen warten")
        XCTAssertEqual(
            XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: waiting, object: notice)], timeout: 15), .completed,
            notice.label)
        XCTAssertTrue(notice.label.contains("Keine Nummern mehr"), notice.label)
        XCTAssertTrue(element("home-out").exists)
        let search = app.searchFields.firstMatch
        focus(search)
        search.typeText("Düb")
        XCTAssertTrue(element("search-hit-Dübel").waitForExistence(timeout: 15), "search works on the device")
        shot("35_offline_search")
        closeSearch()

        // ── The server is back ──────────────────────────────────────────────────
        relaunch(["--small-reserve"])
        XCTAssertTrue(element("cabinet-row-Regal").waitForExistence(timeout: 20))
        XCTAssertTrue(notice.waitForNonExistence(timeout: 40), "everything that waited went out")
        XCTAssertFalse(element("sync-problems").exists)
        shot("36_back_online")

        // Signing in anew removes the device's copy: what shows now is what the server has.
        relaunch(["--reset-session"])
        signIn()
        let entry = element("household-\(household)")
        XCTAssertTrue(waitForEither(entry, element("cabinet-row-Regal"), timeout: 25))
        if entry.exists { entry.settledTap() }
        tap(label: "Regal")
        for title in ["Dübel", "Haken", "Nägel", "Schrauben"] {
            XCTAssertTrue(element("item-row-\(title)").waitForExistence(timeout: 15), title)
        }
        tap(label: "Schrauben")
        XCTAssertTrue(app.staticTexts["von 8 am Platz"].waitForExistence(timeout: 15))
        XCTAssertTrue(element("stock-out-row").exists)
        shot("37_server_has_it")
        backToHome()

        deleteHousehold()
    }

    /// Signs in and opens a household made for this test run.
    private func signInAndCreateHousehold(checkingWrongPassword: Bool = false) {
        signIn(checkingWrongPassword: checkingWrongPassword)

        // ── A household of its own ──────────────────────────────────────────────
        let create = element("household-create")
        let homeTitle = element("home-title")
        XCTAssertTrue(waitForEither(create, homeTitle, timeout: 25))
        if homeTitle.exists {
            homeTitle.settledTap()
            press(app.buttons["Haushalte verwalten"].firstMatch)
            XCTAssertTrue(create.waitForExistence(timeout: 10))
        }
        create.settledTap()
        let nameField = app.alerts.firstMatch.textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.typeText(household)
        app.alerts.firstMatch.buttons["Anlegen"].settledTap()
        let title = element("home-title")
        XCTAssertTrue(title.waitForExistence(timeout: 20))
        XCTAssertTrue(title.label.contains(household), title.label)
    }

    private func signIn(checkingWrongPassword: Bool = false) {
        // ── Sign in: a wrong password keeps the address ─────────────────────────
        let email = element("auth-email")
        XCTAssertTrue(email.waitForExistence(timeout: 20))
        shot("01_login")
        focus(email)
        email.typeText("e2e-test@organizer.test")
        let password = element("auth-password")
        if checkingWrongPassword {
            focus(password)
            password.typeText("wrong-password")
            element("auth-submit").settledTap()
            XCTAssertTrue(element("auth-error").waitForExistence(timeout: 15))
            XCTAssertEqual(email.value as? String, "e2e-test@organizer.test")
        }
        focus(password)
        password.typeText("e2e-test-local-only")
        element("auth-submit").settledTap()
    }

    /// Taps an element once it can be hit. Right after going back, a screen is still sliding
    /// in: its elements exist but are not where a tap would reach them.
    private func tapWhenHittable(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: target)
        XCTAssertEqual(XCTWaiter().wait(for: [hittable], timeout: 15), .completed, "\(target) cannot be tapped", file: file, line: line)
        target.settledTap()
    }

    /// Taps a text field until it has the keyboard; right after a screen changed, the first tap
    /// can land before the field takes it.
    private func focus(_ field: XCUIElement) {
        for _ in 0..<3 {
            field.settledTap()
            let focused = NSPredicate(format: "hasKeyboardFocus == true")
            if XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: focused, object: field)], timeout: 3) == .completed {
                return
            }
        }
        XCTFail("the field did not take the keyboard: \(field)")
    }

    /// Deletes the household of this test run from its settings.
    private func deleteHousehold() {
        element("home-household").settledTap()
        press(app.buttons["Haushaltseinstellungen"].firstMatch)
        let delete = app.buttons["Haushalt löschen"]
        XCTAssertTrue(delete.waitForExistence(timeout: 15))
        app.swipeUp()
        delete.settledTap()
        app.buttons["Endgültig löschen"].settledTap()
        // Gone once the start screen shows another household, or the list of households without it.
        let title = element("home-title")
        let end = Date().addingTimeInterval(20)
        var isGone = false
        while !isGone, Date() < end {
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
            isGone = title.exists ? !title.label.contains(household) : !app.buttons["household-\(household)"].exists
        }
        XCTAssertTrue(isGone, "the deleted household is still there")
    }

    /// Opens the "more" menu of a detail page and chooses an entry.
    private func chooseFromMore(_ title: String) {
        app.buttons["Mehr"].firstMatch.settledTap()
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
        app.alerts.firstMatch.buttons[confirm].settledTap()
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
            target.settledTap()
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

    /// Chooses an entry of the plus menu. The system's menus expose their entries by title.
    private func addFromMenu(_ entry: String) {
        let plus = element("add-button")
        XCTAssertTrue(plus.waitForExistence(timeout: 15))
        plus.settledTap()
        press(app.buttons[entry].firstMatch)
    }

    /// Closes the print sheet, which has no button for it: a tap on the dimmed screen above
    /// it, and a long swipe down should that not have done it.
    private func dragPrintSheetAway() {
        let preview = app.images["Vorschau des Etiketts"].firstMatch
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        if !preview.waitForNonExistence(timeout: 4) { app.swipeDown(velocity: .fast) }
    }

    private func fillPlaceForm(name: String) {
        let field = element("place-name")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.settledTap()
        field.typeText(name)
        shot("form_\(name)")
        element("place-save").settledTap()
    }

    /// The button that leads one screen back; the start screen has none.
    private var backButton: XCUIElement { app.navigationBars.buttons["BackButton"].firstMatch }

    /// Goes back until the start screen shows. While its search is open, the start screen has
    /// no title bar, only the search field.
    private func backToHome() {
        let home = element("home-household")
        let search = app.searchFields.firstMatch
        for _ in 0..<6 where !home.exists {
            guard backButton.waitForExistence(timeout: 3) else { break }
            backButton.settledTap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        }
        XCTAssertTrue(waitForEither(home, search, timeout: 10))
    }

    /// Ends the search on the start screen.
    private func closeSearch() {
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Schließen", "Abbrechen", "Close", "Cancel"])).firstMatch
        tapWhenHittable(close)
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

extension XCUIElement {
    /// Taps once the element can be hit and has stopped moving.
    ///
    /// A sheet that is sliding up or a page that is sliding in already has its buttons, but a
    /// tap aimed at them lands where they were a moment ago. The server answers within
    /// milliseconds, so the test is otherwise faster than the animations.
    @MainActor
    func settledTap(timeout: TimeInterval = 15) {
        let deadline = Date().addingTimeInterval(timeout)
        var last = CGRect.null
        while Date() < deadline {
            if exists, isHittable {
                let now = frame
                if now == last { break }
                last = now
            } else {
                last = .null
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        tap()
    }
}
