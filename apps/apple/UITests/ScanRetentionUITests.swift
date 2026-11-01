import XCTest;

///
/// Scan Retention UI Tests.
///
/// Exercises acquisition, crop review, global save preference persistence, and
/// the resulting Library description in the installed iOS and macOS app.
///
/// - Since: 1.0.0
///
internal final class ScanRetentionUITests: XCTestCase {
    private var app: XCUIApplication!;

    ///
    /// Scan Retention UI Tests - Set Up.
    ///
    /// Starts with isolated app storage and deterministic simulated devices.
    ///
    /// - Since: 1.0.0
    ///
    override internal func setUp() {
        super.setUp();
        continueAfterFailure = false;
        app = XCUIApplication();
        launch(resetStorage: true);
    }

    ///
    /// Scan Retention UI Tests - Tear Down.
    ///
    /// - Since: 1.0.0
    ///
    override internal func tearDown() {
        app.terminate();
        app = nil;
        super.tearDown();
    }

    ///
    /// Scan Retention UI Tests - Saves Crop And Reuses Preference.
    ///
    /// Chooses cropped-only after automatic edge detection, verifies the saved
    /// Library type, then relaunches and confirms the global choice is reused.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSavesCropAndReusesPreference() {
        openDevices();
        pairDemoScanner();
        openDemoScanner();
        startDemoScan();

        let topLeftCorner = element("ivrato.scan-review.crop.topLeft");
        XCTAssertTrue(topLeftCorner.waitForExistence(timeout: 15));
        let zoomIn = element("ivrato.scan-review.zoom-in");
        XCTAssertTrue(zoomIn.waitForExistence(timeout: 15));
        makeHittable(zoomIn);
        zoomIn.tap();
        let zoomLevel = element("ivrato.scan-review.zoom-level");
        XCTAssertTrue(zoomLevel.waitForExistence(timeout: 10));
        XCTAssertEqual(zoomLevel.label, "150%");

        let picker = element("ivrato.scan-review.save-option");
        XCTAssertTrue(picker.waitForExistence(timeout: 15));
        let croppedOption = element("ivrato.scan-review.option.cropped");
        makeHittable(croppedOption);
        croppedOption.tap();
        XCTAssertEqual(picker.value as? String, "cropped");

        let saveButton = element("ivrato.scan-review.save");
        makeHittable(saveButton);
        waitUntilEnabled(saveButton);
        saveButton.tap();
        XCTAssertTrue(saveButton.waitForNonExistence(timeout: 15));

        openLibrary();
        XCTAssertTrue(app.staticTexts["Photo scan"].firstMatch.waitForExistence(timeout: 15));
        XCTAssertTrue(app.staticTexts["CROPPED SCAN"].firstMatch.waitForExistence(timeout: 10));

        app.terminate();
        launch(resetStorage: false);
        openDevices();
        openDemoScanner();
        startDemoScan();

