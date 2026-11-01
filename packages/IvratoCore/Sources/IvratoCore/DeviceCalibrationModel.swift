import Foundation;

///
/// Device Calibration Material.
///
/// Describes physical material required by a calibration procedure without
/// exposing device-specific transport commands to the application layer.
///
/// - Since: 1.0.0
///
public enum DeviceCalibrationMaterial: String, Codable, Hashable, Sendable {
    case calibrationSheet;
}

///
/// Device Calibration Requirements.
///
/// Gives the application enough information to prepare the user before the
/// owning hardware adapter starts its calibration procedure.
///
/// - Since: 1.0.0
///
public struct DeviceCalibrationRequirements: Codable, Equatable, Sendable {
    public let requiredMaterials: Set<DeviceCalibrationMaterial>;

    ///
    /// Device Calibration Requirements - Constructor.
    ///
    /// - Parameter requiredMaterials: Physical materials needed for calibration.
    ///
    /// - Since: 1.0.0
    ///
    public init(requiredMaterials: Set<DeviceCalibrationMaterial> = []) {
        self.requiredMaterials = requiredMaterials;
    }
}

///
/// Device Calibration Start Authorization.
///
/// Suspends a hardware adapter after it has detected and stabilized required
/// material but before it issues any command that can move that material.
/// The application completes this callback only after an explicit user action.
///
/// - Since: 1.0.0
///
public typealias DeviceCalibrationStartAuthorization = @Sendable () async throws -> Void;

///
/// Device Calibration Result.
///
/// Reports successful completion without exposing a manufacturer's private
/// calibration bytes to application storage or UI code.
///
/// - Since: 1.0.0
///
public struct DeviceCalibrationResult: Equatable, Sendable {
    public let completedAt: Date;

    ///
    /// Device Calibration Result - Constructor.
    ///
    /// - Parameter completedAt: Time at which the adapter completed calibration.
    ///
    /// - Since: 1.0.0
    ///
    public init(completedAt: Date = Date()) {
        self.completedAt = completedAt;
    }
}
