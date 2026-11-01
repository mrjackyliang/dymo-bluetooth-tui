import Foundation;

///
/// Plustek ePhoto Z300 M21 Scan Stream Error.
///
/// Rejects malformed image blocks and scans that exceed the verified transport
/// envelope before unbounded data can enter the app.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21ScanStreamError: LocalizedError, Equatable, Sendable {
    case invalidBlockLength(expected: Int, actual: Int);
    case invalidStatus;
    case maximumLineCountExceeded;
    case incomplete;
    case emptySensorData;

    ///
    /// Plustek ePhoto Z300 M21 Scan Stream Error - Error Description.
    ///
    /// Describes the stream invariant that failed during acquisition.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case let .invalidBlockLength(expected, actual): do {
                return String(
                    localized: "The Plustek ePhoto Z300 returned \(actual) of \(expected) image bytes.",
                    bundle: .module,
                    comment: "The placeholders are the received and expected byte counts."
                );
            }

            case .invalidStatus: do {
                return String(localized: "The Plustek ePhoto Z300 returned an invalid scan status.", bundle: .module);
            }

            case .maximumLineCountExceeded: do {
                return String(localized: "The Plustek ePhoto Z300 scan exceeded its verified maximum length.", bundle: .module);
            }

            case .incomplete: do {
                return String(localized: "The Plustek ePhoto Z300 scan ended before its trailing edge cleared.", bundle: .module);
            }

            case .emptySensorData: do {
                return String(localized: "The Plustek ePhoto Z300 fed the photo but returned no usable image data.", bundle: .module);
            }
        }
    }
}

///
/// Plustek ePhoto Z300 M21 Scan Stream.
///
/// Accumulates fixed-size RGB blocks and stops only after the hardware trailing
/// edge signal plus the measured sensor-to-exit postfeed distance.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21ScanStream: Sendable {
    internal private(set) var lineCount: Int = 0;
    internal private(set) var didObserveTrailingEdge: Bool = false;

    private let configuration: PlustekEPhotoZ300M21ScanConfiguration;
    private var imageData: Data = Data();
    private var remainingPostfeedLines: Int?;
    private var isComplete: Bool = false;

    ///
    /// Plustek ePhoto Z300 M21 Scan Stream - Constructor.
    ///
    /// Binds stream validation to one resolution-specific device profile.
    ///
    /// - Parameter configuration: Selected scan configuration.
    ///
    /// - Since: 1.0.0
    ///
    internal init(configuration: PlustekEPhotoZ300M21ScanConfiguration) {
        self.configuration = configuration;
    }

    ///
    /// Plustek ePhoto Z300 M21 Scan Stream - Append.
    ///
    /// Adds one complete image block and applies the scanner's semantic status
    /// transition without inspecting image content to guess the photo edge.
    ///
    /// - Parameters:
    ///   - block: One fixed-size interleaved RGB block.
    ///   - status: Two-byte scan status response.
    /// - Returns: Whether the measured postfeed distance has completed.
    /// - Throws: A block, status, or line-limit validation error.
    ///
    /// - Since: 1.0.0
    ///
    internal mutating func append(
        block: Data,
        status: Data
    ) throws -> Bool {
        guard !isComplete else {
            return true;
        }
        guard block.count == configuration.bulkReadLength else {
            throw PlustekEPhotoZ300M21ScanStreamError.invalidBlockLength(
                expected: configuration.bulkReadLength,
                actual: block.count
            );
        }
        guard status.count == 2,
              status[1] == 0x55 else {
            throw PlustekEPhotoZ300M21ScanStreamError.invalidStatus;
        }

        let newLineCount = lineCount + configuration.linesPerBulkRead;
        guard newLineCount <= configuration.maximumLineCount else {
            throw PlustekEPhotoZ300M21ScanStreamError.maximumLineCountExceeded;
        }

        imageData.append(block);
        lineCount = newLineCount;

        if let remainingPostfeedLines {
            let updatedRemainingLines = max(
                remainingPostfeedLines - configuration.linesPerBulkRead,
                0
            );
            self.remainingPostfeedLines = updatedRemainingLines;
            if updatedRemainingLines == 0 {
                isComplete = true;
            }

            return isComplete;
        }

        let signalsTrailingEdge = status[0] & 0xc0 == 0xc0;
        if signalsTrailingEdge {
            didObserveTrailingEdge = true;
            remainingPostfeedLines = configuration.postfeedLineCount;
        }

        return false;
    }

    ///
    /// Plustek ePhoto Z300 M21 Scan Stream - Raw Scan.
    ///
    /// Produces a complete uncropped scanner canvas after hardware termination.
    ///
    /// - Returns: Complete raw RGB scan.
    /// - Throws: An incomplete-stream error.
    ///
    /// - Since: 1.0.0
    ///
    internal func rawScan() throws -> PlustekEPhotoZ300RawScan {
        guard isComplete,
              didObserveTrailingEdge else {
            throw PlustekEPhotoZ300M21ScanStreamError.incomplete;
        }
        guard Self.containsMeaningfulSensorData(imageData) else {
            throw PlustekEPhotoZ300M21ScanStreamError.emptySensorData;
        }

        return PlustekEPhotoZ300RawScan(
            pixelWidth: configuration.pixelWidth,
            pixelHeight: lineCount,
            dotsPerInch: configuration.dotsPerInch,
            channelLineSeparation: configuration.channelLineSeparation,
            imageData: imageData
        );
    }

    private static func containsMeaningfulSensorData(_ data: Data) -> Bool {
        guard !data.isEmpty else {
            return false;
        }

        var histogram = [Int](repeating: 0, count: 256);
        for byte in data {
            histogram[Int(byte)] += 1;
        }

        let dominantByteCount = histogram.max() ?? data.count;
        let minimumVariationCount = max(1_024, data.count / 10_000);
        return data.count - dominantByteCount >= minimumVariationCount;
    }
}
