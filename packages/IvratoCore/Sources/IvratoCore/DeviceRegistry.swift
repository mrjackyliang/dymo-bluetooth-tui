///
/// Device Registry.
///
/// Collects devices from independently implemented adapters.
///
/// - Since: 1.0.0
///
public struct DeviceRegistry: Sendable {
    private let adapters: [any DeviceAdapter];

    ///
    /// Device Registry - Constructor.
    ///
    /// - Parameter adapters: Available discovery adapters.
    ///
    /// - Since: 1.0.0
    ///
    public init(adapters: [any DeviceAdapter] = []) {
        self.adapters = adapters;
    }

    ///
    /// Device Registry - Discover.
    ///
    /// - Returns: Discovered devices and independent adapter failures.
    ///
    /// - Since: 1.0.0
    ///
    public func discover(includeUserInitiatedAdapters: Bool = true) async -> DeviceDiscoveryReport {
        var devices: [DeviceDescriptor] = [];
        var failures: [DeviceDiscoveryFailure] = [];

        for adapter in adapters {
            if adapter.discoveryRequiresUserAction && !includeUserInitiatedAdapters {
                continue;
            }

            do {
                let discovered = try await adapter.discover();
                devices.append(contentsOf: discovered);
            } catch {
                failures.append(DeviceDiscoveryFailure(
                    adapterIdentifier: adapter.identifier,
                    message: error.localizedDescription
                ));
            }
        }

        return DeviceDiscoveryReport(devices: devices, failures: failures);
    }

    ///
    /// Device Registry - Periodic Adapter Identifiers.
    ///
    /// Returns only adapter families that both own a paired device and opted
    /// into background discovery. The app uses this set when merging a partial
    /// refresh into the complete discovery report.
    ///
    /// - Parameter pairedDevices: Devices previously added by the user.
    /// - Returns: Adapter identifiers eligible for periodic discovery.
    ///
    /// - Since: 1.0.0
    ///
    public func periodicAdapterIdentifiers(
        for pairedDevices: [DeviceDescriptor]
    ) -> Set<String> {
        let pairedAdapterIdentifiers = Set(pairedDevices.map(\.adapterIdentifier));

        return Set(adapters.compactMap { adapter in
            guard adapter.refreshesPairedDevicesPeriodically,
                  pairedAdapterIdentifiers.contains(adapter.identifier) else {
                return nil;
            }

            return adapter.identifier;
        });
    }

    ///
    /// Device Registry - Periodic Discovery Intervals.
    ///
    /// Returns one adapter-owned cadence for every paired family that opted
    /// into background presence checks. Callers can schedule each family
    /// independently so a slow transport cannot delay another one.
    ///
    /// - Parameter pairedDevices: Devices previously added by the user.
    /// - Returns: Adapter identifiers mapped to interval seconds.
    ///
    /// - Since: 1.0.0
    ///
    public func periodicDiscoveryIntervals(
        for pairedDevices: [DeviceDescriptor]
    ) -> [String: Double] {
        let adapterIdentifiers = periodicAdapterIdentifiers(for: pairedDevices);

        return Dictionary(uniqueKeysWithValues: adapters.compactMap { adapter in
            guard adapterIdentifiers.contains(adapter.identifier) else {
                return nil;
            }

            return (
                adapter.identifier,
                adapter.periodicDiscoveryIntervalSeconds
            );
        });
    }

    ///
    /// Device Registry - Discover Paired Devices Periodically.
    ///
    /// Runs only adapter families that explicitly support recurring discovery
    /// and already have a paired device. This never expands first-run hardware
    /// permission prompts or disturbs unrelated retained sessions.
    ///
    /// - Parameters:
    ///   - pairedDevices: Devices previously added by the user.
    ///   - adapterIdentifier: Optional adapter family to refresh independently.
    /// - Returns: Partial discovery report for eligible adapter families.
    ///
    /// - Since: 1.0.0
    ///
    public func discoverPairedDevicesPeriodically(
        _ pairedDevices: [DeviceDescriptor],
        adapterIdentifier: String? = nil
    ) async -> DeviceDiscoveryReport {
        let adapterIdentifiers = periodicAdapterIdentifiers(for: pairedDevices);
        var devices: [DeviceDescriptor] = [];
        var failures: [DeviceDiscoveryFailure] = [];

        for adapter in adapters where adapterIdentifiers.contains(adapter.identifier)
            && (adapterIdentifier == nil || adapter.identifier == adapterIdentifier) {
            do {
                devices.append(contentsOf: try await adapter.discover());
            } catch {
                failures.append(DeviceDiscoveryFailure(
                    adapterIdentifier: adapter.identifier,
                    message: error.localizedDescription
                ));
            }
        }

        return DeviceDiscoveryReport(devices: devices, failures: failures);
    }

