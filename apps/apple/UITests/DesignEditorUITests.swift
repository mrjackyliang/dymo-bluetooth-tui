import XCTest;

///
/// Design Editor UI Tests.
///
/// Exercises the persisted design journey in the installed iOS and macOS app.
/// A deterministic demo printer supplies device-owned dimensions without
/// contacting Bluetooth, USB, or iCloud during the test.
///
/// - Since: 1.0.0
///
internal final class DesignEditorUITests: XCTestCase {
    private var app: XCUIApplication!;

    ///
    /// Design Editor UI Tests - Set Up.
    ///
    /// Launches with a clean isolated library and one paired demo printer.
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
    /// Design Editor UI Tests - Tear Down.
    ///
    /// - Since: 1.0.0
    ///
    override internal func tearDown() {
        app.terminate();
        app = nil;
        super.tearDown();
    }

    ///
    /// Design Editor UI Tests - Create Edit Reopen And Delete.
    ///
    /// Verifies fixed device dimensions, save persistence across a process
    /// relaunch, modification of both title and content, and final deletion.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCreateEditReopenAndDeleteDesign() {
        openCreate();
        let template = element("ivrato.create.template.label");
        XCTAssertTrue(template.waitForExistence(timeout: 15));
        makeHittable(template);
        template.tap();

        selectTool("document");
        let nameField = element("ivrato.editor.name");
        XCTAssertTrue(nameField.waitForExistence(timeout: 10));
        replaceText(in: nameField, with: "Morning label");
        dismissKeyboardIfNeeded();

        selectTool("text");
        let textEditor = element("ivrato.editor.text");
        makeHittable(textEditor);
        replaceText(in: textEditor, with: "Tested through UI");
        dismissKeyboardIfNeeded();
        XCTAssertFalse(app.staticTexts["Printer and Print Area"].exists);
        XCTAssertFalse(app.textFields["Width"].exists);
        XCTAssertFalse(app.textFields["Height"].exists);
        saveDesign();

        app.terminate();
        launch(resetStorage: false);
        openCreate();

        let savedDesign = element("ivrato.create.saved-design");
        makeHittable(savedDesign);
        XCTAssertTrue(savedDesign.label.contains("Morning label"));
        savedDesign.tap();

        selectTool("document");
        let reopenedNameField = element("ivrato.editor.name");
        XCTAssertTrue(reopenedNameField.waitForExistence(timeout: 10));
        XCTAssertEqual(stringValue(of: reopenedNameField), "Morning label");
        replaceText(in: reopenedNameField, with: "Morning label revised");
        dismissKeyboardIfNeeded();

        selectTool("text");
        let reopenedTextEditor = element("ivrato.editor.text");
        makeHittable(reopenedTextEditor);
        XCTAssertTrue(stringValue(of: reopenedTextEditor).contains("Tested through UI"));

        replaceText(in: reopenedTextEditor, with: "Edited after reopening");
        dismissKeyboardIfNeeded();
        saveDesign();

        let deleteButton = element("ivrato.editor.delete");
        makeHittable(deleteButton);
        deleteButton.tap();

        let confirmDeleteButton = element("ivrato.editor.confirm-delete");
        XCTAssertTrue(confirmDeleteButton.waitForExistence(timeout: 10));
        confirmDeleteButton.tap();

