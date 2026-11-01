import XCTest;
import ImageIO;
@testable import IvratoCore;

///
/// Device Registry Tests.
///
/// - Since: 1.0.0
///
internal final class DeviceRegistryTests: XCTestCase {
    ///
    /// Device Registry Tests - Discovers devices from multiple adapters.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDiscoversDevicesFromMultipleAdapters() async {
        let printer = DeviceDescriptor(
            id: "printer-one",
            name: "Printer One",
            adapterIdentifier: "printer",
            capabilities: [.printing]
        );
        let scanner = DeviceDescriptor(
            id: "scanner-one",
            name: "Scanner One",
            adapterIdentifier: "scanner",
            capabilities: [.scanning]
        );
        let registry = DeviceRegistry(adapters: [
            StubDeviceAdapter(identifier: "printer", devices: [printer]),
            StubDeviceAdapter(identifier: "scanner", devices: [scanner]),
        ]);

        let report = await registry.discover();

        XCTAssertEqual(report.devices, [printer, scanner]);
        XCTAssertTrue(report.failures.isEmpty);
    }

    ///
    /// Device Registry Tests - Keeps Working Devices When Discovery Fails.
    ///
    /// One transport failure must not hide devices from another adapter.
    /// The report should still identify the adapter that failed.
    ///
    /// - Since: 1.0.0
    ///
    internal func testKeepsWorkingDevicesWhenDiscoveryFails() async {
        let printer = DeviceDescriptor(
            id: "printer-one",
            name: "Printer One",
            adapterIdentifier: "printer",
            capabilities: [.printing]
        );
        let registry = DeviceRegistry(adapters: [
            FailingDeviceAdapter(),
            StubDeviceAdapter(identifier: "printer", devices: [printer]),
        ]);

        let report = await registry.discover();

        XCTAssertEqual(report.devices, [printer]);
        XCTAssertEqual(report.failures.count, 1);
        XCTAssertEqual(report.failures.first?.adapterIdentifier, "broken");
    }

    ///
    /// Device Registry Tests - Skips User Initiated Discovery On Launch.
    ///
    /// Permission-sensitive adapters stay idle until a pairing interaction.
    /// Passive demo discovery continues to populate the initial device list.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSkipsUserInitiatedDiscoveryOnLaunch() async {
        let passiveDevice = DeviceDescriptor(
            id: "passive",
            name: "Passive Device",
            adapterIdentifier: "passive",
            capabilities: [.printing]
        );
        let userInitiatedDevice = DeviceDescriptor(
            id: "user-initiated",
            name: "User Initiated Device",
            adapterIdentifier: "user-initiated",
            capabilities: [.printing]
        );
        let registry = DeviceRegistry(adapters: [
            StubDeviceAdapter(identifier: "passive", devices: [passiveDevice]),
            UserInitiatedStubDeviceAdapter(devices: [userInitiatedDevice]),
        ]);

        let launchReport = await registry.discover(includeUserInitiatedAdapters: false);
        let pairingReport = await registry.discover(includeUserInitiatedAdapters: true);

        XCTAssertEqual(launchReport.devices, [passiveDevice]);
        XCTAssertEqual(pairingReport.devices, [passiveDevice, userInitiatedDevice]);
    }

    ///
    /// Device Registry Tests - Refreshes Only Opted In Paired Adapters.
    ///
    /// A recurring Bluetooth refresh must not probe an unrelated USB or demo
    /// adapter merely because both devices are paired.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRefreshesOnlyOptedInPairedAdapters() async {
        let bluetoothDevice = DeviceDescriptor(
            id: "bluetooth",
            name: "Bluetooth Printer",
            adapterIdentifier: "bluetooth",
            capabilities: [.printing]
        );
        let usbDevice = DeviceDescriptor(
            id: "usb",
            name: "USB Scanner",
            adapterIdentifier: "usb",
            capabilities: [.scanning]
        );
        let registry = DeviceRegistry(adapters: [
            PeriodicStubDeviceAdapter(device: bluetoothDevice),
            StubDeviceAdapter(identifier: "usb", devices: [usbDevice]),
        ]);

        let adapterIdentifiers = registry.periodicAdapterIdentifiers(
            for: [bluetoothDevice, usbDevice]
        );
        let intervals = registry.periodicDiscoveryIntervals(
            for: [bluetoothDevice, usbDevice]
        );
        let report = await registry.discoverPairedDevicesPeriodically(
            [bluetoothDevice, usbDevice]
        );

        XCTAssertEqual(adapterIdentifiers, ["bluetooth"]);
        XCTAssertEqual(intervals, ["bluetooth": 8]);
        XCTAssertEqual(report.devices, [bluetoothDevice]);
        XCTAssertTrue(report.failures.isEmpty);
    }

    ///
    /// Device Registry Tests - Refreshes One Periodic Adapter Independently.
    ///
    /// A fast USB presence probe must not wait for a slower Bluetooth adapter.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRefreshesOnePeriodicAdapterIndependently() async {
        let bluetoothDevice = DeviceDescriptor(
            id: "bluetooth",
            name: "Bluetooth Printer",
            adapterIdentifier: "bluetooth",
            capabilities: [.printing]
        );
        let usbDevice = DeviceDescriptor(
            id: "usb",
            name: "USB Scanner",
            adapterIdentifier: "usb",
            capabilities: [.scanning]
        );
        let registry = DeviceRegistry(adapters: [
            PeriodicStubDeviceAdapter(
                device: bluetoothDevice,
                intervalSeconds: 8
            ),
            PeriodicStubDeviceAdapter(
                device: usbDevice,
                intervalSeconds: 1
            ),
        ]);

        let intervals = registry.periodicDiscoveryIntervals(
            for: [bluetoothDevice, usbDevice]
        );
        let report = await registry.discoverPairedDevicesPeriodically(
            [bluetoothDevice, usbDevice],
            adapterIdentifier: "usb"
        );

        XCTAssertEqual(intervals, ["bluetooth": 8, "usb": 1]);
        XCTAssertEqual(report.devices, [usbDevice]);
        XCTAssertTrue(report.failures.isEmpty);
    }

    ///
    /// Device Registry Tests - Routes Optional Session Lifecycle.
    ///
    /// Adapters can opt into application-lifetime readiness without adding
    /// transport or device-family conditions to registry callers.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRoutesOptionalSessionLifecycle() async throws {
        let device = DeviceDescriptor(
            id: "managed-scanner",
            name: "Managed Scanner",
            adapterIdentifier: "managed-scanner",
            capabilities: [.scanning]
        );
        let recorder = StubDeviceSessionRecorder();
        let registry = DeviceRegistry(adapters: [
            StubSessionManagingDeviceAdapter(
                device: device,
                recorder: recorder
            ),
        ]);

        XCTAssertEqual(registry.sessionPolicy(for: device), .whileApplicationRuns);
        try await registry.activate(device);
        try await registry.deactivate(device);

        let events = await recorder.events();
        XCTAssertEqual(events, ["activate:managed-scanner", "deactivate:managed-scanner"]);
    }

    ///
    /// Device Registry Tests - Routes Session Reconciliation.
    ///
    /// Periodic presence updates stay device neutral while a specialized
    /// adapter receives both its stable pairing and current discovery result.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRoutesOptionalSessionReconciliation() async throws {
        let device = DeviceDescriptor(
            id: "reconciling-scanner",
            name: "Reconciling Scanner",
            adapterIdentifier: "reconciling-scanner",
            capabilities: [.scanning]
        );
        let recorder = StubDeviceSessionRecorder();
        let registry = DeviceRegistry(adapters: [
            StubSessionReconcilingDeviceAdapter(
                device: device,
                recorder: recorder
            ),
        ]);

        try await registry.reconcileSession(
            for: device,
            discoveredDevice: device
        );
        try await registry.reconcileSession(
            for: device,
            discoveredDevice: nil
        );

        let events = await recorder.events();
        XCTAssertEqual(events, [
            "reconcile:reconciling-scanner:present",
            "reconcile:reconciling-scanner:missing",
        ]);
    }

    ///
    /// Device Registry Tests - Defaults Session Policy To On Demand.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDefaultsSessionPolicyToOnDemand() async throws {
        let device = DeviceDescriptor(
            id: "ordinary-printer",
            name: "Ordinary Printer",
            adapterIdentifier: "ordinary-printer",
            capabilities: [.printing]
        );
        let registry = DeviceRegistry(adapters: [
            StubDeviceAdapter(identifier: "ordinary-printer", devices: [device]),
        ]);

        XCTAssertEqual(registry.sessionPolicy(for: device), .onDemand);
        try await registry.activate(device);
        try await registry.deactivate(device);
    }

    ///
    /// Device Registry Tests - Persists Simulated Print And Scan Jobs.
    ///
    /// Both capability routes should produce durable original artifacts.
    /// This exercises the shared path without connected hardware.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPersistsSimulatedPrintAndScanJobs() async throws {
        let registry = DeviceRegistry(adapters: [
            SimulatedPrinterAdapter(),
            SimulatedScannerAdapter(),
        ]);
        let report = await registry.discover();
        let printer = try XCTUnwrap(report.devices.first(where: { $0.capabilities.contains(.printing) }));
        let scanner = try XCTUnwrap(report.devices.first(where: { $0.capabilities.contains(.scanning) }));
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let library = JobLibrary(rootURL: rootURL);
        let printRequest = PrintJobRequest(title: "Demo label", text: "Hello Ivrato");
        try await registry.print(printRequest, on: printer);
        let printRecord = try await library.savePrint(printRequest, device: printer);
        let scanResult = try await registry.scan(on: scanner);
        let scanRecord = try await library.saveScan(scanResult, title: "Demo photo", device: scanner);
        let savedRecords = try await library.records();
        let printData = try await library.artifactData(for: printRecord);
        let scanData = try await library.artifactData(for: scanRecord);
        let imageSource = try XCTUnwrap(CGImageSourceCreateWithData(scanData as CFData, nil));
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imageSource, 0, nil));

        XCTAssertEqual(savedRecords.count, 2);
        XCTAssertEqual(String(data: printData, encoding: .utf8), "Hello Ivrato");
        XCTAssertEqual(image.width, 640);
        XCTAssertEqual(image.height, 400);
        XCTAssertTrue(printRecord.isSimulated);
        XCTAssertTrue(scanRecord.isSimulated);
    }

    ///
    /// Device Registry Tests - Rejects Unsupported Actions.
    ///
    /// A descriptor's capabilities must control routing.
    /// Scanner work cannot be sent to a printer-only adapter.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsUnsupportedActions() async throws {
        let registry = DeviceRegistry(adapters: [SimulatedPrinterAdapter()]);
        let report = await registry.discover();
        let printer = try XCTUnwrap(report.devices.first);

        do {
            _ = try await registry.scan(on: printer);
            XCTFail("A printer-only device unexpectedly accepted a scan job.");
        } catch DeviceOperationError.unsupportedCapability {
            // Capability validation rejected the request as expected.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }

    ///
    /// Device Registry Tests - Rejects Undeclared Scan Mode.
    ///
    /// A mode must come from the selected device descriptor before routing.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsUndeclaredScanMode() async throws {
        let registry = DeviceRegistry(adapters: [SimulatedScannerAdapter()]);
        let report = await registry.discover();
        let scanner = try XCTUnwrap(report.devices.first);

        do {
            _ = try await registry.scan(
                ScanJobRequest(modeIdentifier: "not-declared"),
                on: scanner
            );
            XCTFail("The registry unexpectedly accepted an undeclared mode.");
        } catch DeviceOperationError.unsupportedScanMode {
            // Descriptor validation rejected the request before adapter routing.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }

    ///
    /// Device Registry Tests - Routes Calibration Through Capable Adapter.
    ///
    /// Calibration remains a shared application action while requirements and
    /// execution stay inside the adapter that owns the physical protocol.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRoutesCalibrationThroughCapableAdapter() async throws {
        let device = DeviceDescriptor(
            id: "calibrating-scanner",
            name: "Calibrating Scanner",
            adapterIdentifier: "calibrating-scanner",
            capabilities: [.scanning, .calibration]
        );
        let registry = DeviceRegistry(adapters: [
            StubCalibratingDeviceAdapter(device: device),
        ]);
        let authorizationRecorder = CalibrationAuthorizationRecorder();

        let requirements = try await registry.calibrationRequirements(on: device);
        let result = try await registry.calibrate(
            on: device,
            awaitStartAuthorization: {
                await authorizationRecorder.record();
            }
        );
        let authorizationWasRequested = await authorizationRecorder.wasRequested();

        XCTAssertEqual(requirements.requiredMaterials, [.calibrationSheet]);
        XCTAssertTrue(authorizationWasRequested);
        XCTAssertEqual(result.completedAt, Date(timeIntervalSince1970: 42));
    }

    ///
    /// Device Registry Tests - Defers Physical Validation To Adapter.
    ///
    /// Shared routing must let a physical adapter inspect each request rather
    /// than applying generic device assumptions before adapter preparation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDefersPhysicalValidationToAdapter() async {
        let registry = DeviceRegistry(adapters: [RejectingPhysicalPrinterAdapter()]);
        let printer = DeviceDescriptor(
            id: "physical-printer",
            name: "Physical printer",
            adapterIdentifier: "physical",
            capabilities: [.printing]
        );
        let request = PrintJobRequest(title: "Untested", text: "Hello");

        do {
            try await registry.print(request, on: printer);
            XCTFail("The adapter unexpectedly accepted its rejected request.");
        } catch DeviceOperationError.invalidPrintImage {
            // The physical adapter received and rejected the routed request.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }
}

private struct StubDeviceAdapter: DeviceAdapter {
    internal let identifier: String;
    internal let devices: [DeviceDescriptor];

    internal func discover() async throws -> [DeviceDescriptor] {
        return devices;
    }
}

///
/// Periodic Stub Device Adapter.
///
/// Models an adapter such as BLE advertising that explicitly supports quiet
/// recurring discovery after pairing.
///
/// - Since: 1.0.0
///
private struct PeriodicStubDeviceAdapter: DeviceAdapter {
    internal let identifier: String;
    internal let refreshesPairedDevicesPeriodically: Bool = true;
    internal let periodicDiscoveryIntervalSeconds: Double;
    internal let device: DeviceDescriptor;

    internal init(
        device: DeviceDescriptor,
        intervalSeconds: Double = 8
    ) {
        self.identifier = device.adapterIdentifier;
        self.periodicDiscoveryIntervalSeconds = intervalSeconds;
        self.device = device;
    }

    internal func discover() async throws -> [DeviceDescriptor] {
        return [device];
    }
}

private struct FailingDeviceAdapter: DeviceAdapter {
    internal let identifier: String = "broken";

    internal func discover() async throws -> [DeviceDescriptor] {
        throw DeviceOperationError.adapterUnavailable;
    }
}

private struct StubSessionManagingDeviceAdapter: DeviceSessionManagingAdapter {
    internal let identifier: String = "managed-scanner";
    internal let sessionPolicy: DeviceSessionPolicy = .whileApplicationRuns;
    internal let device: DeviceDescriptor;
    internal let recorder: StubDeviceSessionRecorder;

    internal func discover() async throws -> [DeviceDescriptor] {
        return [device];
    }

    internal func activate(_ device: DeviceDescriptor) async throws {
        await recorder.record("activate:\(device.id)");
    }

    internal func deactivate(_ device: DeviceDescriptor) async throws {
        await recorder.record("deactivate:\(device.id)");
    }
}

private struct StubSessionReconcilingDeviceAdapter: DeviceSessionReconcilingAdapter {
    internal let identifier: String = "reconciling-scanner";
    internal let sessionPolicy: DeviceSessionPolicy = .whileApplicationRuns;
    internal let device: DeviceDescriptor;
    internal let recorder: StubDeviceSessionRecorder;

    internal func discover() async throws -> [DeviceDescriptor] {
        return [device];
    }

    internal func activate(_ device: DeviceDescriptor) async throws {
        await recorder.record("activate:\(device.id)");
    }

    internal func deactivate(_ device: DeviceDescriptor) async throws {
        await recorder.record("deactivate:\(device.id)");
    }

    internal func reconcileSession(
        for pairedDevice: DeviceDescriptor,
        discoveredDevice: DeviceDescriptor?
    ) async throws {
        await recorder.record(
            "reconcile:\(pairedDevice.id):\(discoveredDevice == nil ? "missing" : "present")"
        );
    }
}

private actor StubDeviceSessionRecorder {
    private var recordedEvents: [String] = [];

    fileprivate func record(_ event: String) {
        recordedEvents.append(event);
    }

    fileprivate func events() -> [String] {
        return recordedEvents;
    }
}

///
/// User Initiated Stub Device Adapter.
///
/// Models a permission-sensitive transport for discovery policy tests.
/// Its returned descriptor makes an accidental launch scan visible.
///
/// - Since: 1.0.0
///
private struct UserInitiatedStubDeviceAdapter: DeviceAdapter {
    internal let identifier: String = "user-initiated";
    internal let discoveryRequiresUserAction: Bool = true;
    internal let devices: [DeviceDescriptor];

    ///
    /// User Initiated Stub Device Adapter - Discover.
    ///
    /// Returns a fixed device when the registry elects to call the adapter.
    /// Tests compare this result against passive launch discovery.
    ///
    /// - Returns: Fixed test devices.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover() async throws -> [DeviceDescriptor] {
        return devices;
    }
}

