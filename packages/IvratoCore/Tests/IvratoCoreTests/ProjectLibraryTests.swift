import Foundation;
import ImageIO;
import XCTest;
@testable import IvratoCore;

///
/// Project Library Tests.
///
/// Exercises editable project storage and original image retention.
/// The UI uses this store before physical devices are available.
///
/// - Since: 1.0.0
///
internal final class ProjectLibraryTests: XCTestCase {
    ///
    /// Project Library Tests - Saves Device Canvas Below Ten Millimeters.
    ///
    /// Device-owned print bands can be physically smaller than the editor's
    /// original 10 mm draft limit. A saved DYMO job must reopen as an editable
    /// copy without failing project validation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSavesDeviceCanvasBelowTenMillimeters() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = ProjectLibrary(rootURL: rootURL);
        let draft = DesignProject(
            title: "DYMO editable copy",
            category: .label,
            canvasWidthMillimeters: DYMOLetraTagProfile.printableWidthMillimeters,
            canvasHeightMillimeters: DYMOLetraTagProfile.printableHeightMillimeters,
            text: "L 1 R"
        );
        let saved = try await library.save(draft);
        let reopenedProjects = try await library.projects();
        let reopened = try XCTUnwrap(reopenedProjects.first);

        XCTAssertTrue(draft.hasValidCanvasDimensions);
        XCTAssertEqual(saved.canvasWidthMillimeters, 15.875, accuracy: 0.0001);
        XCTAssertEqual(saved.canvasHeightMillimeters, 4.7625, accuracy: 0.0001);
        XCTAssertEqual(reopened, saved);
    }

    ///
    /// Project Library Tests - Saves And Reopens Editable Design.
    ///
    /// Verifies text settings and imported bytes survive an edit cycle.
    /// Removing an image clears only the project's copied asset.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSavesAndReopensEditableDesign() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = ProjectLibrary(rootURL: rootURL);
        let scanner = SimulatedScannerAdapter();
        let scannerDevices = try await scanner.discover();
        let scannerDevice = try XCTUnwrap(scannerDevices.first);
        let scannedImage = try await scanner.scan(on: scannerDevice);
        let imageData = scannedImage.imageData;
        let draft = DesignProject(
            title: "  My label  ",
            category: .label,
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30,
            text: "Archive box",
            fontFamily: "Helvetica",
            textAlignment: .leading,
            textColor: DesignColor(red: 0.2, green: 0.3, blue: 0.4),
            imagePlacement: DesignImagePlacement(
                contentMode: .fit,
                scale: 1.25,
                horizontalOffset: 0.2,
                rotationDegrees: 12,
                opacity: 0.8
            )
        );
        let saved = try await library.save(draft, importedImageData: imageData, imageExtension: "PNG");
        let reopenedProjects = try await library.projects();
        let reopenedImage = try await library.imageData(for: saved);
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithData(imageData as CFData, nil));
        let preview = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil));

        XCTAssertEqual(reopenedProjects.count, 1);
        XCTAssertEqual(reopenedProjects.first?.title, "My label");
        XCTAssertEqual(reopenedProjects.first?.category, .label);
        XCTAssertEqual(reopenedProjects.first?.text, "Archive box");
        XCTAssertEqual(reopenedProjects.first?.fontFamily, "Helvetica");
        XCTAssertEqual(reopenedProjects.first?.textAlignment, .leading);
        XCTAssertEqual(reopenedProjects.first?.textColor.red, 0.2);
        XCTAssertEqual(reopenedProjects.first?.imagePlacement, draft.imagePlacement);
        XCTAssertEqual(reopenedImage, imageData);
        XCTAssertEqual(preview.width, 640);

        var edited = saved;
        edited.text = "Photo box";
        let editedSaved = try await library.save(edited);
        let retainedImage = try await library.imageData(for: editedSaved);
        XCTAssertEqual(retainedImage, imageData);

        edited.imageFilename = nil;
        let withoutImage = try await library.save(edited);
        let removedImage = try await library.imageData(for: withoutImage);
        let remainingProjects = try await library.projects();
        XCTAssertNil(removedImage);
        XCTAssertEqual(remainingProjects.count, 1);
    }

    ///
    /// Project Library Tests - Deletes Design And Managed Image.
    ///
    /// Verifies deleting a saved project removes its metadata and imported
    /// image while a repeated delete remains safe.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDeletesDesignAndManagedImage() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = ProjectLibrary(rootURL: rootURL);
        let scanner = SimulatedScannerAdapter();
        let scannerDevices = try await scanner.discover();
        let scannerDevice = try XCTUnwrap(scannerDevices.first);
        let scannedImage = try await scanner.scan(on: scannerDevice);
        let draft = DesignProject(
            title: "Disposable label",
            category: .label,
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30
        );
        let saved = try await library.save(
            draft,
            importedImageData: scannedImage.imageData,
            imageExtension: "png"
        );
        let savedImage = try await library.imageData(for: saved);

        XCTAssertNotNil(savedImage);

        try await library.delete(saved);
        try await library.delete(saved);
        let remainingProjects = try await library.projects();

        XCTAssertTrue(remainingProjects.isEmpty);

        do {
            _ = try await library.imageData(for: saved);
            XCTFail("Deleted project image should not remain readable.");
        } catch {
            XCTAssertEqual((error as NSError).domain, NSCocoaErrorDomain);
        }
    }
}