        XCTAssertTrue(app.staticTexts["No Saved Designs"].waitForExistence(timeout: 10));
        XCTAssertFalse(element("ivrato.create.saved-design").exists);
    }

    ///
    /// Design Editor UI Tests - Open Create.
    ///
    /// Selects the platform-specific destination because Home is the default.
    ///
    /// - Since: 1.0.0
    ///
    private func openCreate() {
        #if os(macOS)
        let create = element("ivrato.sidebar.create");
        #else
        let create = element("ivrato.tab.create");
        #endif
        XCTAssertTrue(create.waitForExistence(timeout: 15));
        makeHittable(create);
        create.tap();
    }

    ///
    /// Design Editor UI Tests - Select Tool.
    ///
    /// Opens the contextual inspector used by the redesigned editor.
    ///
    /// - Parameter name: Stable editor tool identifier.
    ///
    /// - Since: 1.0.0
    ///
    private func selectTool(_ name: String) {
        let tool = element("ivrato.editor.tool.\(name)");
        XCTAssertTrue(tool.waitForExistence(timeout: 10));
        makeHittable(tool);
        tool.tap();
    }

    ///
    /// Design Editor UI Tests - Launch.
    ///
    /// - Parameter resetStorage: Whether the isolated app library is cleared.
    ///
    /// - Since: 1.0.0
    ///
    private func launch(resetStorage: Bool) {
        app.launchArguments = [
            "--ivrato-ui-testing",
            "--ivrato-seed-demo-printer",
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
    /// Design Editor UI Tests - Element.
    ///
    /// Finds an accessibility identifier without assuming a platform-specific
    /// SwiftUI element type.
    ///
    /// - Parameter identifier: Accessibility identifier.
    /// - Returns: First matching interface element.
    ///
    /// - Since: 1.0.0
    ///
    private func element(_ identifier: String) -> XCUIElement {
        return app.descendants(matching: .any)[identifier].firstMatch;
    }

    ///
    /// Design Editor UI Tests - Save Design.
    ///
    /// Scrolls the platform-specific editor when needed and waits for the
    /// persisted success state rather than racing the asynchronous save.
    ///
    /// - Since: 1.0.0
    ///
    private func saveDesign() {
        let saveButton = element("ivrato.editor.save");
        makeHittable(saveButton);
        saveButton.tap();
        XCTAssertTrue(element("ivrato.editor.save-status").waitForExistence(timeout: 10));
    }

    ///
    /// Design Editor UI Tests - Replace Text.
    ///
    /// Replaces editable text with keyboard input on either Apple platform.
    ///
    /// - Parameters:
    ///   - element: Editable field or text view.
    ///   - text: Replacement text.
    ///
    /// - Since: 1.0.0
    ///
    private func replaceText(in element: XCUIElement, with text: String) {
        makeHittable(element);
        element.tap();

        #if os(macOS)
        element.typeKey("a", modifierFlags: .command);
        element.typeText(text);
        #else
        let currentValue = stringValue(of: element);

        if !currentValue.isEmpty {
            element.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count));
        }

        element.typeText(text);
        #endif
    }

    ///
    /// Design Editor UI Tests - String Value.
    ///
    /// - Parameter element: Interface element whose value is text.
    /// - Returns: Text value or an empty string.
    ///
    /// - Since: 1.0.0
    ///
    private func stringValue(of element: XCUIElement) -> String {
        return element.value as? String ?? "";
    }

    ///
    /// Design Editor UI Tests - Dismiss Keyboard If Needed.
    ///
    /// Clears the iOS software keyboard before scrolling the editor form.
    /// macOS text entry does not cover or intercept the inspector scroll view.
    ///
    /// - Since: 1.0.0
    ///
    private func dismissKeyboardIfNeeded() {
        #if os(iOS)
        let keyboard = app.keyboards.firstMatch;

        if keyboard.exists {
            let doneButton = element("ivrato.editor.keyboard-done");

            if doneButton.waitForExistence(timeout: 3) {
                doneButton.tap();
            } else {
                keyboard.swipeDown();
            }

            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 3));
        }
        #endif
    }

    ///
    /// Design Editor UI Tests - Make Hittable.
    ///
    /// Brings controls inside an iOS form or Mac inspector into view.
    ///
    /// - Parameter element: Control to reveal.
    ///
    /// - Since: 1.0.0
    ///
    private func makeHittable(_ element: XCUIElement) {
        var attempts = 0;

        while (!element.exists || !element.isHittable) && attempts < 8 {
            scrollEditorForward();
            attempts += 1;
        }

        XCTAssertTrue(element.exists);
        XCTAssertTrue(
            element.isHittable,
            "Element \(element.identifier) remained non-hittable at \(element.frame); collection frame: \(app.collectionViews.firstMatch.frame); scroll frame: \(app.scrollViews.firstMatch.frame)"
        );
    }

    ///
    /// Design Editor UI Tests - Scroll Editor Forward.
    ///
    /// Targets the native scrolling surface used by SwiftUI Form. Swiping the
    /// application root does not move Form content on every iOS release.
    ///
    /// - Since: 1.0.0
    ///
    private func scrollEditorForward() {
        let collectionView = app.collectionViews.firstMatch;

        if collectionView.exists {
            collectionView.swipeUp();
            return;
        }

        let scrollView = app.scrollViews.firstMatch;

        if scrollView.exists {
            scrollView.swipeUp();
            return;
        }

        app.swipeUp();
    }
}