///
/// Stub Calibrating Device Adapter.
///
/// Supplies deterministic calibration data for capability routing tests.
///
/// - Since: 1.0.0
///
private struct StubCalibratingDeviceAdapter: CalibratingDeviceAdapter {
    internal let identifier: String = "calibrating-scanner";
    internal let device: DeviceDescriptor;

    ///
    /// Stub Calibrating Device Adapter - Discover.
    ///
    /// - Returns: Fixed test scanner.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover() async throws -> [DeviceDescriptor] {
        return [device];
    }

    ///
    /// Stub Calibrating Device Adapter - Requirements.
    ///
    /// - Parameter device: Test scanner.
    /// - Returns: One calibration-sheet requirement.
    ///
    /// - Since: 1.0.0
    ///
    internal func calibrationRequirements(
        on device: DeviceDescriptor
    ) async throws -> DeviceCalibrationRequirements {
        return DeviceCalibrationRequirements(requiredMaterials: [.calibrationSheet]);
    }

    ///
    /// Stub Calibrating Device Adapter - Calibrate.
    ///
    /// - Parameters:
    ///   - device: Test scanner.
    ///   - awaitStartAuthorization: Test-owned confirmation boundary.
    /// - Returns: Deterministic completion timestamp.
    ///
    /// - Since: 1.0.0
    ///
    internal func calibrate(
        on device: DeviceDescriptor,
        awaitStartAuthorization: @escaping DeviceCalibrationStartAuthorization
    ) async throws -> DeviceCalibrationResult {
        try await awaitStartAuthorization();

        return DeviceCalibrationResult(completedAt: Date(timeIntervalSince1970: 42));
    }
}

