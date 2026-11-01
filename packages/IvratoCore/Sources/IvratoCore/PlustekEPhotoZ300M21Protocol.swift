import Foundation;

///
/// Plustek ePhoto Z300 M21 Protocol Error.
///
/// Reports semantic device failures separately from native USB transport
/// failures so the app can preserve both operation and shutdown diagnostics.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21ProtocolError: LocalizedError, Equatable, Sendable {
    case invalidProfileData;
    case documentMissing;
    case invalidDocumentResponse;
    case controllerTransferTimedOut;
    case scanStartTimedOut;
    case stopFailed(String);
    case operationAndStopFailed(operation: String, stop: String);

    ///
    /// Plustek ePhoto Z300 M21 Protocol Error - Error Description.
    ///
    /// Supplies stable user-facing diagnostics without exposing captured data.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .invalidProfileData: do {
                return String(localized: "The Plustek ePhoto Z300 M21U profile is invalid.", bundle: .module);
            }

            case .documentMissing: do {
                return String(localized: "Insert a photo into the Plustek ePhoto Z300 before scanning.", bundle: .module);
            }

            case .invalidDocumentResponse: do {
                return String(localized: "The Plustek ePhoto Z300 returned an invalid document sensor response.", bundle: .module);
            }

            case .controllerTransferTimedOut: do {
                return String(localized: "The Plustek ePhoto Z300 controller did not finish its transfer.", bundle: .module);
            }

            case .scanStartTimedOut: do {
                return String(localized: "The Plustek ePhoto Z300 did not begin feeding the photo.", bundle: .module);
            }

            case let .stopFailed(message): do {
                return String(
                    localized: "The Plustek ePhoto Z300 scan completed, but its stop sequence failed: \(message)",
                    bundle: .module,
                    comment: "The placeholder is the underlying error message."
                );
            }

            case let .operationAndStopFailed(operation, stop): do {
                return String(
                    localized: "The Plustek ePhoto Z300 scan failed (\(operation)) and its stop sequence also failed (\(stop)).",
                    bundle: .module,
                    comment: "The placeholders are the scan error message and the stop sequence error message."
                );
            }
        }
    }
}

internal typealias PlustekEPhotoZ300M21Delay = @Sendable (UInt64) async throws -> Void;

