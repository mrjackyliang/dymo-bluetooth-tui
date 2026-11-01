import Foundation;

///
/// DYMO LetraTag Error.
///
/// Describes validated preparation, Bluetooth, and printer status failures.
/// User-facing messages avoid exposing protocol implementation details.
///
/// - Since: 1.0.0
///
public enum DYMOLetraTagError: LocalizedError, Equatable, Sendable {
    case unsupportedContent;
    case invalidDimensions;
    case invalidRaster;
    case encodingFailed;
    case bluetoothUnavailable;
    case bluetoothUnauthorized;
    case operationBusy;
    case connectionFailed;
    case serviceUnavailable;
    case characteristicUnavailable;
    case notificationFailed;
    case writeFailed;
    case writeLimitTooSmall;
    case timedOut;
    case printCancelled;
    case lowBattery;
    case noCassette;
    case printRejected(UInt8);

    ///
    /// DYMO LetraTag Error - Error Description.
    ///
    /// Maps transport and printer states to concise recovery guidance.
    /// Raw status values remain available for otherwise unknown failures.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .unsupportedContent: do {
                return String(localized: "The LetraTag requires a rendered label image.", bundle: .module);
            }

            case .invalidDimensions: do {
                return String(localized: "This design does not match the calibrated LetraTag print area.", bundle: .module);
            }

            case .invalidRaster: do {
                return String(localized: "The LetraTag preview must be exactly 100 by 30 pixels.", bundle: .module);
            }

            case .encodingFailed: do {
                return String(localized: "Ivrato could not prepare the monochrome LetraTag image.", bundle: .module);
            }

            case .bluetoothUnavailable: do {
                return String(localized: "Bluetooth is unavailable. Turn it on and keep the LetraTag nearby.", bundle: .module);
            }

            case .bluetoothUnauthorized: do {
                return String(localized: "Allow Ivrato to use Bluetooth in System Settings.", bundle: .module);
            }

            case .operationBusy: do {
                return String(localized: "The LetraTag adapter is already handling another operation.", bundle: .module);
            }

            case .connectionFailed: do {
                return String(localized: "Ivrato could not connect to the LetraTag.", bundle: .module);
            }

            case .serviceUnavailable: do {
                return String(localized: "The connected device did not expose the LT-200B print service.", bundle: .module);
            }

            case .characteristicUnavailable: do {
                return String(localized: "The connected LetraTag did not expose its print controls.", bundle: .module);
            }

            case .notificationFailed: do {
                return String(localized: "Ivrato could not receive print status from the LetraTag.", bundle: .module);
            }

            case .writeFailed: do {
                return String(localized: "The label data could not be sent to the LetraTag.", bundle: .module);
            }

            case .writeLimitTooSmall: do {
                return String(localized: "The Bluetooth connection cannot carry a LetraTag print job.", bundle: .module);
            }

            case .timedOut: do {
                return String(localized: "The LetraTag did not respond in time.", bundle: .module);
            }

            case .printCancelled: do {
                return String(localized: "The LetraTag cancelled the print job.", bundle: .module);
            }

            case .lowBattery: do {
                return String(localized: "The LetraTag batteries are too low to print.", bundle: .module);
            }

            case .noCassette: do {
                return String(localized: "Insert a LetraTag cassette and try again.", bundle: .module);
            }

            case .printRejected(let status): do {
                return String(
                    localized: "The LetraTag rejected the print job with status \(status).",
                    bundle: .module,
                    comment: "The placeholder is the printer's numeric status code."
                );
            }
        }
    }
}
