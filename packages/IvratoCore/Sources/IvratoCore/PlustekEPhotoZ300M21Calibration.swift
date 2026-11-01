import Foundation;

///
/// Plustek ePhoto Z300 M21 Calibration Header.
///
/// Contains only the semantic values needed to configure the analog front end
/// and validate the resolution-specific correction table read from flash.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationHeader: Equatable, Sendable {
    internal let channelOffsets: [UInt16];
    internal let channelGains: [UInt16];
    internal let resolutionDotsPerInch: Int;
    internal let sampleWordCount: Int;
    internal let pixelsPerChannel: Int;
}

///
/// Plustek ePhoto Z300 M21 Calibration Error.
///
/// Rejects incomplete or mismatched flash content before it can be uploaded to
/// the scanner controller for a new acquisition.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21CalibrationError: LocalizedError, Equatable, Sendable {
    case incompleteHeader;
    case unsupportedFormat(UInt32);
    case resolutionMismatch;
    case invalidSampleCount;
    case incompleteSamples;
    case invalidPackedLength;

    ///
    /// Plustek ePhoto Z300 M21 Calibration Error - Error Description.
    ///
    /// Gives the device layer stable diagnostics for invalid calibration data.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .incompleteHeader: do {
                return String(localized: "The Plustek ePhoto Z300 calibration header is incomplete.", bundle: .module);
            }

            case let .unsupportedFormat(version): do {
                return String(
                    localized: "The Plustek ePhoto Z300 calibration format \(version) is unsupported.",
                    bundle: .module,
                    comment: "The placeholder is the calibration data format version number."
                );
            }

            case .resolutionMismatch: do {
                return String(localized: "The Plustek ePhoto Z300 calibration does not match the scan resolution.", bundle: .module);
            }

            case .invalidSampleCount: do {
                return String(localized: "The Plustek ePhoto Z300 calibration sample count is invalid.", bundle: .module);
            }

            case .incompleteSamples: do {
                return String(localized: "The Plustek ePhoto Z300 calibration samples are incomplete.", bundle: .module);
            }

            case .invalidPackedLength: do {
                return String(localized: "The Plustek ePhoto Z300 calibration upload length is invalid.", bundle: .module);
            }
        }
    }
}

///
/// Plustek ePhoto Z300 M21 Calibration.
///
/// Interprets the documented fields from device flash and packs sample words
/// into the controller's fixed 512-byte upload layout.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21Calibration {
    private static let headerLength: Int = 32;
    private static let formatVersion: UInt32 = 1;
    private static let channelCount: Int = 3;
    private static let wordLength: Int = 4;
    private static let wordsPerBlock: Int = 126;
    private static let paddingLength: Int = 8;

    ///
    /// Plustek ePhoto Z300 M21 Calibration - Parse Header.
    ///
    /// Validates the flash table against the selected physical scan mode.
    ///
    /// - Parameters:
    ///   - flashData: Complete resolution-specific flash bank.
    ///   - configuration: Selected scan configuration.
    /// - Returns: Validated semantic header.
    /// - Throws: A calibration validation error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func parseHeader(
        from flashData: Data,
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) throws -> PlustekEPhotoZ300M21CalibrationHeader {
        guard flashData.count >= Self.headerLength else {
            throw PlustekEPhotoZ300M21CalibrationError.incompleteHeader;
        }

        let channelOffsets = [
            Self.readUInt16(flashData, offset: 0),
            Self.readUInt16(flashData, offset: 2),
            Self.readUInt16(flashData, offset: 4),
        ];
        let channelGains = [
            Self.readUInt16(flashData, offset: 6),
            Self.readUInt16(flashData, offset: 8),
            Self.readUInt16(flashData, offset: 10),
        ];
        let resolutionDotsPerInch = Int(Self.readUInt16(flashData, offset: 12));
        let formatVersion = Self.readUInt32(flashData, offset: 16);
        let sampleWordCount = Int(Self.readUInt32(flashData, offset: 20));
        let pixelsPerChannel = Int(Self.readUInt32(flashData, offset: 24));

        guard formatVersion == Self.formatVersion else {
            throw PlustekEPhotoZ300M21CalibrationError.unsupportedFormat(formatVersion);
        }
        guard resolutionDotsPerInch == configuration.dotsPerInch,
              pixelsPerChannel == configuration.pixelWidth else {
            throw PlustekEPhotoZ300M21CalibrationError.resolutionMismatch;
        }
        guard sampleWordCount > 0,
              sampleWordCount == pixelsPerChannel * Self.channelCount else {
            throw PlustekEPhotoZ300M21CalibrationError.invalidSampleCount;
        }

        let sampleLength = sampleWordCount * Self.wordLength;
        guard flashData.count >= Self.headerLength + sampleLength else {
            throw PlustekEPhotoZ300M21CalibrationError.incompleteSamples;
        }

        return PlustekEPhotoZ300M21CalibrationHeader(
            channelOffsets: channelOffsets,
            channelGains: channelGains,
            resolutionDotsPerInch: resolutionDotsPerInch,
            sampleWordCount: sampleWordCount,
            pixelsPerChannel: pixelsPerChannel
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration - Pack.
    ///
    /// Adds the eight-byte controller padding after each complete 126-word
    /// sample group while leaving a final partial group unpadded.
    ///
    /// - Parameters:
    ///   - flashData: Complete resolution-specific flash bank.
    ///   - configuration: Selected scan configuration.
    /// - Returns: Packed controller upload data.
    /// - Throws: A calibration validation error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func pack(
        _ flashData: Data,
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) throws -> Data {
        let header = try Self.parseHeader(
            from: flashData,
            configuration: configuration
        );
        let sampleLength = header.sampleWordCount * Self.wordLength;
        let sampleStart = Self.headerLength;
        let sampleEnd = sampleStart + sampleLength;
        let sampleData = flashData.subdata(in: sampleStart..<sampleEnd);
        let blockSampleLength = Self.wordsPerBlock * Self.wordLength;
        var packedData = Data();
        packedData.reserveCapacity(configuration.packedCalibrationLength);

        var offset = 0;
        while offset < sampleData.count {
            let end = min(offset + blockSampleLength, sampleData.count);
            let block = sampleData.subdata(in: offset..<end);
            packedData.append(block);
            if block.count == blockSampleLength {
                packedData.append(Data(repeating: 0, count: Self.paddingLength));
            }
            offset = end;
        }

        guard packedData.count == configuration.packedCalibrationLength else {
            throw PlustekEPhotoZ300M21CalibrationError.invalidPackedLength;
        }

        return packedData;
    }

    private static func readUInt16(
        _ data: Data,
        offset: Int
    ) -> UInt16 {
        return UInt16(data[offset])
            | (UInt16(data[offset + 1]) << 8);
    }

    private static func readUInt32(
        _ data: Data,
        offset: Int
    ) -> UInt32 {
        return UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24);
    }
}
