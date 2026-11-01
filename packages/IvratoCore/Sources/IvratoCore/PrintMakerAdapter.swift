import Foundation;

///
/// PrintMaker Adapter.
///
/// Translates qualified PrintMaker advertisements and retained HPLPP sessions
/// into Ivrato's device-neutral discovery and lifecycle boundaries. Printing is
/// intentionally withheld until physical raster geometry is qualified.
///
/// This adapter is not registered by the production application yet.
///
/// - Since: 1.0.0
///
internal final class PrintMakerAdapter: DeviceSessionReconcilingAdapter, @unchecked Sendable {
    internal static let adapterIdentifier: String =
        "ivrato.we-r-memory-keepers.printmaker";

    internal let identifier: String = PrintMakerAdapter.adapterIdentifier;
    internal let discoveryRequiresUserAction: Bool = true;
    internal let refreshesPairedDevicesPeriodically: Bool = true;
    internal let periodicDiscoveryIntervalSeconds: Double = 8;
    internal let sessionPolicy: DeviceSessionPolicy = .whileApplicationRuns;

    private static let discoveryDurationSeconds: Double = 4;

    private let engine: any PrintMakerProtocolEngine;
    private let discoveryTransport: any BluetoothGATTTransporting;
    private let sessionController: PrintMakerSessionController;

    #if canImport(IvratoEngine)
    /// Creates the independently authored Rust engine and native Apple I/O.
    ///
    /// - Since: 1.0.0
    ///
    internal convenience init() {
        self.init(
            engine: RustPrintMakerProtocolEngine(),
            discoveryTransport: CoreBluetoothGATTTransport(),
            retainedTransport: CoreBluetoothGATTRetainedSessionTransport()
        );
    }
    #endif

    /// Creates an adapter from independently testable protocol and I/O layers.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        engine: any PrintMakerProtocolEngine,
        discoveryTransport: any BluetoothGATTTransporting,
        retainedTransport: any BluetoothGATTRetainedSessionTransporting
    ) {
        self.engine = engine;
        self.discoveryTransport = discoveryTransport;
        self.sessionController = PrintMakerSessionController(
            engine: engine,
            transport: retainedTransport
        );
    }

    /// Discovers only advertisements carrying the qualified family record.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover() async throws -> [DeviceDescriptor] {
        let advertisements = try await discoveryTransport.discover(
            durationSeconds: Self.discoveryDurationSeconds,
            matching: { [engine] advertisement in
                return Self.advertisementModel(
                    for: advertisement,
                    engine: engine
                ) != nil;
            }
        );

        return advertisements.compactMap { advertisement in
            guard let advertisementModel = Self.advertisementModel(
                for: advertisement,
                engine: engine
            ) else {
                return nil;
            }

            return Self.makeDeviceDescriptor(
                advertisement: advertisement,
                advertisementModel: advertisementModel
            );
        };
    }

    /// Retains and validates one qualified PrintMaker session.
    ///
    /// - Since: 1.0.0
    ///
    internal func activate(_ device: DeviceDescriptor) async throws {
        let deviceIdentifier = try validatedIdentifier(for: device);
        _ = try await sessionController.activate(
            deviceIdentifier: deviceIdentifier
        );
    }

    /// Releases the application-owned PrintMaker connection.
    ///
    /// - Since: 1.0.0
    ///
    internal func deactivate(_ device: DeviceDescriptor) async throws {
        _ = try validatedIdentifier(for: device);
        await sessionController.deactivate();
    }

    /// Reconciles a saved device with its latest Bluetooth advertisement.
    ///
    /// - Since: 1.0.0
    ///
    internal func reconcileSession(
        for pairedDevice: DeviceDescriptor,
        discoveredDevice: DeviceDescriptor?
    ) async throws {
        _ = try validatedIdentifier(for: pairedDevice);

        guard let discoveredDevice else {
            await sessionController.deactivate();
            return;
        }

        guard discoveredDevice.id == pairedDevice.id else {
            throw DeviceOperationError.unknownDevice;
        }

        try await activate(discoveredDevice);
    }

    /// Runs the explicit no-raster allocation/drop qualification gate.
    ///
    /// The controller refuses this operation unless status proves there is no
    /// current job and the cartridge is disconnected. This is not a shipping
    /// print path and remains internal to hardware qualification.
    ///
    /// - Since: 1.0.0
    ///
    internal func qualifyAllocationAndImmediateDrop(
        on device: DeviceDescriptor,
        declaredJPEGLength: UInt32 = 1
    ) async throws -> PrintMakerAllocationDropQualification {
        _ = try validatedIdentifier(for: device);
        return try await sessionController.qualifyAllocationAndImmediateDrop(
            declaredJPEGLength: declaredJPEGLength
        );
    }

    /// Returns the most recent negotiated session facts for diagnostics.
    ///
    /// - Since: 1.0.0
    ///
    internal func currentSessionSnapshot() async -> PrintMakerSessionSnapshot? {
        return await sessionController.currentSnapshot();
    }

    /// Extracts and parses the service record without trusting a local name.
    ///
    /// - Since: 1.0.0
    ///
    private static func advertisementModel(
        for advertisement: BluetoothGATTAdvertisement,
        engine: any PrintMakerProtocolEngine
    ) -> PrintMakerAdvertisementModel? {
        let serviceIdentifier = engine.gattProfile.serviceIdentifier;
        guard let serviceData = advertisement.serviceData.first(where: {
            candidateIdentifier, _ in
            candidateIdentifier.caseInsensitiveCompare(serviceIdentifier) == .orderedSame;
        })?.value,
              let advertisementModel = try? engine.parseAdvertisement(serviceData),
              advertisementModel.superModel == engine.gattProfile.superModel else {
            return nil;
        }

        return advertisementModel;
    }

    /// Creates a non-printable qualification descriptor from public metadata.
    ///
    /// - Since: 1.0.0
    ///
    private static func makeDeviceDescriptor(
        advertisement: BluetoothGATTAdvertisement,
        advertisementModel: PrintMakerAdvertisementModel
    ) -> DeviceDescriptor {
        var identityFields: [DeviceIdentityField] = [
            DeviceIdentityField(
                id: "device-family",
                label: "Device family",
                value: String(advertisementModel.superModel)
            ),
        ];

        if let subModel = advertisementModel.subModel {
            identityFields.append(DeviceIdentityField(
                id: "hardware-family",
                label: "Hardware family",
                value: String(subModel)
            ));
        }

        return DeviceDescriptor(
            id: advertisement.identifier.uuidString,
            name: "We R Memory Keepers PrintMaker",
            adapterIdentifier: Self.adapterIdentifier,
            capabilities: [],
            identityFields: identityFields
        );
    }

    /// Validates ownership before any native session operation.
    ///
    /// - Since: 1.0.0
    ///
    private func validatedIdentifier(
        for device: DeviceDescriptor
    ) throws -> UUID {
        guard device.adapterIdentifier == identifier,
              let deviceIdentifier = UUID(uuidString: device.id) else {
            throw DeviceOperationError.unknownDevice;
        }

        return deviceIdentifier;
    }
}
