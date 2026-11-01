///
/// Device Adapter.
///
/// A transport or device family reports devices through this boundary.
/// Printing and scanning are separate capability interfaces below.
///
/// - Since: 1.0.0
///
public protocol DeviceAdapter: Sendable {
    ///
    /// Device Adapter - Identifier.
    ///
    /// - Since: 1.0.0
    ///
    var identifier: String { get };

    ///
    /// Device Adapter - Discovery Requires User Action.
    ///
    /// Prevents a fresh app launch from prompting for hardware permission.
    /// Pairing screens can explicitly include adapters marked this way.
    ///
    /// - Since: 1.0.0
    ///
    var discoveryRequiresUserAction: Bool { get };

    ///
    /// Device Adapter - Refreshes Paired Devices Periodically.
    ///
    /// Allows transports such as Bluetooth advertisements and non-claiming USB
    /// identity probes to opt into a quiet refresh after pairing. The app can
    /// further suppress probes while a retained device session is active.
    ///
    /// - Since: 1.0.0
    ///
    var refreshesPairedDevicesPeriodically: Bool { get };

    ///
    /// Device Adapter - Periodic Discovery Interval Seconds.
    ///
    /// Lets each transport choose a suitable presence cadence. Fast local
    /// transports such as USB can react quickly without forcing Bluetooth
    /// adapters to scan continuously.
    ///
    /// - Since: 1.0.0
    ///
    var periodicDiscoveryIntervalSeconds: Double { get };

    ///
    /// Device Adapter - Discover.
    ///
    /// - Returns: Devices currently available through this adapter.
    /// - Throws: A discovery error from the underlying transport.
    ///
    /// - Since: 1.0.0
    ///
    func discover() async throws -> [DeviceDescriptor];
}

///
/// Device Adapter - Defaults.
///
/// Keeps passive and simulated adapters discoverable during ordinary loading.
/// Hardware adapters opt into user-initiated discovery when permission matters.
///
/// - Since: 1.0.0
///
public extension DeviceAdapter {
    ///
    /// Device Adapter - Discovery Requires User Action.
    ///
    /// Defaults to passive discovery for adapters without permission prompts.
    /// Bluetooth and similar adapters override this value explicitly.
    ///
    /// - Since: 1.0.0
    ///
    var discoveryRequiresUserAction: Bool { false }

    ///
    /// Device Adapter - Refreshes Paired Devices Periodically.
    ///
    /// Adapters remain manually refreshed unless their transport benefits from
    /// recurring discovery, such as Bluetooth advertisements or USB hot plug.
    ///
    /// - Since: 1.0.0
    ///
    var refreshesPairedDevicesPeriodically: Bool { false }

    ///
    /// Device Adapter - Periodic Discovery Interval Seconds.
    ///
    /// Eight seconds preserves the original quiet background cadence for
    /// adapters that opt into periodic discovery without choosing a value.
    ///
    /// - Since: 1.0.0
    ///
    var periodicDiscoveryIntervalSeconds: Double { 8 }
}

///
/// Device Session Managing Adapter.
///
/// Adds optional application-lifetime readiness without forcing every device
/// to stay connected. The registry exposes these generic hooks while the
/// adapter translates them into Bluetooth, USB, network, or future transports.
///
/// - Since: 1.0.0
///
public protocol DeviceSessionManagingAdapter: DeviceAdapter {
    ///
    /// Device Session Managing Adapter - Session Policy.
    ///
    /// - Since: 1.0.0
    ///
    var sessionPolicy: DeviceSessionPolicy { get };

    ///
    /// Device Session Managing Adapter - Activate.
    ///
    /// Moves a device into the adapter's ready state and retains any resources
    /// required by its declared session policy.
    ///
    /// - Parameter device: Device to make ready.
    /// - Throws: An identity, transport, or device initialization error.
    ///
    /// - Since: 1.0.0
    ///
    func activate(_ device: DeviceDescriptor) async throws;

    ///
    /// Device Session Managing Adapter - Deactivate.
    ///
    /// Returns a device to its adapter-defined idle state and releases retained
    /// resources. Implementations must make repeated deactivation safe.
    ///
    /// - Parameter device: Device to return to idle.
    /// - Throws: A transport or device cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    func deactivate(_ device: DeviceDescriptor) async throws;
}

