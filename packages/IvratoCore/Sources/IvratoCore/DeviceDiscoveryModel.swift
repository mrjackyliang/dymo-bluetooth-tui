///
/// Device Discovery Failure.
///
/// Records one adapter's discovery error while other adapters continue.
/// The Devices view can report this without hiding available hardware.
///
/// - Since: 1.0.0
///
public struct DeviceDiscoveryFailure: Sendable {
    public let adapterIdentifier: String;
    public let message: String;

    ///
    /// Device Discovery Failure - Constructor.
    ///
    /// Keeps the adapter identity alongside a user-readable failure.
    /// The registry creates one value for each failed adapter.
    ///
    /// - Parameters:
    ///   - adapterIdentifier: Identifier of the failed adapter.
    ///   - message: Description of the failure.
    ///
    /// - Since: 1.0.0
    ///
    public init(adapterIdentifier: String, message: String) {
        self.adapterIdentifier = adapterIdentifier;
        self.message = message;
    }
}

///
/// Device Discovery Report.
///
/// Carries usable devices and discovery problems together.
/// One failing transport cannot suppress devices from another.
///
/// - Since: 1.0.0
///
public struct DeviceDiscoveryReport: Sendable {
    public let devices: [DeviceDescriptor];
    public let failures: [DeviceDiscoveryFailure];

    ///
    /// Device Discovery Report - Constructor.
    ///
    /// Bundles discovery results for the shared Devices view.
    /// Both collections may be empty when nothing is available.
    ///
    /// - Parameters:
    ///   - devices: Devices found by working adapters.
    ///   - failures: Errors from adapters that failed.
    ///
    /// - Since: 1.0.0
    ///
    public init(devices: [DeviceDescriptor], failures: [DeviceDiscoveryFailure]) {
        self.devices = devices;
        self.failures = failures;
    }
}
