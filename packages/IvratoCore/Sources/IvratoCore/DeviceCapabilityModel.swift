import Foundation;

///
/// Device Capability.
///
/// Describes an action a discovered device can perform.
///
/// - Since: 1.0.0
///
public enum DeviceCapability: String, Codable, Hashable, Sendable {
    case printing;
    case scanning;
    case calibration;
}
