import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// Job Library Management Tests.
///
/// Verifies that title and deletion actions preserve or remove the right
/// original and derived files without changing unrelated jobs.
///
/// - Since: 1.0.0
///
internal final class JobLibraryManagementTests: XCTestCase {
    ///
    /// Job Library Management Tests - Renames And Deletes Print Snapshot.
    ///
    /// A renamed print keeps its exact output and editable source snapshot.
    /// Deletion then removes both files and its metadata.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRenamesAndDeletesPrintSnapshot() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = JobLibrary(rootURL: rootURL);
        let printer = DeviceDescriptor(
            id: "printer",
            name: "Demo Printer",
            adapterIdentifier: "demo",
            capabilities: [.printing],
            isSimulated: true
        );
        let sourceProject = DesignProject(
            title: "Original design",
            category: .label,
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30,
            text: "Editable text"
        );
        let printedBytes = Data([1, 2, 3]);
        let sourceImageBytes = Data([4, 5, 6]);
        let request = PrintJobRequest(
            title: "Printed label",
            imageData: printedBytes,
            fileExtension: "png",
            designCategory: .label,
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30
        );
        let savedRecord = try await library.savePrint(
            request,
            device: printer,
            sourceProject: sourceProject,
            sourceImageData: sourceImageBytes,
            sourceImageExtension: "jpg"
        );
        let renamedRecord = try await library.rename(savedRecord, to: "  New title  ");
        let records = try await library.records();
        let output = try await library.artifactData(for: renamedRecord);
        let sourceImage = try await library.sourceImageData(for: renamedRecord);

        XCTAssertEqual(renamedRecord.title, "New title");
        XCTAssertEqual(renamedRecord.id, savedRecord.id);
        XCTAssertEqual(renamedRecord.sourceProject, sourceProject);
        XCTAssertEqual(records.first?.title, "New title");
        XCTAssertEqual(output, printedBytes);
        XCTAssertEqual(sourceImage, sourceImageBytes);

        do {
            _ = try await library.rename(renamedRecord, to: "   ");
            XCTFail("An empty title was accepted.");
        } catch JobLibraryError.invalidTitle {
            // Empty names do not replace the saved title.
        }

        try await library.delete(renamedRecord);

        let remainingRecords = try await library.records();
        let outputURL = await library.artifactURL(for: renamedRecord);
        let sourceImageURL = rootURL
            .appendingPathComponent("artifacts", isDirectory: true)
            .appendingPathComponent(try XCTUnwrap(renamedRecord.sourceImageFilename));