///
/// Calibration Authorization Recorder.
///
/// Records whether registry routing preserved the application callback.
///
/// - Since: 1.0.0
///
private actor CalibrationAuthorizationRecorder {
    private var requested: Bool = false;

    ///
    /// Calibration Authorization Recorder - Record.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func record() {
        requested = true;
    }

    ///
    /// Calibration Authorization Recorder - Was Requested.
    ///
    /// - Returns: Whether the adapter reached the callback.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func wasRequested() -> Bool {
        return requested;
    }
}

///
/// Rejecting Physical Printer Adapter.
///
/// Proves registry routing reaches physical adapter validation unchanged.
/// The distinct rejection error cannot come from shared registry checks.
///
/// - Since: 1.0.0
///
private struct RejectingPhysicalPrinterAdapter: PrintingDeviceAdapter {
    internal let identifier: String = "physical";

    ///
    /// Rejecting Physical Printer Adapter - Discover.
    ///
    /// Discovery is unused because the routing test supplies its descriptor.
    /// Returning no devices keeps this stub narrowly focused on print calls.
    ///
    /// - Returns: No devices.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover() async throws -> [DeviceDescriptor] {
        return [];
    }

    ///
    /// Rejecting Physical Printer Adapter - Prepare Print.
    ///
    /// Preparation is unused by this routing test and rejects direct calls.
    /// The method exists to satisfy the physical printing adapter contract.
    ///
    /// - Parameters:
    ///   - request: Test request.
    ///   - device: Test destination.
    /// - Returns: This method never returns.
    /// - Throws: The adapter's deliberate image rejection.
    ///
    /// - Since: 1.0.0
    ///
    internal func preparePrint(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation {
        throw DeviceOperationError.invalidPrintImage;
    }

    ///
    /// Rejecting Physical Printer Adapter - Print.
    ///
    /// Emits an adapter-specific rejection after registry routing succeeds.
    /// The test uses this distinct error as evidence of adapter execution.
    ///
    /// - Parameters:
    ///   - request: Test request.
    ///   - device: Test destination.
    /// - Throws: The adapter's deliberate image rejection.
    ///
    /// - Since: 1.0.0
    ///
    internal func print(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws {
        throw DeviceOperationError.invalidPrintImage;
    }
}
