///
/// Device Session Policy.
///
/// Tells the application whether an adapter performs work through short-lived
/// calls or keeps a device ready for the lifetime of the application. The
/// policy stays device-neutral; adapters own every transport-specific command.
///
/// - Since: 1.0.0
///
public enum DeviceSessionPolicy: String, Codable, Hashable, Sendable {
    case onDemand;
    case whileApplicationRuns;
}
