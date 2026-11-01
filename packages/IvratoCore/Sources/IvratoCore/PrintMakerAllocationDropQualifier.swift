import Foundation;

/// Result of the deliberately no-raster PrintMaker cleanup qualification.
///
/// - Since: 1.0.0
///
public struct PrintMakerAllocationDropResult: Equatable, Sendable {
    /// Ephemeral job identifier that was explicitly dropped.
    ///
    /// - Since: 1.0.0
    ///
    public let jobIdentifier: UInt16;

    /// Final current-job value, which must be zero for successful cleanup.
    ///
    /// - Since: 1.0.0
    ///
    public let finalCurrentJob: UInt16;

    /// Creates one redacted qualification result.
    ///
    /// - Since: 1.0.0
    ///
    internal init(jobIdentifier: UInt16, finalCurrentJob: UInt16) {
        self.jobIdentifier = jobIdentifier;
        self.finalCurrentJob = finalCurrentJob;
    }
}

/// Stable errors presented by the signed qualification application.
///
/// - Since: 1.0.0
///
public enum PrintMakerAllocationDropError: LocalizedError, Equatable, Sendable {
    /// The app was built without the generated portable engine.
    ///
    /// - Since: 1.0.0
    ///
    case engineUnavailable;

    /// No qualified advertisement appeared during the bounded scan.
    ///
    /// - Since: 1.0.0
    ///
    case deviceUnavailable;

    /// More than one qualified unit appeared, so selection was ambiguous.
    ///
    /// - Since: 1.0.0
    ///
    case ambiguousDeviceCount(Int);

    /// The connected identity differed from the physically observed family.
    ///
    /// - Since: 1.0.0
    ///
    case identityMismatch;

    /// A cartridge or existing job made allocation unsafe.
    ///
    /// - Since: 1.0.0
    ///
    case unsafePreflight;

    /// A previous operation left device state uncertain.
    ///
    /// - Since: 1.0.0
    ///
    case recoveryRequired;

    /// The printer explicitly rejected one HPLPP command.
    ///
    /// - Since: 1.0.0
    ///
    case deviceRejected(command: UInt8, errorCode: UInt8);

    /// Drop completed without a current-job-zero proof.
    ///
    /// - Since: 1.0.0
    ///
    case cleanupNotVerified;

    /// Native or protocol work failed outside the stable cases above.
    ///
    /// - Since: 1.0.0
    ///
    case operationFailed(String);

    /// User-readable qualification failure.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .engineUnavailable: do {
                return "This signed build does not include the PrintMaker engine.";
            }

            case .deviceUnavailable: do {
                return "No qualified PrintMaker advertisement was found.";
            }

            case .ambiguousDeviceCount(let count): do {
                return "Found \(count) qualified PrintMakers. Leave only the test unit powered on.";
            }

            case .identityMismatch: do {
                return "The connected printer did not match the qualified PrintMaker family.";
            }

            case .unsafePreflight: do {
                return "Qualification requires the ink cartridge disconnected and current job zero.";
            }

            case .recoveryRequired: do {
                return "Printer state is uncertain. Keep the cartridge disconnected and stop qualification.";
            }

            case .deviceRejected(let command, let errorCode): do {
                return String(
                    format: "The printer rejected command %02X with error %02X.",
                    command,
                    errorCode
                );
            }

            case .cleanupNotVerified: do {
                return "The printer did not prove that the allocated job was removed.";
            }

            case .operationFailed(let message): do {
                return "PrintMaker qualification failed: \(message)";
            }
        }
    }
}

/// Runs the one opt-in allocation/drop gate inside the signed Apple app.
///
/// - Since: 1.0.0
///
public struct PrintMakerAllocationDropQualifier: Sendable {
    /// Creates a stateless qualification workflow.
    ///
    /// - Since: 1.0.0
    ///
    public init() {}

    /// Discovers exactly one unit, allocates no raster, drops it, and exits.
    ///
    /// - Since: 1.0.0
    ///
    public func run() async throws -> PrintMakerAllocationDropResult {
        #if canImport(IvratoEngine)
        let adapter = PrintMakerAdapter();
        let devices: [DeviceDescriptor];

        do {
            devices = try await adapter.discover();
        } catch {
            throw Self.mapError(error);
        }

        guard !devices.isEmpty else {
            throw PrintMakerAllocationDropError.deviceUnavailable;
        }
        guard devices.count == 1,
              let device = devices.first else {
            throw PrintMakerAllocationDropError.ambiguousDeviceCount(devices.count);
        }

        do {
            try await adapter.activate(device);
            let result = try await adapter.qualifyAllocationAndImmediateDrop(
                on: device
            );
            guard let finalCurrentJob = result.finalStatus.currentJob else {
                throw PrintMakerAllocationDropError.cleanupNotVerified;
            }
            try await adapter.deactivate(device);

            return PrintMakerAllocationDropResult(
                jobIdentifier: result.jobIdentifier,
                finalCurrentJob: finalCurrentJob
            );
        } catch {
            try? await adapter.deactivate(device);
            throw Self.mapError(error);
        }
        #else
        throw PrintMakerAllocationDropError.engineUnavailable;
        #endif
    }

    /// Converts internal transport and session errors into a public boundary.
    ///
    /// - Since: 1.0.0
    ///
    private static func mapError(_ error: Error) -> PrintMakerAllocationDropError {
        if let qualificationError = error as? PrintMakerAllocationDropError {
            return qualificationError;
        }

        guard let sessionError = error as? PrintMakerSessionError else {
            return .operationFailed(error.localizedDescription);
        }

        switch sessionError {
            case .identityMismatch: do {
                return .identityMismatch;
            }

            case .unsafeAllocationPreflight: do {
                return .unsafePreflight;
            }

            case .recoveryRequired, .notReady: do {
                return .recoveryRequired;
            }

            case .deviceRejected(let command, let errorCode): do {
                return .deviceRejected(command: command, errorCode: errorCode);
            }

            case .cleanupNotVerified: do {
                return .cleanupNotVerified;
            }
        }
    }
}