        XCTAssertTrue(remainingRecords.isEmpty);
        XCTAssertFalse(FileManager.default.fileExists(atPath: outputURL.path));
        XCTAssertFalse(FileManager.default.fileExists(atPath: sourceImageURL.path));
    }

    ///
    /// Job Library Management Tests - Deletes Scan And Edits.
    ///
    /// Removing a scan clears its original, edited PNG, and edit settings.
    /// Another saved job remains visible in the same Library.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDeletesScanAndEdits() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = JobLibrary(rootURL: rootURL);
        let scanner = DeviceDescriptor(
            id: "scanner",
            name: "Demo Scanner",
            adapterIdentifier: "demo",
            capabilities: [.scanning],
            isSimulated: true
        );
        let originalBytes = Data([7, 8, 9]);
        let scanResult = ScanJobResult(imageData: originalBytes, fileExtension: "png");
        let deletedRecord = try await library.saveScan(scanResult, title: "Delete me", device: scanner);
        let keptRecord = try await library.saveScan(scanResult, title: "Keep me", device: scanner);
        let editedURL = try await library.saveScanEdit(
            for: deletedRecord,
            settings: ScanEditSettings(),
            editedImageData: Data([10, 11])
        );
        let settingsURL = rootURL
            .appendingPathComponent("scan-edits", isDirectory: true)
            .appendingPathComponent("\(deletedRecord.id.uuidString).json");

        try await library.delete(deletedRecord);

        let remainingRecords = try await library.records();
        let originalURL = await library.artifactURL(for: deletedRecord);
        let keptBytes = try await library.artifactData(for: keptRecord);

        XCTAssertEqual(remainingRecords.count, 1);
        XCTAssertEqual(remainingRecords.first?.id, keptRecord.id);
        XCTAssertEqual(keptBytes, originalBytes);
        XCTAssertFalse(FileManager.default.fileExists(atPath: originalURL.path));
        XCTAssertFalse(FileManager.default.fileExists(atPath: editedURL.path));
        XCTAssertFalse(FileManager.default.fileExists(atPath: settingsURL.path));
    }

    ///
    /// Job Library Management Tests - Keeps Selected Scan Files.
    ///
    /// The global save choice controls storage after review without changing
    /// scanner adapters or silently retaining an unselected source file.
    ///
    /// - Since: 1.0.0
    ///
    internal func testKeepsSelectedScanFiles() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = JobLibrary(rootURL: rootURL);
        let scanner = DeviceDescriptor(
            id: "scanner",
            name: "Demo Scanner",
            adapterIdentifier: "demo",
            capabilities: [.scanning],
            isSimulated: true
        );
        let originalBytes = Data([1, 2, 3]);
        let croppedBytes = Data([4, 5, 6]);
        let result = ScanJobResult(imageData: originalBytes, fileExtension: "jpg");
        let cropSettings = ScanEditSettings(
            crop: ScanCropInsets(left: 0.1, right: 0.2, top: 0.3, bottom: 0.1)
        );
        let originalRecord = try await library.saveScan(
            result,
            title: "Original",
            device: scanner,
            saveOption: .original
        );
        let croppedRecord = try await library.saveScan(
            result,
            title: "Cropped",
            device: scanner,
            saveOption: .cropped,
            croppedImageData: croppedBytes,
            editSettings: cropSettings
        );
        let bothRecord = try await library.saveScan(
            result,
            title: "Both",
            device: scanner,
            saveOption: .both,
            croppedImageData: croppedBytes,
            editSettings: cropSettings,
            category: "Family photos"
        );
        let originalArtifact = try await library.artifactData(for: originalRecord);
        let originalEditedURL = await library.editedScanURL(for: originalRecord);
        let croppedArtifact = try await library.artifactData(for: croppedRecord);
        let croppedEditedURL = await library.editedScanURL(for: croppedRecord);
        let bothArtifact = try await library.artifactData(for: bothRecord);
        let optionalBothEditedURL = await library.editedScanURL(for: bothRecord);
        let bothSettings = try await library.scanEditSettings(for: bothRecord);
        let originalPreview = try await library.previewArtifactData(for: originalRecord);
        let croppedPreview = try await library.previewArtifactData(for: croppedRecord);
        let bothPreview = try await library.previewArtifactData(for: bothRecord);

        XCTAssertEqual(originalRecord.scanSaveOption, .original);
        XCTAssertEqual(originalArtifact, originalBytes);
        XCTAssertNil(originalEditedURL);
        XCTAssertEqual(croppedRecord.scanSaveOption, .cropped);
        XCTAssertEqual(croppedRecord.artifactFilename.split(separator: ".").last, "png");
        XCTAssertEqual(croppedArtifact, croppedBytes);
        XCTAssertNil(croppedEditedURL);
        XCTAssertEqual(bothRecord.scanSaveOption, .both);
        XCTAssertEqual(bothRecord.scanCategory, "Family photos");
        XCTAssertEqual(bothArtifact, originalBytes);
        let bothEditedURL = try XCTUnwrap(optionalBothEditedURL);
        XCTAssertEqual(try Data(contentsOf: bothEditedURL), croppedBytes);
        XCTAssertEqual(bothSettings, cropSettings);
        XCTAssertEqual(originalPreview, originalBytes);
        XCTAssertEqual(croppedPreview, croppedBytes);
        XCTAssertEqual(bothPreview, croppedBytes);

        let renamedRecord = try await library.rename(bothRecord, to: "Renamed scan");
        XCTAssertEqual(renamedRecord.scanCategory, "Family photos");
    }
}
