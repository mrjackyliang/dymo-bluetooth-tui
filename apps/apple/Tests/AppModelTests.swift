import IvratoCore;
import XCTest;
@testable import Ivrato;

///
/// App Model Tests.
///
/// Verifies app-owned state and the boundary between the native interface and
/// IvratoCore without discovering or operating physical devices.
///
/// - Since: 1.0.0
///
@MainActor
internal final class AppModelTests: XCTestCase {
    ///
    /// App Model Tests - Starts With Idle Interface State.
    ///
    /// A newly constructed app model must not imply active discovery, work,
    /// success, or failure before the interface asks it to load.
    ///
    /// - Since: 1.0.0
    ///
    internal func testStartsWithIdleInterfaceState() {
        let model = AppModel();

        XCTAssertFalse(model.isDiscoveringDevices);
        XCTAssertFalse(model.isWorking);
        XCTAssertNil(model.statusMessage);
        XCTAssertNil(model.errorMessage);
        XCTAssertNil(model.libraryErrorMessage);
        XCTAssertNil(model.projectsErrorMessage);
        XCTAssertEqual(model.calibrationState, .idle);
        XCTAssertNil(model.calibrationRequirements);
        XCTAssertEqual(model.printTitle, "Demo label");
        XCTAssertEqual(model.scanTitle, "Photo scan");
        XCTAssertEqual(model.selectedScanModeIdentifier, "");
    }

    ///
    /// App Model Tests - Selects Device Default Scan Mode.
    ///
    /// Scanner details should begin with an adapter-declared mode and preserve
    /// a supported user choice when the view appears again.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSelectsDeviceDefaultScanMode() {
        let scanModes = [
            ScanMode(
                id: "300-dpi",
                name: "300 DPI",
                horizontalDotsPerInch: 300,
                verticalDotsPerInch: 300
            ),
            ScanMode(
                id: "600-dpi",
                name: "600 DPI",
                horizontalDotsPerInch: 600,
                verticalDotsPerInch: 600
            ),
        ];
        let device = DeviceDescriptor(
            id: "scanner",
            name: "Scanner",
            adapterIdentifier: "adapter",
            capabilities: [.scanning],
            scanModes: scanModes
        );
        let model = AppModel();

        model.prepareScanControls(for: device);
        XCTAssertEqual(model.selectedScanModeIdentifier, "300-dpi");

        model.selectedScanModeIdentifier = "600-dpi";
        model.prepareScanControls(for: device);
        XCTAssertEqual(model.selectedScanModeIdentifier, "600-dpi");
    }

    ///
    /// App Model Tests - Resolves Exact Device Print Area.
    ///
    /// App-level routing accepts a saved design only when its device, adapter,
    /// area, and dimensions still match current discovery data.
    ///
    /// - Since: 1.0.0
    ///
    internal func testResolvesExactDevicePrintArea() throws {
        let printArea = PrintArea(
            id: "label",
            name: "Label",
            widthMillimeters: 90,
            heightMillimeters: 30
        );
        let device = DeviceDescriptor(
            id: "printer",
            name: "Printer",
            adapterIdentifier: "adapter",
            capabilities: [.printing],
            printAreas: [printArea]
        );
        let project = DesignProject(
            title: "Design",
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30,
            targetDeviceID: device.id,
            targetAdapterIdentifier: device.adapterIdentifier,
            printAreaID: printArea.id
        );
        let model = AppModel();
        let resolvedArea = try XCTUnwrap(model.printArea(for: project, on: device));

        XCTAssertEqual(resolvedArea.id, printArea.id);

        var staleProject = project;
        staleProject.canvasWidthMillimeters = 80;

        XCTAssertNil(model.printArea(for: staleProject, on: device));
    }
}