        let reopenedPicker = element("ivrato.scan-review.save-option");
        XCTAssertTrue(reopenedPicker.waitForExistence(timeout: 15));
        XCTAssertEqual(reopenedPicker.value as? String, "cropped");
        let discardButton = element("ivrato.scan-review.discard");
        makeHittable(discardButton);
        discardButton.tap();
        XCTAssertTrue(discardButton.waitForNonExistence(timeout: 10));
    }

    ///
    /// Scan Retention UI Tests - Both Shows Cropped Scan By Default.
    ///
    /// Keeps the original and crop, then verifies Library presents the reviewed
    /// crop while retaining the original as a separate saved file.
    ///
    /// - Since: 1.0.0
    ///
    internal func testBothShowsCroppedScanByDefault() {
        openDevices();
        pairDemoScanner();
        openDemoScanner();
        startDemoScan();

        let picker = element("ivrato.scan-review.save-option");
        XCTAssertEqual(picker.value as? String, "both");

        let saveButton = element("ivrato.scan-review.save");
        makeHittable(saveButton);
        waitUntilEnabled(saveButton);
        saveButton.tap();
        XCTAssertTrue(saveButton.waitForNonExistence(timeout: 15));

        openLibrary();
        let savedScan = app.staticTexts["Photo scan"].firstMatch;
        XCTAssertTrue(savedScan.waitForExistence(timeout: 15));
        makeHittable(savedScan);
        savedScan.tap();

        XCTAssertTrue(app.staticTexts["Cropped scan"].firstMatch.waitForExistence(timeout: 15));
        XCTAssertTrue(
            app.staticTexts[
                "The reviewed crop is shown here. The complete original is preserved for export and future edits."
            ].firstMatch.waitForExistence(timeout: 10)
        );
    }

    ///
    /// Scan Retention UI Tests - Starts Categorized Scan From Home.
    ///
    /// Verifies the scanner-first entry point, in-session category creation,
    /// acquisition review, and category metadata shown in Library.
    ///
    /// - Since: 1.0.0
    ///
    internal func testStartsCategorizedScanFromHome() {
        openDevices();
        pairDemoScanner();
        openHome();

        let scanner = element("ivrato.home.scanner.ivrato.simulated.scanner.one");
        XCTAssertTrue(scanner.waitForExistence(timeout: 15));
        makeHittable(scanner);
        scanner.tap();

        let createCategory = element("ivrato.category.create");
        XCTAssertTrue(createCategory.waitForExistence(timeout: 15));
        makeHittable(createCategory);
        createCategory.tap();

        let categoryDialog = app.alerts["Create a Category"];
        XCTAssertTrue(categoryDialog.waitForExistence(timeout: 10));
        let categoryField = categoryDialog.textFields.firstMatch;
        XCTAssertTrue(categoryField.waitForExistence(timeout: 10));
        categoryField.tap();
        categoryField.typeText("Receipts");
        categoryDialog.buttons["Create"].tap();
        XCTAssertTrue(categoryDialog.waitForNonExistence(timeout: 10));

        let startButton = element("ivrato.scan-dialog.start");
        XCTAssertTrue(startButton.waitForExistence(timeout: 10));
        makeHittable(startButton);
        startButton.tap();
        XCTAssertTrue(element("ivrato.scan-review.save-option").waitForExistence(timeout: 15));

        let saveButton = element("ivrato.scan-review.save");
        makeHittable(saveButton);
        waitUntilEnabled(saveButton);
        saveButton.tap();
        XCTAssertTrue(saveButton.waitForNonExistence(timeout: 15));

        openLibrary();
        XCTAssertTrue(app.staticTexts["Receipts"].firstMatch.waitForExistence(timeout: 15));
        XCTAssertTrue(app.staticTexts["Photo scan"].firstMatch.exists);
    }

    ///
    /// Scan Retention UI Tests - Automatic Scan Queues Next Acquisition.
    ///
    /// Turning on automatic mode begins acquisition and, after one review is
    /// discarded, opens review for the next simulated acquisition.
    ///
    /// - Since: 1.0.0
    ///
    internal func testAutomaticScanQueuesNextAcquisition() {
        openDevices();
        pairDemoScanner();
        openHome();

        let scanner = element("ivrato.home.scanner.ivrato.simulated.scanner.one");
        XCTAssertTrue(scanner.waitForExistence(timeout: 15));
        makeHittable(scanner);
        scanner.tap();

        let automaticToggle = element("ivrato.scan-dialog.auto");
        XCTAssertTrue(automaticToggle.waitForExistence(timeout: 15));
        makeHittable(automaticToggle);
        automaticToggle.coordinate(
            withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)
        ).tap();
        XCTAssertEqual(automaticToggle.value as? String, "1");

        let firstReview = element("ivrato.scan-review.save-option");
        XCTAssertTrue(firstReview.waitForExistence(timeout: 15));
        XCTAssertTrue(app.navigationBars["Review Scan 1"].exists);
        let discardButton = element("ivrato.scan-review.discard");
        makeHittable(discardButton);
        discardButton.tap();

        let nextReview = element("ivrato.scan-review.save-option");
        XCTAssertTrue(nextReview.waitForExistence(timeout: 15));
        XCTAssertTrue(app.navigationBars["Review Scan 2"].waitForExistence(timeout: 15));
    }

    ///
    /// Scan Retention UI Tests - iCloud Sync Can Be Disabled.
    ///
    /// Verifies the application-wide opt-out survives a process relaunch.
    ///
    /// - Since: 1.0.0
    ///
    internal func testICloudSyncCanBeDisabledAndPersists() {
        openSettings();

        let syncToggle = element("ivrato.settings.icloud-sync");
        XCTAssertTrue(syncToggle.waitForExistence(timeout: 15));
        makeHittable(syncToggle);

        if syncToggle.value as? String != "0" {
            syncToggle.coordinate(
                withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)
            ).tap();
        }

        waitUntilValue(syncToggle, equals: "0");
        XCTAssertTrue(app.staticTexts["Your Library stays on this device until you turn sync on again."].exists);

        app.terminate();
        launch(resetStorage: false);
        openSettings();

        let reopenedToggle = element("ivrato.settings.icloud-sync");
        XCTAssertTrue(reopenedToggle.waitForExistence(timeout: 15));
        waitUntilValue(reopenedToggle, equals: "0");
    }

    ///
    /// Scan Retention UI Tests - Open Home.
    ///
    /// - Since: 1.0.0
    ///
    private func openHome() {
        #if os(macOS)
        let home = element("ivrato.sidebar.home");
        #else
        let home = element("ivrato.tab.home");
        #endif
        XCTAssertTrue(home.waitForExistence(timeout: 15));
        makeHittable(home);
        home.tap();
    }

    ///
    /// Scan Retention UI Tests - Open Devices.
    ///
    /// Selects the platform's native tab or sidebar destination.
    ///
    /// - Since: 1.0.0
    ///
    private func openDevices() {
        #if os(macOS)
        let devices = element("ivrato.sidebar.devices");
        #else
        let devices = element("ivrato.tab.devices");
        #endif
        XCTAssertTrue(devices.waitForExistence(timeout: 15));
        makeHittable(devices);
        devices.tap();
    }

    ///
    /// Scan Retention UI Tests - Open Library.
    ///
    /// Selects the platform's Library destination after the review sheet closes.
    ///
    /// - Since: 1.0.0
    ///
    private func openLibrary() {
        let closeScanDialog = element("ivrato.scan-dialog.close");
        if closeScanDialog.exists {
            makeHittable(closeScanDialog);
            closeScanDialog.tap();
            XCTAssertTrue(closeScanDialog.waitForNonExistence(timeout: 10));
        }

        #if os(macOS)
        let library = element("ivrato.sidebar.library");
        #else
        let library = element("ivrato.tab.library");
        #endif
        XCTAssertTrue(library.waitForExistence(timeout: 15));
        makeHittable(library);
        library.tap();
    }

    ///
    /// Scan Retention UI Tests - Open Settings.
    ///
    /// Selects the application-wide settings destination.
    ///
    /// - Since: 1.0.0
    ///
    private func openSettings() {
        #if os(macOS)
        let settings = element("ivrato.sidebar.settings");
        #else
        let settings = element("ivrato.tab.settings");
        #endif
        XCTAssertTrue(settings.waitForExistence(timeout: 15));
        makeHittable(settings);
        settings.tap();
    }

    ///
    /// Scan Retention UI Tests - Pair Demo Scanner.
    ///
    /// Adds the scanner through the same pairing sheet used by the product.
    ///
    /// - Since: 1.0.0
    ///
    private func pairDemoScanner() {
        let pairButton = element("ivrato.devices.pair");
        XCTAssertTrue(pairButton.waitForExistence(timeout: 15));
        makeHittable(pairButton);
        pairButton.tap();

        let addScanner = element("ivrato.pair.add.ivrato.simulated.scanner.one");
        XCTAssertTrue(addScanner.waitForExistence(timeout: 15));
        makeHittable(addScanner);
        addScanner.tap();
    }

    ///
    /// Scan Retention UI Tests - Open Demo Scanner.
    ///
    /// Opens the already paired scanner from the device collection.
    ///
    /// - Since: 1.0.0
    ///
    private func openDemoScanner() {
        let scanner = element("ivrato.devices.device.ivrato.simulated.scanner.one");
        XCTAssertTrue(scanner.waitForExistence(timeout: 15));
        makeHittable(scanner);
        scanner.tap();
    }

    ///
    /// Scan Retention UI Tests - Start Demo Scan.
    ///
    /// Acquires the deterministic image and waits for initial review.
    ///
    /// - Since: 1.0.0
    ///
    private func startDemoScan() {
        let scanButton = element("ivrato.device.scan");
        XCTAssertTrue(scanButton.waitForExistence(timeout: 15));
        makeHittable(scanButton);
        scanButton.tap();

        let startButton = element("ivrato.scan-dialog.start");
        XCTAssertTrue(startButton.waitForExistence(timeout: 15));
        makeHittable(startButton);
        startButton.tap();
        XCTAssertTrue(element("ivrato.scan-review.save-option").waitForExistence(timeout: 15));
    }

    ///
    /// Scan Retention UI Tests - Launch.
    ///
    /// - Parameter resetStorage: Whether to clear the isolated Library and preferences.
    ///
    /// - Since: 1.0.0
    ///
    private func launch(resetStorage: Bool) {
        app.launchArguments = [
            "--ivrato-ui-testing",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ];

        if resetStorage {
            app.launchArguments.append("--ivrato-reset-ui-testing");
        }

        app.launch();
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15));
    }

    ///
    /// Scan Retention UI Tests - Element.
    ///
    /// Finds an identifier without assuming a platform-specific control type.
    ///
    /// - Since: 1.0.0
    ///
    private func element(_ identifier: String) -> XCUIElement {
        return app.descendants(matching: .any)[identifier].firstMatch;
    }

    ///
    /// Scan Retention UI Tests - Wait Until Enabled.
    ///
    /// Waits for automatic crop detection to make the save action valid.
    ///
    /// - Since: 1.0.0
    ///
    private func waitUntilEnabled(_ element: XCUIElement) {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == true"),
            object: element
        );
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed);
    }

    ///
    /// Scan Retention UI Tests - Wait Until Value.
    ///
    /// Waits for an asynchronous SwiftUI binding to publish its control value.
    ///
    /// - Parameters:
    ///   - element: Control whose accessibility value should settle.
    ///   - value: Expected accessibility value.
    ///
    /// - Since: 1.0.0
    ///
    private func waitUntilValue(_ element: XCUIElement, equals value: String) {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", value),
            object: element
        );
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed);
    }

    ///
    /// Scan Retention UI Tests - Make Hittable.
    ///
    /// Brings controls inside a form or scrolling workspace into view.
    ///
    /// - Since: 1.0.0
    ///
    private func makeHittable(_ element: XCUIElement) {
        var attempts = 0;

        while (!element.exists || !element.isHittable) && attempts < 8 {
            let reviewControls = self.element("ivrato.scan-review.controls");
            let collectionView = app.collectionViews.firstMatch;
            let scrollView = app.scrollViews.firstMatch;

            if reviewControls.exists {
                reviewControls.swipeUp();
            } else if collectionView.exists {
                collectionView.swipeUp();
            } else if scrollView.exists {
                scrollView.swipeUp();
            } else {
                app.swipeUp();
            }

            attempts += 1;
        }

        XCTAssertTrue(element.exists);

        if !element.isHittable {
            let screenshot = XCTAttachment(screenshot: app.screenshot());
            screenshot.name = "Unreachable \(element.identifier)";
            screenshot.lifetime = .keepAlways;
            add(screenshot);
            XCTFail(
                "\(element.identifier) remained unreachable at \(element.frame) after scrolling the review controls."
            );
        }
    }
}
