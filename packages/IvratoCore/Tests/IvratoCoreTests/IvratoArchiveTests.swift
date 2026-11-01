import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// Ivrato Archive Tests.
///
/// Verifies that the cross-platform envelope preserves editable projects,
/// completed jobs, and their exact binary assets.
///
/// - Since: 1.0.0
///
internal final class IvratoArchiveTests: XCTestCase {
    ///
    /// Ivrato Archive Tests - Round Trips Complete Library.
    ///
    /// Exports one image design and printed artifact into another pair of local
    /// stores without changing identifiers, dimensions, or bytes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRoundTripsCompleteLibrary() async throws {
        let sourceRootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        let destinationRootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: sourceRootURL);
            try? FileManager.default.removeItem(at: destinationRootURL);
        }

        let sourceProjectLibrary = ProjectLibrary(
            rootURL: sourceRootURL.appendingPathComponent("projects", isDirectory: true)
        );
        let sourceJobLibrary = JobLibrary(rootURL: sourceRootURL);
        let sourceArchiveStore = IvratoArchiveStore(
            projectLibrary: sourceProjectLibrary,
            jobLibrary: sourceJobLibrary
        );
        let projectImageData = Data([1, 2, 3, 4]);
        let project = DesignProject(
            title: "Storage label",
            category: .label,
            canvasWidthMillimeters: 34,
            canvasHeightMillimeters: 12,
            targetDeviceID: "printer-one",
            targetAdapterIdentifier: "adapter-one",
            printAreaID: "tape-12mm",
            text: "Stored"
        );
        let savedProject = try await sourceProjectLibrary.save(
            project,
            importedImageData: projectImageData,
            imageExtension: "png"
        );
        let printer = DeviceDescriptor(
            id: "printer-one",
            name: "Portable Printer",
            adapterIdentifier: "adapter-one",
            capabilities: [.printing]
        );
        let artifactData = Data([9, 8, 7]);
        let request = PrintJobRequest(
            title: "Printed storage label",
            imageData: artifactData,
            fileExtension: "png",
            designCategory: .label,
            canvasWidthMillimeters: 34,
            canvasHeightMillimeters: 12
        );
        let savedRecord = try await sourceJobLibrary.savePrint(
            request,
            device: printer,
            sourceProject: savedProject,
            sourceImageData: projectImageData,
            sourceImageExtension: "png"
        );
        let scanner = DeviceDescriptor(
            id: "scanner-one",
            name: "Photo Scanner",
            adapterIdentifier: "scanner-adapter",
            capabilities: [.scanning]
        );
        let scanData = Data([5, 4, 3, 2, 1]);
        let savedScanRecord = try await sourceJobLibrary.saveScan(
            ScanJobResult(imageData: scanData, fileExtension: "jpg"),
            title: "October receipts",
            device: scanner,
            category: "Receipts"
        );
        let archiveData = try await sourceArchiveStore.exportData();
        let destinationProjectLibrary = ProjectLibrary(
            rootURL: destinationRootURL.appendingPathComponent("projects", isDirectory: true)
        );
        let destinationJobLibrary = JobLibrary(rootURL: destinationRootURL);
        let destinationArchiveStore = IvratoArchiveStore(
            projectLibrary: destinationProjectLibrary,
            jobLibrary: destinationJobLibrary
        );

        try await destinationArchiveStore.importData(archiveData);

        let restoredProjects = try await destinationProjectLibrary.projects();
        let restoredProject = try XCTUnwrap(restoredProjects.first);
        let restoredProjectImage = try await destinationProjectLibrary.imageData(for: restoredProject);
        let restoredRecords = try await destinationJobLibrary.records();
        let restoredRecord = try XCTUnwrap(restoredRecords.first(where: { record in
            record.id == savedRecord.id;
        }));
        let restoredScanRecord = try XCTUnwrap(restoredRecords.first(where: { record in
            record.id == savedScanRecord.id;
        }));
        let restoredArtifact = try await destinationJobLibrary.artifactData(for: restoredRecord);
        let restoredSourceImage = try await destinationJobLibrary.sourceImageData(for: restoredRecord);
        let restoredScanArtifact = try await destinationJobLibrary.artifactData(for: restoredScanRecord);

        XCTAssertEqual(restoredProject.id, savedProject.id);
        XCTAssertEqual(restoredProject.printAreaID, "tape-12mm");
        XCTAssertEqual(restoredProjectImage, projectImageData);
        XCTAssertEqual(restoredRecord.id, savedRecord.id);
        XCTAssertEqual(restoredArtifact, artifactData);
        XCTAssertEqual(restoredSourceImage, projectImageData);
        XCTAssertEqual(restoredScanRecord.scanCategory, "Receipts");
        XCTAssertEqual(restoredScanArtifact, scanData);
    }

    ///
    /// Ivrato Archive Tests - Rejects Newer Format.
    ///
    /// Refuses unknown schema changes before an import can write local files.
    /// This protects older app versions from silently dropping new fields.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsNewerFormat() throws {
        let archive = IvratoArchive(
            formatVersion: IvratoArchive.currentFormatVersion + 1,
            projects: [],
            jobs: []
        );
        let data = try IvratoArchiveCodec.encode(archive);

        XCTAssertThrowsError(try IvratoArchiveCodec.decode(data)) { error in
            guard case IvratoArchiveError.unsupportedVersion = error else {
                XCTFail("Unexpected archive error: \(error)");
                return;
            }
        };
    }
}