    ///
    /// Device Registry - Session Policy.
    ///
    /// Returns the owning adapter's generic lifetime preference. Adapters that
    /// do not manage retained sessions remain on demand by default.
    ///
    /// - Parameter device: Device whose policy is requested.
    /// - Returns: Adapter-declared session policy.
    ///
    /// - Since: 1.0.0
    ///
    public func sessionPolicy(for device: DeviceDescriptor) -> DeviceSessionPolicy {
        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) as? any DeviceSessionManagingAdapter else {
            return .onDemand;
        }

        return adapter.sessionPolicy;
    }

    ///
    /// Device Registry - Activate.
    ///
    /// Routes readiness through an optional session adapter. Devices without a
    /// retained session contract need no work before their ordinary operation.
    ///
    /// - Parameter device: Device to make ready.
    /// - Throws: An ownership or adapter activation error.
    ///
    /// - Since: 1.0.0
    ///
    public func activate(_ device: DeviceDescriptor) async throws {
        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) else {
            throw DeviceOperationError.adapterUnavailable;
        }

        guard let sessionAdapter = adapter as? any DeviceSessionManagingAdapter else {
            return;
        }

        try await sessionAdapter.activate(device);
    }

    ///
    /// Device Registry - Deactivate.
    ///
    /// Routes application shutdown through an optional session adapter.
    /// Repeated calls are safe when the adapter is already idle.
    ///
    /// - Parameter device: Device to return to idle.
    /// - Throws: An ownership or adapter cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    public func deactivate(_ device: DeviceDescriptor) async throws {
        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) else {
            throw DeviceOperationError.adapterUnavailable;
        }

        guard let sessionAdapter = adapter as? any DeviceSessionManagingAdapter else {
            return;
        }

        try await sessionAdapter.deactivate(device);
    }

    ///
    /// Device Registry - Reconcile Session.
    ///
    /// Routes periodic presence changes through an adapter-owned lifecycle.
    /// Adapters with a specialized reconciliation hook can validate a retained
    /// connection or discard a disconnected one. Other retained adapters are
    /// activated when present and left alone when absent.
    ///
    /// - Parameters:
    ///   - pairedDevice: Stable device identity saved by the application.
    ///   - discoveredDevice: Matching current discovery result, or nil.
    /// - Throws: An ownership, transport, or adapter readiness error.
    ///
    /// - Since: 1.0.0
    ///
    public func reconcileSession(
        for pairedDevice: DeviceDescriptor,
        discoveredDevice: DeviceDescriptor?
    ) async throws {
        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == pairedDevice.adapterIdentifier
        }) else {
            throw DeviceOperationError.adapterUnavailable;
        }

        if let reconcilingAdapter = adapter as? any DeviceSessionReconcilingAdapter {
            try await reconcilingAdapter.reconcileSession(
                for: pairedDevice,
                discoveredDevice: discoveredDevice
            );
            return;
        }

        guard let discoveredDevice,
              let sessionAdapter = adapter as? any DeviceSessionManagingAdapter else {
            return;
        }

        try await sessionAdapter.activate(discoveredDevice);
    }

    ///
    /// Device Registry - Prepare Print.
    ///
    /// Routes preview preparation through the same adapter that will print.
    /// This keeps physical raster rules out of shared UI and storage code.
    ///
    /// - Parameters:
    ///   - request: Content to prepare.
    ///   - device: Destination device.
    /// - Returns: Exact adapter-prepared image artifact.
    /// - Throws: A routing or adapter preparation error.
    ///
    /// - Since: 1.0.0
    ///
    public func preparePrint(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation {
        guard device.capabilities.contains(.printing) else {
            throw DeviceOperationError.unsupportedCapability;
        }

        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) as? any PrintingDeviceAdapter else {
            throw DeviceOperationError.adapterUnavailable;
        }

        return try await adapter.preparePrint(request, on: device);
    }

    ///
    /// Device Registry - Print.
    ///
    /// Routes a print job by adapter identity and declared capability.
    /// Shared UI code does not need to inspect device brands.
    ///
    /// - Parameters:
    ///   - request: Content to print.
    ///   - device: Destination device.
    /// - Throws: A routing or adapter error.
    ///
    /// - Since: 1.0.0
    ///
    public func print(_ request: PrintJobRequest, on device: DeviceDescriptor) async throws {
        guard device.capabilities.contains(.printing) else {
            throw DeviceOperationError.unsupportedCapability;
        }

        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) as? any PrintingDeviceAdapter else {
            throw DeviceOperationError.adapterUnavailable;
        }

        try await adapter.print(request, on: device);
    }

    ///
    /// Device Registry - Scan.
    ///
    /// Routes acquisition through the adapter that discovered the device.
    /// The shared library receives the result without transport details.
    ///
    /// - Parameters:
    ///   - request: Device-declared acquisition choice.
    ///   - device: Source device.
    /// - Returns: Original scan data.
    /// - Throws: A routing or adapter error.
    ///
    /// - Since: 1.0.0
    ///
    public func scan(
        _ request: ScanJobRequest,
        on device: DeviceDescriptor
    ) async throws -> ScanJobResult {
        guard device.capabilities.contains(.scanning) else {
            throw DeviceOperationError.unsupportedCapability;
        }

        if let modeIdentifier = request.modeIdentifier,
           !device.scanModes.contains(where: { mode in
               mode.id == modeIdentifier
           }) {
            throw DeviceOperationError.unsupportedScanMode;
        }

        guard let adapter = adapters.first(where: { $0.identifier == device.adapterIdentifier }) as? any ScanningDeviceAdapter else {
            throw DeviceOperationError.adapterUnavailable;
        }

        return try await adapter.scan(request, on: device);
    }

    ///
    /// Device Registry - Scan With Default Mode.
    ///
    /// - Parameter device: Source device.
    /// - Returns: Original scan data.
    /// - Throws: A routing or adapter error.
    ///
    /// - Since: 1.0.0
    ///
    public func scan(on device: DeviceDescriptor) async throws -> ScanJobResult {
        return try await scan(ScanJobRequest(), on: device);
    }

    ///
    /// Device Registry - Calibration Requirements.
    ///
    /// Routes preparation through the adapter that owns the device while the
    /// application consumes only device-neutral material requirements.
    ///
    /// - Parameter device: Device that will be calibrated.
    /// - Returns: Materials required before calibration begins.
    /// - Throws: A routing or adapter error.
    ///
    /// - Since: 1.0.0
    ///
    public func calibrationRequirements(
        on device: DeviceDescriptor
    ) async throws -> DeviceCalibrationRequirements {
        guard device.capabilities.contains(.calibration) else {
            throw DeviceOperationError.unsupportedCapability;
        }

        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) as? any CalibratingDeviceAdapter else {
            throw DeviceOperationError.adapterUnavailable;
        }

        return try await adapter.calibrationRequirements(on: device);
    }

    ///
    /// Device Registry - Calibrate.
    ///
    /// Routes calibration by adapter identity and declared capability. Shared
    /// application code never receives device-specific protocol commands. The
    /// application-owned authorization callback keeps media stationary until
    /// the user explicitly starts the prepared calibration.
    ///
    /// - Parameters:
    ///   - device: Device that will be calibrated.
    ///   - awaitStartAuthorization: User confirmation boundary.
    /// - Returns: Successful calibration result.
    /// - Throws: A routing or adapter error.
    ///
    /// - Since: 1.0.0
    ///
    public func calibrate(
        on device: DeviceDescriptor,
        awaitStartAuthorization: @escaping DeviceCalibrationStartAuthorization
    ) async throws -> DeviceCalibrationResult {
        guard device.capabilities.contains(.calibration) else {
            throw DeviceOperationError.unsupportedCapability;
        }

        guard let adapter = adapters.first(where: { adapter in
            adapter.identifier == device.adapterIdentifier
        }) as? any CalibratingDeviceAdapter else {
            throw DeviceOperationError.adapterUnavailable;
        }

        return try await adapter.calibrate(
            on: device,
            awaitStartAuthorization: awaitStartAuthorization
        );
    }
}
