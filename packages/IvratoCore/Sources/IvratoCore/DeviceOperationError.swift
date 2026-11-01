import Foundation;

///
/// Device Operation Error.
///
/// Describes failures shared by simulated and physical adapters.
/// Transport-specific errors may also be thrown by an adapter.
///
/// - Since: 1.0.0
///
public enum DeviceOperationError: LocalizedError, Sendable {
    case unsupportedCapability;
    case adapterUnavailable;
    case unknownDevice;
    case emptyPrintContent;
    case invalidPrintImage;
    case unsupportedPrintArea;
    case printPreparationRequired;
    case unsupportedScanMode;
    case scanEncodingFailed;
    case invalidArtifactType;

    ///
    /// Device Operation Error - Error Description.
    ///
    /// Supplies a short message that the Devices view can display.
    /// Each case points to a concrete job or routing problem.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .unsupportedCapability: do {
                return String(localized: "This device does not support that action.", bundle: .module);
            }

            case .adapterUnavailable: do {
                return String(localized: "The device adapter is unavailable.", bundle: .module);
            }

            case .unknownDevice: do {
                return String(localized: "The selected device is no longer available.", bundle: .module);
            }

            case .emptyPrintContent: do {
                return String(localized: "Enter text before starting a print job.", bundle: .module);
            }

            case .invalidPrintImage: do {
                return String(localized: "This design could not be opened as a printable image.", bundle: .module);
            }

            case .unsupportedPrintArea: do {
                return String(localized: "The design dimensions do not match a print area reported by this printer.", bundle: .module);
            }

            case .printPreparationRequired: do {
                return String(localized: "This printer needs a device-specific preview and printable-area check before printing.", bundle: .module);
            }

            case .unsupportedScanMode: do {
                return String(localized: "This scanner does not support the selected scan mode.", bundle: .module);
            }

            case .scanEncodingFailed: do {
                return String(localized: "The scan image could not be created.", bundle: .module);
            }

            case .invalidArtifactType: do {
                return String(localized: "The scan returned an unsupported file type.", bundle: .module);
            }
        }
    }
}