///
/// Device Session Reconciling Adapter.
///
/// Lets an adapter repair retained transport state after discovery changes.
/// The application supplies only paired and currently discovered identities;
/// the adapter decides how to validate, release, or recreate its connection.
///
/// - Since: 1.0.0
///
public protocol DeviceSessionReconcilingAdapter: DeviceSessionManagingAdapter {
    ///
    /// Device Session Reconciling Adapter - Reconcile Session.
    ///
    /// - Parameters:
    ///   - pairedDevice: Stable device identity saved by the application.
    ///   - discoveredDevice: Current discovery result, or nil when absent.
    /// - Throws: An identity, transport, or readiness error.
    ///
    /// - Since: 1.0.0
    ///
    func reconcileSession(
        for pairedDevice: DeviceDescriptor,
        discoveredDevice: DeviceDescriptor?
    ) async throws;
}

///
/// Printing Device Adapter.
///
/// Adds printing to an adapter without requiring scanners to implement it.
/// The registry checks the device capability before routing a request.
///
/// - Since: 1.0.0
///
public protocol PrintingDeviceAdapter: DeviceAdapter {
    ///
    /// Printing Device Adapter - Prepare Print.
    ///
    /// Produces the exact device-specific image shown to the user before a job.
    /// Physical adapters apply raster, color, and size rules in this step.
    ///
    /// - Parameters:
    ///   - request: Content to prepare.
    ///   - device: Destination device.
    /// - Returns: Adapter-prepared image artifact.
    /// - Throws: A preparation or validation error.
    ///
    /// - Since: 1.0.0
    ///
    func preparePrint(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation;

    ///
    /// Printing Device Adapter - Print.
    ///
    /// Submits a print request to a device owned by this adapter.
    /// A successful return means the adapter completed its job.
    ///
    /// - Parameters:
    ///   - request: Content to print.
    ///   - device: Destination device.
    /// - Throws: A transport or device error.
    ///
    /// - Since: 1.0.0
    ///
    func print(_ request: PrintJobRequest, on device: DeviceDescriptor) async throws;
}

///
/// Scanning Device Adapter.
///
/// Adds image acquisition to an adapter independently of printing.
/// The returned original bytes can be saved without image edits.
///
/// - Since: 1.0.0
///
public protocol ScanningDeviceAdapter: DeviceAdapter {
    ///
    /// Scanning Device Adapter - Scan.
    ///
    /// Acquires an image from a device owned by this adapter.
    /// The result carries file bytes for the shared library.
    ///
    /// - Parameters:
    ///   - request: Device-declared acquisition choice.
    ///   - device: Source device.
    /// - Returns: Original scan data and its file type.
    /// - Throws: A transport or device error.
    ///
    /// - Since: 1.0.0
    ///
    func scan(
        _ request: ScanJobRequest,
        on device: DeviceDescriptor
    ) async throws -> ScanJobResult;
}

///
/// Scanning Device Adapter - Defaults.
///
/// Preserves a simple default scan for callers that do not present modes.
///
/// - Since: 1.0.0
///
public extension ScanningDeviceAdapter {
    ///
    /// Scanning Device Adapter - Scan With Default Mode.
    ///
    /// - Parameter device: Source device.
    /// - Returns: Original scan data and its file type.
    /// - Throws: A transport or device error.
    ///
    /// - Since: 1.0.0
    ///
    func scan(on device: DeviceDescriptor) async throws -> ScanJobResult {
        return try await scan(ScanJobRequest(), on: device);
    }
}

///
/// Calibrating Device Adapter.
///
/// Adds calibration only to hardware that declares the capability. The app
/// owns the reusable workflow while each adapter owns its protocol commands.
///
/// - Since: 1.0.0
///
public protocol CalibratingDeviceAdapter: DeviceAdapter {
    ///
    /// Calibrating Device Adapter - Requirements.
    ///
    /// Reports physical materials needed before calibration begins.
    ///
    /// - Parameter device: Device that will be calibrated.
    /// - Returns: Device-neutral preparation requirements.
    /// - Throws: A device or transport error.
    ///
    /// - Since: 1.0.0
    ///
    func calibrationRequirements(
        on device: DeviceDescriptor
    ) async throws -> DeviceCalibrationRequirements;

    ///
    /// Calibrating Device Adapter - Calibrate.
    ///
    /// Runs the device-specific calibration procedure. The adapter must detect
    /// and stabilize required material before awaiting start authorization,
    /// then revalidate that material before issuing its first movement command.
    ///
    /// - Parameters:
    ///   - device: Device that will be calibrated.
    ///   - awaitStartAuthorization: Application-owned confirmation boundary.
    /// - Returns: Successful calibration result.
    /// - Throws: A device, material, or transport error.
    ///
    /// - Since: 1.0.0
    ///
    func calibrate(
        on device: DeviceDescriptor,
        awaitStartAuthorization: @escaping DeviceCalibrationStartAuthorization
    ) async throws -> DeviceCalibrationResult;
}