///
/// Plustek ePhoto Z300 M21 Protocol.
///
/// Implements the M21U controller lifecycle as named operations while the USB
/// transport remains responsible only for macOS interface access.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21Protocol {
    private static let vendorRequest: UInt8 = 0xa0;
    private static let registerWriteValue: UInt16 = 0x0083;
    private static let memoryTransferValue: UInt16 = 0x0082;
    private static let memoryReadIndex: UInt16 = 0;
    private static let memoryWriteIndex: UInt16 = 1;
    private static let bulkInputEndpoint: UInt8 = 0x81;
    private static let bulkOutputEndpoint: UInt8 = 0x02;
    private static let controllerMemoryAddress: UInt32 = 0x1000_0000;
    private static let calibrationMemoryAddress: UInt32 = 0x1001_4000;
    private static let gammaMemoryAddresses: [UInt32] = [
        0x0100_0000,
        0x0100_0200,
        0x0100_0400,
    ];
    private static let timingMemoryAddresses: [UInt32] = [
        0x1000_0000,
        0x1000_4000,
        0x1000_8000,
    ];
    private static let controllerPollLimit: Int = 128;
    private static let scanStartPollLimit: Int = 512;
    private static let maximumDocumentPollLimit: Int = 12_000;
    private static let controlTimeoutSeconds: TimeInterval = 2;
    private static let bulkTimeoutSeconds: TimeInterval = 10;
    private static let documentPollNanoseconds: UInt64 = 25_000_000;
    private static let resetSettleNanoseconds: UInt64 = 100_000_000;
    private static let initializationSettleNanoseconds: UInt64 = 50_000_000;

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Initialization Transfers.
    ///
    /// Builds the fixed M21U startup sequence as semantic control operations.
    /// The resulting plan contains configuration only and no captured payload.
    ///
    /// - Returns: M21U initialization control transfers.
    /// - Throws: A profile or control-transfer validation error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func initializationTransfers() throws -> [PlustekEPhotoZ300USBControlTransfer] {
        var transfers: [PlustekEPhotoZ300USBControlTransfer] = [
            try Self.controlRead(value: 0x008a, index: 0x26fe, length: 1),
            try Self.controlRead(value: 0x008e, index: 0x0322, length: 2),
            try Self.controlRead(value: 0x008e, index: 0x0322, length: 2),
            try Self.registerWrite(address: 0x0e, value: 0x00),
        ];
        transfers.append(
            contentsOf: try Self.registerBlockTransfers(
                PlustekEPhotoZ300M21StaticProfile.initialControllerRegisterBlockHexadecimalStrings
            )
        );
        transfers.append(contentsOf: try Self.clockAndControllerSetupTransfers());
        transfers.append(try Self.registerWrite(address: 0x0a, value: 0x48));
        transfers.append(contentsOf: try Self.defaultAnalogFrontEndTransfers());
        transfers.append(try Self.controlRead(value: 0x008e, index: 0x3722, length: 2));
        transfers.append(try Self.controlRead(value: 0x008e, index: 0x3222, length: 2));
        transfers.append(try Self.documentSensorRead());
        transfers.append(try Self.controlRead(value: 0x008e, index: 0x3222, length: 2));
        transfers.append(try Self.documentSensorRead());
        transfers.append(
            contentsOf: try Self.registerBlockTransfers(
                PlustekEPhotoZ300M21StaticProfile.readyControllerRegisterBlockHexadecimalStrings
            )
        );
        transfers.append(contentsOf: try Self.clockAndControllerSetupTransfers());
        transfers.append(
            try Self.controlWrite(
                value: 0x008b,
                index: 0x000b,
                payload: Self.littleEndianData(UInt32(0))
            )
        );
        transfers.append(try Self.controlRead(value: 0x008a, index: 0x000f, length: 64));
        transfers.append(try Self.documentSensorRead());
        transfers.append(try Self.documentSensorRead());
        transfers.append(try Self.registerWrite(address: 0x03, value: 0x00));
        transfers.append(contentsOf: try Self.defaultAnalogFrontEndTransfers());
        transfers.append(try Self.controlRead(value: 0x008e, index: 0x0000, length: 1));

        guard transfers.count == 56 else {
            throw PlustekEPhotoZ300M21ProtocolError.invalidProfileData;
        }

        return transfers;
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Initialize.
    ///
    /// Moves a claimed M21U interface from yellow idle into its ready state.
    ///
    /// - Parameter connection: Claimed scanner connection.
    /// - Throws: A profile or USB transport error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func initialize(
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws {
        let transfers = try Self.initializationTransfers();
        for (transferIndex, transfer) in transfers.enumerated() {
            _ = try await connection.sendControlTransfer(transfer);
            switch transferIndex {
                case 15: do {
                    try await delay(Self.resetSettleNanoseconds);
                }

                case 24, 27, 29: do {
                    try await delay(Self.initializationSettleNanoseconds);
                }

                default: do {
                    break;
                }
            }
        }
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Verify Ready Connection.
    ///
    /// Performs the same read-only document sensor request used by normal scan
    /// preparation. A USB power cycle invalidates the retained interface and
    /// makes this request fail, allowing the adapter to reopen and initialize
    /// the scanner without moving media or changing its ready state.
    ///
    /// - Parameter connection: Retained initialized scanner connection.
    /// - Throws: A USB or invalid sensor response error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func verifyReadyConnection(
        on connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        let response = try await Self.sendDocumentRead(connection);
        _ = try Self.documentIsPresent(response);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Scan.
    ///
    /// Configures, starts, acquires, and explicitly stops one M21U scan. Once
    /// activation begins, the stop sequence is attempted for every exit path.
    ///
    /// - Parameters:
    ///   - connection: Initialized scanner connection.
    ///   - resolution: Requested physical acquisition mode.
    ///   - documentPollLimit: Maximum insertion polls before the scan stops.
    /// - Returns: Complete uncropped raw RGB scan.
    /// - Throws: A protocol, calibration, stream, cancellation, or USB error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func scan(
        on connection: any PlustekEPhotoZ300USBConnection,
        resolution: PlustekEPhotoZ300ScanResolution,
        documentPollLimit: Int = 2_400,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws -> PlustekEPhotoZ300RawScan {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: resolution
        );
        try await Self.prepareScan(
            on: connection,
            configuration: configuration,
            documentPollLimit: documentPollLimit,
            delay: delay
        );

        let operationResult: Result<PlustekEPhotoZ300RawScan, Error>;
        do {
            try await Self.activateScan(
                on: connection,
                configuration: configuration
            );
            operationResult = .success(
                try await Self.acquireScan(
                    on: connection,
                    configuration: configuration
                )
            );
        } catch {
            operationResult = .failure(error);
        }

        let stopError: Error?;
        do {
            try await Self.stopScan(
                on: connection,
                configuration: configuration
            );
            stopError = nil;
        } catch {
            stopError = error;
        }

        if let stopError {
            switch operationResult {
                case .success: do {
                    throw PlustekEPhotoZ300M21ProtocolError.stopFailed(
                        Self.message(for: stopError)
                    );
                }

                case let .failure(operationError): do {
                    throw PlustekEPhotoZ300M21ProtocolError.operationAndStopFailed(
                        operation: Self.message(for: operationError),
                        stop: Self.message(for: stopError)
                    );
                }
            }
        }

        return try operationResult.get();
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Transfer Descriptor.
    ///
    /// Encodes controller memory address and length in little-endian order.
    ///
    /// - Parameters:
    ///   - address: Controller memory address.
    ///   - length: Transfer byte count.
    /// - Returns: Eight-byte transfer descriptor.
    ///
    /// - Since: 1.0.0
    ///
    internal static func transferDescriptor(
        address: UInt32,
        length: UInt32
    ) -> Data {
        var data = Self.littleEndianData(address);
        data.append(Self.littleEndianData(length));
        return data;
    }

    internal static func prepareScan(
        on connection: any PlustekEPhotoZ300USBConnection,
        configuration: PlustekEPhotoZ300M21ScanConfiguration,
        documentPollLimit: Int = 2_400,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws {
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x3222, length: 2);
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x3222, length: 2);
        try await Self.waitForDocument(
            on: connection,
            pollLimit: documentPollLimit,
            delay: delay
        );

        try await Self.sendRegisterWrite(connection, address: 0x5f, value: 0x05);
        try await Self.sendRegisterWrite(connection, address: 0x35, value: 0x0f);
        try await Self.sendRegisterWrite(connection, address: 0x3a, value: 0x04);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x0000, length: 1);
        try await Self.sendClockWrite(connection, index: 0x0010, value: 0x0d);
        try await Self.sendClockWrite(connection, index: 0x0013, value: 0x0d);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
        try await delay(configuration.cisLampWarmupNanoseconds);
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
        try await delay(configuration.scanControllerSettleNanoseconds);
        try await Self.sendClockWrite(
            connection,
            index: 0x0010,
            value: configuration.samplingClockValue
        );
        try await Self.sendClockWrite(
            connection,
            index: 0x0013,
            value: configuration.samplingClockValue
        );
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: configuration.scanRegisterBlockHexadecimalStrings
        );

        let analogFrontEndValues: [UInt8] = [
            0x78,
            0x80,
            configuration.analogFrontEndGain,
            configuration.analogFrontEndGain,
            configuration.analogFrontEndGain,
            0x80,
            0x80,
            0x80,
        ];
        for (channel, value) in analogFrontEndValues.enumerated() {
            try await Self.sendAnalogFrontEndWrite(
                connection,
                channel: UInt8(channel),
                address: 0,
                value: value
            );
        }

        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
        try await delay(configuration.analogFrontEndSettleNanoseconds);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x0122, length: 2);
        try await Self.sendCorrectionRegisters(connection);

        try await Self.sendWrite(
            connection,
            value: 0x008b,
            index: 0x000b,
            payload: Self.littleEndianData(configuration.calibrationFlashAddress)
        );
        var flashData = Data();
        flashData.reserveCapacity(configuration.calibrationFlashLength);
        for _ in 0..<configuration.flashReadCount {
            flashData.append(
                try await Self.sendRead(
                    connection,
                    value: 0x008a,
                    index: 0x000f,
                    length: 64
                )
            );
        }

        let calibrationHeader = try PlustekEPhotoZ300M21Calibration.parseHeader(
            from: flashData,
            configuration: configuration
        );
        let packedCalibration = try PlustekEPhotoZ300M21Calibration.pack(
            flashData,
            configuration: configuration
        );
        for channelIndex in 0..<3 {
            try await Self.sendAnalogFrontEndWrite(
                connection,
                channel: UInt8(channelIndex + 5),
                address: 1,
                value: UInt8(truncatingIfNeeded: calibrationHeader.channelOffsets[channelIndex])
            );
            try await Self.sendAnalogFrontEndWrite(
                connection,
                channel: UInt8(channelIndex + 2),
                address: 0,
                value: UInt8(truncatingIfNeeded: calibrationHeader.channelGains[channelIndex])
            );
        }
        try await Self.upload(
            packedCalibration,
            to: Self.calibrationMemoryAddress,
            connection: connection
        );
        try await Self.sendCorrectionRegisters(connection);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));

        let timingTable = PlustekEPhotoZ300M21StaticProfile.timingTable(
            for: configuration.resolution
        );
        for memoryAddress in Self.timingMemoryAddresses {
            try await Self.upload(
                timingTable,
                to: memoryAddress,
                connection: connection
            );
        }
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol - Wait for Document.
    ///
    /// Preserves the vendor lifecycle in which the scanner reaches its empty
    /// ready state before a photo enters the feeder.
    ///
    /// - Parameters:
    ///   - connection: Initialized scanner connection.
    ///   - pollLimit: Maximum document-sensor reads before reporting no photo.
    ///   - delay: Injectable delay used between sensor reads.
    /// - Throws: A document sensor, cancellation, timeout, or USB error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func waitForDocument(
        on connection: any PlustekEPhotoZ300USBConnection,
        pollLimit: Int = 2_400,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws {
        let boundedPollLimit = min(
            max(pollLimit, 1),
            Self.maximumDocumentPollLimit
        );
        for attemptIndex in 0..<boundedPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendDocumentRead(connection);
            if try Self.documentIsPresent(response) {
                return;
            }
            if attemptIndex + 1 < boundedPollLimit {
                try await delay(Self.documentPollNanoseconds);
            }
        }

        throw PlustekEPhotoZ300M21ProtocolError.documentMissing;
    }

    private static func activateScan(
        on connection: any PlustekEPhotoZ300USBConnection,
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) async throws {
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: configuration.activationRegisterBlockHexadecimalStrings
        );
        let gammaRamp = PlustekEPhotoZ300M21StaticProfile.linearGammaRamp();
        for memoryAddress in Self.gammaMemoryAddresses {
            try await Self.upload(
                gammaRamp,
                to: memoryAddress,
                connection: connection
            );
        }

        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x7d22, length: 2);
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x7e22, length: 2);
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x7f22, length: 2);
        try await Self.sendRegisterWrite(connection, address: 0x01, value: 0x23);
        try await Self.sendRegisterWrite(connection, address: 0x0f, value: 0x01);

        var didStart = false;
        for _ in 0..<Self.scanStartPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendDocumentRead(connection);
            if response.count == 2,
               response[0] == 0xa5 {
                didStart = true;
                break;
            }
            await Task.yield();
        }
        guard didStart else {
            throw PlustekEPhotoZ300M21ProtocolError.scanStartTimedOut;
        }

        _ = try await Self.sendRead(connection, value: 0x018e, index: 0x0222, length: 2);
        _ = try await Self.sendRead(connection, value: 0x018e, index: 0x0322, length: 2);
        _ = try await Self.sendRead(connection, value: 0x018e, index: 0x0422, length: 2);
        _ = try await Self.sendRead(connection, value: 0x018e, index: 0x0522, length: 2);
    }

    private static func acquireScan(
        on connection: any PlustekEPhotoZ300USBConnection,
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) async throws -> PlustekEPhotoZ300RawScan {
        var stream = PlustekEPhotoZ300M21ScanStream(configuration: configuration);
        while stream.lineCount < configuration.maximumLineCount {
            try Task.checkCancellation();
            try await Self.prepareBulkRead(
                connection,
                address: Self.controllerMemoryAddress,
                length: configuration.bulkReadLength
            );
            let imageBlock = try await connection.readBulk(
                endpointAddress: Self.bulkInputEndpoint,
                length: configuration.bulkReadLength,
                timeoutSeconds: Self.bulkTimeoutSeconds
            );
            _ = try await Self.sendRead(
                connection,
                value: 0x018e,
                index: 0x0022,
                length: 2
            );
            let scanStatus = try await Self.sendRead(
                connection,
                value: 0x018e,
                index: 0x0022,
                length: 2
            );
            if try stream.append(block: imageBlock, status: scanStatus) {
                return try stream.rawScan();
            }
        }

        throw PlustekEPhotoZ300M21ScanStreamError.maximumLineCountExceeded;
    }

    private static func stopScan(
        on connection: any PlustekEPhotoZ300USBConnection,
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) async throws {
        try await Self.prepareBulkRead(
            connection,
            address: Self.controllerMemoryAddress,
            length: configuration.bytesPerLine
        );
        let finalLine = try await connection.readBulk(
            endpointAddress: Self.bulkInputEndpoint,
            length: configuration.bytesPerLine,
            timeoutSeconds: Self.bulkTimeoutSeconds
        );
        guard finalLine.count == configuration.bytesPerLine else {
            throw PlustekEPhotoZ300M21ScanStreamError.invalidBlockLength(
                expected: configuration.bytesPerLine,
                actual: finalLine.count
            );
        }

        try await Self.sendRegisterWrite(connection, address: 0x01, value: 0x22);
        try await Self.sendWrite(
            connection,
            value: 0x008d,
            index: 0,
            payload: Data([0x00])
        );
        try await Self.waitForControllerTransfer(connection);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x00);
        try await Self.sendRegisterWrite(connection, address: 0x01, value: 0x22);
        try await Self.sendRegisterWrite(connection, address: 0x3a, value: 0x00);
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x0622, length: 2);
        try await Self.sendRegisterWrite(connection, address: 0x02, value: 0x50);
        _ = try await Self.sendRead(connection, value: 0x008e, index: 0x3122, length: 2);
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        _ = try Self.documentIsPresent(try await Self.sendDocumentRead(connection));
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x00);
    }

    private static func upload(
        _ data: Data,
        to address: UInt32,
        connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        let descriptor = Self.transferDescriptor(
            address: address,
            length: UInt32(data.count)
        );
        try await Self.sendWrite(
            connection,
            value: Self.memoryTransferValue,
            index: Self.memoryWriteIndex,
            payload: descriptor
        );
        try await connection.writeBulk(
            endpointAddress: Self.bulkOutputEndpoint,
            data: data,
            timeoutSeconds: Self.bulkTimeoutSeconds
        );
        try await Self.waitForControllerTransfer(connection);
    }

    private static func prepareBulkRead(
        _ connection: any PlustekEPhotoZ300USBConnection,
        address: UInt32,
        length: Int
    ) async throws {
        try await Self.sendWrite(
            connection,
            value: Self.memoryTransferValue,
            index: Self.memoryReadIndex,
            payload: Self.transferDescriptor(
                address: address,
                length: UInt32(length)
            )
        );
    }

    private static func waitForControllerTransfer(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        for _ in 0..<Self.controllerPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendRead(
                connection,
                value: 0x008e,
                index: 0x0018,
                length: 1
            );
            if response == Data([0x02]) {
                return;
            }
            await Task.yield();
        }

        throw PlustekEPhotoZ300M21ProtocolError.controllerTransferTimedOut;
    }

    private static func sendCorrectionRegisters(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: PlustekEPhotoZ300M21StaticProfile
                .correctionRegisterBlockHexadecimalStrings
        );
    }

    private static func sendRegisterBlocks(
        _ connection: any PlustekEPhotoZ300USBConnection,
        hexadecimalStrings: [String]
    ) async throws {
        let transfers = try Self.registerBlockTransfers(hexadecimalStrings);
        for transfer in transfers {
            _ = try await connection.sendControlTransfer(transfer);
        }
    }

    private static func sendRegisterWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        address: UInt8,
        value: UInt8
    ) async throws {
        _ = try await connection.sendControlTransfer(
            try Self.registerWrite(address: address, value: value)
        );
    }

    private static func sendAnalogFrontEndWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        channel: UInt8,
        address: UInt8,
        value: UInt8
    ) async throws {
        let payload = Data([0x51, channel, 0x5d, address, 0x5e, value]);
        _ = try await connection.sendControlTransfer(
            try Self.controlWrite(
                value: Self.registerWriteValue,
                index: 0,
                payload: payload
            )
        );
    }

    private static func sendClockWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        index: UInt16,
        value: UInt8
    ) async throws {
        try await Self.sendWrite(
            connection,
            value: 0x008c,
            index: index,
            payload: Data([value])
        );
    }

    private static func sendDocumentRead(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws -> Data {
        return try await connection.sendControlTransfer(
            try Self.documentSensorRead()
        );
    }

    private static func sendRead(
        _ connection: any PlustekEPhotoZ300USBConnection,
        value: UInt16,
        index: UInt16,
        length: Int
    ) async throws -> Data {
        return try await connection.sendControlTransfer(
            try Self.controlRead(value: value, index: index, length: length)
        );
    }

    private static func sendWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        value: UInt16,
        index: UInt16,
        payload: Data
    ) async throws {
        _ = try await connection.sendControlTransfer(
            try Self.controlWrite(value: value, index: index, payload: payload)
        );
    }

    private static func documentIsPresent(
        _ response: Data
    ) throws -> Bool {
        guard response.count == 2,
              response[1] == 0x55 else {
            throw PlustekEPhotoZ300M21ProtocolError.invalidDocumentResponse;
        }

        return response[0] & 0x08 == 0;
    }

    private static func clockAndControllerSetupTransfers() throws -> [PlustekEPhotoZ300USBControlTransfer] {
        return [
            try Self.controlWrite(value: 0x008c, index: 0x0010, payload: Data([0x0d])),
            try Self.controlWrite(value: 0x008c, index: 0x0013, payload: Data([0x0d])),
            try Self.registerWrite(address: 0x0b, value: 0x64),
            try Self.registerWrite(address: 0x13, value: 0x0f),
            try Self.registerWrite(address: 0x0b, value: 0x6c),
            try Self.controlWrite(value: 0x008b, index: 0x0007, payload: Data([0x01])),
            try Self.controlWrite(
                value: 0x008b,
                index: 0x0009,
                payload: Self.littleEndianData(UInt32(0))
            ),
            try Self.controlRead(value: 0x008a, index: 0x0010, length: 3),
        ];
    }

    private static func defaultAnalogFrontEndTransfers() throws -> [PlustekEPhotoZ300USBControlTransfer] {
        let values: [UInt8] = [0x68, 0x80, 0, 0, 0, 0, 0, 0];
        return try values.enumerated().map { channel, value in
            try Self.controlWrite(
                value: Self.registerWriteValue,
                index: 0,
                payload: Data([0x51, UInt8(channel), 0x5d, 0x00, 0x5e, value])
            )
        };
    }

    private static func registerBlockTransfers(
        _ hexadecimalStrings: [String]
    ) throws -> [PlustekEPhotoZ300USBControlTransfer] {
        return try hexadecimalStrings.map { hexadecimalString in
            try Self.controlWrite(
                value: Self.registerWriteValue,
                index: 0,
                payload: Self.data(from: hexadecimalString)
            )
        };
    }

    private static func registerWrite(
        address: UInt8,
        value: UInt8
    ) throws -> PlustekEPhotoZ300USBControlTransfer {
        return try Self.controlWrite(
            value: Self.registerWriteValue,
            index: 0,
            payload: Data([address, value])
        );
    }

    private static func documentSensorRead() throws -> PlustekEPhotoZ300USBControlTransfer {
        return try Self.controlRead(value: 0x018e, index: 0x0122, length: 2);
    }

    private static func controlRead(
        value: UInt16,
        index: UInt16,
        length: Int
    ) throws -> PlustekEPhotoZ300USBControlTransfer {
        return try PlustekEPhotoZ300USBControlTransfer(
            direction: .deviceToHost,
            request: Self.vendorRequest,
            value: value,
            index: index,
            expectedResponseLength: length,
            timeoutSeconds: Self.controlTimeoutSeconds
        );
    }

    private static func controlWrite(
        value: UInt16,
        index: UInt16,
        payload: Data
    ) throws -> PlustekEPhotoZ300USBControlTransfer {
        return try PlustekEPhotoZ300USBControlTransfer(
            direction: .hostToDevice,
            request: Self.vendorRequest,
            value: value,
            index: index,
            payload: payload,
            timeoutSeconds: Self.controlTimeoutSeconds
        );
    }

    private static func data(
        from hexadecimalString: String
    ) throws -> Data {
        guard hexadecimalString.count.isMultiple(of: 2) else {
            throw PlustekEPhotoZ300M21ProtocolError.invalidProfileData;
        }

        var data = Data();
        data.reserveCapacity(hexadecimalString.count / 2);
        var index = hexadecimalString.startIndex;
        while index < hexadecimalString.endIndex {
            let end = hexadecimalString.index(index, offsetBy: 2);
            let byteString = String(hexadecimalString[index..<end]);
            guard let byte = UInt8(byteString, radix: 16) else {
                throw PlustekEPhotoZ300M21ProtocolError.invalidProfileData;
            }
            data.append(byte);
            index = end;
        }

        return data;
    }

    private static func littleEndianData(
        _ value: UInt32
    ) -> Data {
        return Data([
            UInt8(truncatingIfNeeded: value),
            UInt8(truncatingIfNeeded: value >> 8),
            UInt8(truncatingIfNeeded: value >> 16),
            UInt8(truncatingIfNeeded: value >> 24),
        ]);
    }

    private static func message(
        for error: Error
    ) -> String {
        if let localizedError = error as? LocalizedError,
           let errorDescription = localizedError.errorDescription {
            return errorDescription;
        }

        return error.localizedDescription;
    }
}
