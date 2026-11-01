import CryptoKit;
import Dispatch;
import Foundation;

///
/// Plustek ePhoto Z300 M21 Calibration Build Input.
///
/// Carries ephemeral sensor references to the portable calibration engine.
/// Callers must not persist or log these scanner-specific measurements.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationBuildInput: Sendable {
    internal let resolution: PlustekEPhotoZ300ScanResolution;
    internal let opticalBlackLowerReference: Data;
    internal let opticalBlackUpperReference: Data;
    internal let whiteReference: Data;
    internal let darkReferences: Data;
}

///
/// Plustek ePhoto Z300 M21 Calibration Build Artifact.
///
/// Adapts the portable engine result to the native USB lifecycle while keeping
/// flash persistence outside this read-only qualification path.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationBuildArtifact: Sendable {
    internal let channelOffsets: [UInt16];
    internal let channelGains: [UInt16];
    internal let flashAddress: UInt32;
    internal let flashCapacity: UInt32;
    internal let flashSectorCount: UInt32;
    internal let tableData: Data;
    internal let packedUpload: Data;
}

///
/// Plustek ePhoto Z300 M21 Calibration Engine.
///
/// Separates deterministic calibration math from macOS USB access. The Rust
/// engine implements this boundary for physical qualification.
///
/// - Since: 1.0.0
///
internal protocol PlustekEPhotoZ300M21CalibrationEngine: Sendable {
    func opticalBlackOffsets(
        lowerReference: Data,
        upperReference: Data,
        darkTargetPasses: UInt8
    ) throws -> [UInt16];
    func whiteGains(reference: Data) throws -> [UInt16];
    func build(
        input: PlustekEPhotoZ300M21CalibrationBuildInput
    ) throws -> PlustekEPhotoZ300M21CalibrationBuildArtifact;
}

///
/// Plustek ePhoto Z300 M21 Validation Quiescence Observer.
///
/// Receives structural stop-boundary diagnostics before the following USB
/// phase begins. The observer has no access to the scanner connection.
///
/// - Since: 1.0.0
///
internal typealias PlustekEPhotoZ300M21ValidationQuiescenceObserver = @Sendable (
    PlustekEPhotoZ300M21ValidationQuiescenceReport
) async -> Void;

///
/// Plustek ePhoto Z300 M21 Calibration Resolution Report.
///
/// Exposes only structural measurements and one-way hashes so qualification
/// output cannot reconstruct a scanner table or calibration-sheet image.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationResolutionReport: Equatable, Sendable {
    internal let resolutionDotsPerInch: Int;
    internal let opticalBlackReferenceLength: Int;
    internal let whiteReferenceLength: Int;
    internal let darkReferenceLength: Int;
    internal let validationReferenceLength: Int;
    internal let channelOffsets: [UInt16];
    internal let channelGains: [UInt16];
    internal let flashAddress: UInt32;
    internal let flashCapacity: UInt32;
    internal let flashSectorCount: UInt32;
    internal let tableLength: Int;
    internal let packedUploadLength: Int;
    internal let tableSHA256: String;
    internal let packedUploadSHA256: String;
    internal let validationReferenceSHA256: String;
}

///
/// Plustek ePhoto Z300 M21 Validation Quiescence Phase.
///
/// Names the four installed-driver waits between one validation acquisition
/// and the following calibration phase.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21ValidationQuiescencePhase: String, Equatable, Sendable {
    case whiteShadingData;
    case whiteShadingMotor;
    case adfShadingMotor;
    case adfShadingData;
}

///
/// Plustek ePhoto Z300 M21 Validation Quiescence Phase Report.
///
/// Records controller enable bits and timing without retaining calibration
/// samples or any image data.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21ValidationQuiescencePhaseReport: Equatable, Sendable {
    internal let phase: PlustekEPhotoZ300M21ValidationQuiescencePhase;
    internal let initialEnabled: Bool;
    internal let finalEnabled: Bool;
    internal let pollCount: Int;
    internal let settleApplied: Bool;
    internal let elapsedMilliseconds: UInt64;
}

///
/// Plustek ePhoto Z300 M21 Validation Quiescence Report.
///
/// Captures the complete read-only stop boundary for one resolution so a
/// physical qualification can distinguish validation shutdown from discharge.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21ValidationQuiescenceReport: Equatable, Sendable {
    internal let resolutionDotsPerInch: Int;
    internal let phases: [PlustekEPhotoZ300M21ValidationQuiescencePhaseReport];
    internal let finalDataEnabled: Bool;
    internal let finalMotorEnabled: Bool;
    internal let dataPollCount: Int;
    internal let motorPollCount: Int;
    internal let elapsedMilliseconds: UInt64;
}

///
/// Plustek ePhoto Z300 M21 Calibration Discharge Report.
///
/// Records only document-sensor state transitions around the final feeder
/// phase. It contains no calibration samples or image data.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationDischargeReport: Equatable, Sendable {
    internal let movementStatusTransitions: [UInt8];
    internal let movementPollCount: Int;
    internal let movementElapsedMilliseconds: UInt64;
    internal let settledStatus: UInt8;
}

///
/// Plustek ePhoto Z300 M21 Calibration Dry Run Report.
///
/// Collects both verified resolution summaries after one non-persistent M21U
/// calibration qualification session.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationDryRunReport: Equatable, Sendable {
    internal let resolutions: [PlustekEPhotoZ300M21CalibrationResolutionReport];
    internal let validationQuiescence: [
        PlustekEPhotoZ300M21ValidationQuiescenceReport
    ];
    internal let discharge: PlustekEPhotoZ300M21CalibrationDischargeReport;
}

///
/// Plustek ePhoto Z300 M21 Calibration Protocol Error.
///
/// Reports lifecycle and safety failures without exposing acquired reference
/// bytes or device-specific correction values.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21CalibrationProtocolError: LocalizedError, Equatable, Sendable {
    case invalidProfileData;
    case calibrationSheetMissing;
    case calibrationCoverOpen;
    case invalidStatusResponse;
    case acquisitionStartTimedOut(expectedStatus: UInt8, lastStatus: UInt8);
    case acquisitionStopTimedOut;
    case validationQuiescenceTimedOut(
        resolutionDotsPerInch: Int,
        dataEnabled: Bool,
        motorEnabled: Bool,
        dataPollCount: Int,
        motorPollCount: Int,
        elapsedMilliseconds: UInt64
    );
    case calibrationSheetDischargeTimedOut(
        statusTransitions: [UInt8],
        pollCount: Int,
        elapsedMilliseconds: UInt64
    );
    case manualCalibrationSheetRecoveryRequired(lastStatus: UInt8);
    case controllerTransferTimedOut;
    case invalidEngineResult;
    case persistentStorageCommandRejected;

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Error - Error Description.
    ///
    /// Supplies stable diagnostics for qualification tooling and tests.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .invalidProfileData: do {
                return "The Plustek ePhoto Z300 M21U calibration profile is invalid.";
            }

            case .calibrationSheetMissing: do {
                return "Insert the original Plustek ePhoto Z300 calibration sheet.";
            }

            case .calibrationCoverOpen: do {
                return "Close the Plustek ePhoto Z300 maintenance cover before calibrating.";
            }

            case .invalidStatusResponse: do {
                return "The Plustek ePhoto Z300 returned an invalid calibration status.";
            }

            case let .acquisitionStartTimedOut(expectedStatus, lastStatus): do {
                return String(
                    format: "The Plustek ePhoto Z300 did not begin calibration acquisition (expected %02X, last %02X).",
                    expectedStatus,
                    lastStatus
                );
            }

            case .acquisitionStopTimedOut: do {
                return "The Plustek ePhoto Z300 did not finish a calibration reference.";
            }

            case let .validationQuiescenceTimedOut(
                resolutionDotsPerInch,
                dataEnabled,
                motorEnabled,
                dataPollCount,
                motorPollCount,
                elapsedMilliseconds
            ): do {
                return String(
                    format: "The Plustek ePhoto Z300 %d DPI validation stage did not stop before sheet discharge (data %@, motor %@, %d data reads, %d motor reads, %llu ms).",
                    resolutionDotsPerInch,
                    dataEnabled ? "active" : "stopped",
                    motorEnabled ? "active" : "stopped",
                    dataPollCount,
                    motorPollCount,
                    elapsedMilliseconds
                );
            }

            case let .calibrationSheetDischargeTimedOut(
                statusTransitions,
                pollCount,
                elapsedMilliseconds
            ): do {
                let statusDescription = statusTransitions.map { status in
                    String(format: "%02X", status)
                }.joined(separator: " -> ");
                return String(
                    format: "The Plustek ePhoto Z300 did not discharge the calibration sheet (states %@, %d reads, %llu ms).",
                    statusDescription,
                    pollCount,
                    elapsedMilliseconds
                );
            }

            case let .manualCalibrationSheetRecoveryRequired(lastStatus): do {
                return String(
                    format: "The Plustek ePhoto Z300 cannot locate the retained calibration sheet safely (status %02X). Power off and disconnect the scanner, then use its maintenance cover.",
                    lastStatus
                );
            }

            case .controllerTransferTimedOut: do {
                return "The Plustek ePhoto Z300 controller did not finish its calibration transfer.";
            }

            case .invalidEngineResult: do {
                return "The Ivrato calibration engine returned an invalid M21U result.";
            }

            case .persistentStorageCommandRejected: do {
                return "The read-only calibration session rejected a persistent storage command.";
            }
        }
    }
}

///
/// Plustek ePhoto Z300 M21 Calibration Protocol.
///
/// Acquires the same volatile references used by the tested M21U calibration
/// lifecycle and stops before any flash erase or write command.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21CalibrationProtocol {
    private static let vendorRequest: UInt8 = 0xa0;
    private static let registerWriteValue: UInt16 = 0x0083;
    private static let memoryTransferValue: UInt16 = 0x0082;
    private static let memoryReadIndex: UInt16 = 0;
    private static let memoryWriteIndex: UInt16 = 1;
    private static let bulkInputEndpoint: UInt8 = 0x81;
    private static let bulkOutputEndpoint: UInt8 = 0x02;
    private static let controllerMemoryAddress: UInt32 = 0x1000_0000;
    private static let calibrationMemoryAddress: UInt32 = 0x1001_4000;
    private static let sheetTimingMemoryAddresses: [UInt32] = [
        0x1000_c000,
        0x1001_0000,
    ];
    private static let validationTimingMemoryAddresses: [UInt32] = [
        0x1000_0000,
        0x1000_4000,
        0x1000_8000,
    ];
    private static let controlTimeoutSeconds: TimeInterval = 2;
    private static let bulkTimeoutSeconds: TimeInterval = 10;
    private static let controllerPollLimit: Int = 128;
    private static let acquisitionPollLimit: Int = 1_024;
    private static let calibrationSheetPollLimit: Int = 12_000;
    private static let sheetLoadingPollLimit: Int = 12_000;
    private static let whiteShadingDataPollLimit: Int = 1_000;
    private static let whiteShadingMotorPollLimit: Int = 200;
    private static let adfShadingMotorPollLimit: Int = 1_500;
    private static let adfShadingDataPollLimit: Int = 50_000;
    private static let dischargePollLimit: Int = 10_000;
    private static let calibrationSheetPollNanoseconds: UInt64 = 25_000_000;
    private static let calibrationSheetSettleNanoseconds: UInt64 = 200_000_000;
    private static let sheetLoadingPollNanoseconds: UInt64 = 5_000_000;
    private static let validationPollNanoseconds: UInt64 = 1_000_000;
    private static let validationSettleNanoseconds: UInt64 = 10_000_000;
    private static let dischargePollNanoseconds: UInt64 = 1_000_000;
    private static let lampSettleNanoseconds: UInt64 = 10_000_000;
    private static let darkSettleNanoseconds: UInt64 = 300_000_000;

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol - Dry Run.
    ///
    /// Acquires, derives, and validates both calibration modes through a
    /// connection that rejects the complete flash command family.
    ///
    /// - Parameters:
    ///   - connection: Initialized scanner connection.
    ///   - engine: Portable deterministic calibration engine.
    ///   - awaitStartAuthorization: Explicit user confirmation after detection.
    ///   - onValidationQuiescence: Read-only pre-movement diagnostic observer.
    ///   - delay: Injectable lifecycle delay.
    /// - Returns: Structural qualification report.
    /// - Throws: A USB, engine, profile, timeout, or safety error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func dryRun(
        on connection: any PlustekEPhotoZ300USBConnection,
        engine: any PlustekEPhotoZ300M21CalibrationEngine,
        awaitStartAuthorization: DeviceCalibrationStartAuthorization,
        onValidationQuiescence: PlustekEPhotoZ300M21ValidationQuiescenceObserver = { _ in },
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws -> PlustekEPhotoZ300M21CalibrationDryRunReport {
        let readOnlyConnection = PlustekEPhotoZ300M21ReadOnlyCalibrationConnection(
            base: connection
        );
        try await Self.waitForCalibrationSheet(
            on: readOnlyConnection,
            delay: delay
        );
        try await awaitStartAuthorization();
        try await Self.waitForCalibrationSheet(
            on: readOnlyConnection,
            pollLimit: 1,
            delay: delay
        );
        try await Self.loadCalibrationSheet(
            on: readOnlyConnection,
            delay: delay
        );

        let resolutionOrder: [PlustekEPhotoZ300ScanResolution] = [
            .dotsPerInch300,
            .dotsPerInch600,
        ];
        var reports: [PlustekEPhotoZ300M21CalibrationResolutionReport] = [];
        var validationQuiescence: [
            PlustekEPhotoZ300M21ValidationQuiescenceReport
        ] = [];
        for resolution in resolutionOrder {
            let result = try await Self.qualify(
                resolution: resolution,
                on: readOnlyConnection,
                engine: engine,
                delay: delay
            );
            reports.append(result.report);
            let quiescence = try await Self.synchronizeCalibrationArtifact(
                artifact: result.artifact,
                resolution: resolution,
                on: readOnlyConnection,
                delay: delay
            );
            validationQuiescence.append(quiescence);
            await onValidationQuiescence(quiescence);
        }

        let discharge = try await Self.dischargeCalibrationSheet(
            on: readOnlyConnection,
            delay: delay
        );

        return PlustekEPhotoZ300M21CalibrationDryRunReport(
            resolutions: reports,
            validationQuiescence: validationQuiescence,
            discharge: discharge
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol - Recover Calibration Sheet.
    ///
    /// Runs only the observed volatile feeder and park sequence. This recovers
    /// a sheet retained by an interrupted calibration without touching flash.
    ///
    /// - Parameters:
    ///   - connection: Initialized scanner connection.
    ///   - delay: Injectable feeder polling delay.
    /// - Throws: A USB, profile, timeout, or safety error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func recoverCalibrationSheet(
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws -> PlustekEPhotoZ300M21CalibrationDischargeReport {
        let readOnlyConnection = PlustekEPhotoZ300M21ReadOnlyCalibrationConnection(
            base: connection
        );
        let currentStatus = try Self.statusByte(
            try await Self.sendDocumentRead(readOnlyConnection)
        );
        guard currentStatus != 0xf8 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError
                .manualCalibrationSheetRecoveryRequired(
                    lastStatus: currentStatus
                );
        }
        return try await Self.dischargeCalibrationSheet(
            on: readOnlyConnection,
            delay: delay
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol - Wait for Calibration Sheet.
    ///
    /// Polls the document sensor without programming or starting the feeder.
    /// This preserves the tested CCD sheetfed driver's document-present entry
    /// condition before its 4,000-unit calibration load operation.
    ///
    /// - Parameters:
    ///   - connection: Initialized scanner connection.
    ///   - pollLimit: Maximum entry-state attempts before reporting no sheet.
    ///   - delay: Injectable delay used between attempts and for stabilization.
    /// - Throws: A sensor, cancellation, timeout, or USB error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func waitForCalibrationSheet(
        on connection: any PlustekEPhotoZ300USBConnection,
        pollLimit: Int = Self.calibrationSheetPollLimit,
        delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            try await Task.sleep(nanoseconds: nanoseconds);
        }
    ) async throws {
        let boundedPollLimit = min(
            max(pollLimit, 1),
            Self.calibrationSheetPollLimit
        );
        for attemptIndex in 0..<boundedPollLimit {
            try Task.checkCancellation();
            let firstDocumentStatus = try Self.statusByte(
                try await Self.sendDocumentRead(connection)
            );
            if firstDocumentStatus & 0x08 == 0 {
                try await delay(Self.calibrationSheetSettleNanoseconds);
                let secondDocumentStatus = try Self.statusByte(
                    try await Self.sendDocumentRead(connection)
                );
                if secondDocumentStatus & 0x08 == 0 {
                    return;
                }
            }
            if attemptIndex + 1 < boundedPollLimit {
                try await delay(Self.calibrationSheetPollNanoseconds);
            }
        }

        throw PlustekEPhotoZ300M21CalibrationProtocolError.calibrationSheetMissing;
    }

    private static func requireClosedCalibrationCover(
        on connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        let coverStatus = try Self.statusByte(
            try await Self.sendCoverSensorRead(connection)
        );
        guard coverStatus & 0x80 != 0 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.calibrationCoverOpen;
        }
    }

    private static func loadCalibrationSheet(
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws {
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: PlustekEPhotoZ300M21CalibrationStaticProfile
                .sheetSetupRegisterBlockHexadecimalStrings
        );
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: PlustekEPhotoZ300M21CalibrationStaticProfile
                .sheetFeedRegisterBlockHexadecimalStrings
        );

        let timingTable = PlustekEPhotoZ300M21CalibrationStaticProfile
            .sheetLoadingTimingTable();
        guard timingTable.count == 512 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }
        for memoryAddress in Self.sheetTimingMemoryAddresses {
            try await Self.upload(
                timingTable,
                to: memoryAddress,
                connection: connection
            );
        }
        try await Self.sendRegisterWrite(connection, address: 0x0f, value: 0x01);

        for attemptIndex in 0..<Self.sheetLoadingPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendDocumentRead(connection);
            if try Self.statusByte(response) == 0xf0 {
                return;
            }
            if attemptIndex + 1 < Self.sheetLoadingPollLimit {
                try await delay(Self.sheetLoadingPollNanoseconds);
            }
        }

        throw PlustekEPhotoZ300M21CalibrationProtocolError.calibrationSheetMissing;
    }

    private static func qualify(
        resolution: PlustekEPhotoZ300ScanResolution,
        on connection: any PlustekEPhotoZ300USBConnection,
        engine: any PlustekEPhotoZ300M21CalibrationEngine,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws -> (
        report: PlustekEPhotoZ300M21CalibrationResolutionReport,
        artifact: PlustekEPhotoZ300M21CalibrationBuildArtifact
    ) {
        let profile = PlustekEPhotoZ300M21CalibrationResolutionProfile.configuration(
            for: resolution
        );
        try await Self.prepareResolution(
            profile,
            on: connection,
            delay: delay
        );

        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.preliminaryRegisterBlockHexadecimalStrings
        );
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 2...4,
            address: 0,
            values: [0, 0, 0]
        );
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 0,
            values: [0x80, 0x80, 0x80]
        );
        try await Self.sendRegisterValues(
            connection,
            address: 0x0d,
            values: [0x05, 0x05, 0x07]
        );
        let preliminaryLowerReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xb5,
            totalLength: 3_072,
            chunkLength: 3_072,
            stopRegisterValue: 0x02,
            waitForStop: true
        );

        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 0,
            values: [0xff, 0xff, 0xff]
        );
        try await Self.sendRegisterValues(
            connection,
            address: 0x0d,
            values: [0x07, 0x07, 0x07]
        );
        let preliminaryUpperReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xb5,
            totalLength: 3_072,
            chunkLength: 3_072,
            stopRegisterValue: 0x02,
            waitForStop: true
        );
        let preliminaryOffsets = try engine.opticalBlackOffsets(
            lowerReference: preliminaryLowerReference,
            upperReference: preliminaryUpperReference,
            darkTargetPasses: 0
        );
        try Self.validateChannelValues(preliminaryOffsets);
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 1,
            values: preliminaryOffsets
        );
        _ = try await Self.sendDocumentRead(connection);
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendCorrectionRegisters(connection);

        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.whiteRegisterBlockHexadecimalStrings
        );
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 2...4,
            address: 0,
            values: [0, 0, 0]
        );
        try await Self.sendRegisterValues(
            connection,
            address: 0x0d,
            values: [0x07, 0x07]
        );
        let whiteReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xb5,
            totalLength: profile.whiteReferenceLength,
            chunkLength: profile.whiteReferenceLength,
            stopRegisterValue: 0x02,
            waitForStop: true
        );
        let channelGains = try engine.whiteGains(reference: whiteReference);
        try Self.validateChannelValues(channelGains);
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 2...4,
            address: 0,
            values: channelGains
        );
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.opticalBlackRegisterBlockHexadecimalStrings
        );

        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 0,
            values: [0x80, 0x80, 0x80]
        );
        try await Self.sendRegisterValues(
            connection,
            address: 0x0d,
            values: [0x07, 0x07, 0x07]
        );
        let opticalBlackLowerReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xb5,
            totalLength: 3_072,
            chunkLength: 3_072,
            stopRegisterValue: 0x02,
            waitForStop: true
        );

        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 0,
            values: [0xff, 0xff, 0xff]
        );
        try await Self.sendRegisterValues(
            connection,
            address: 0x0d,
            values: [0x07, 0x07, 0x07]
        );
        let opticalBlackUpperReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xb5,
            totalLength: 3_072,
            chunkLength: 3_072,
            stopRegisterValue: 0x02,
            waitForStop: true
        );

        let zeroOffsets = try engine.opticalBlackOffsets(
            lowerReference: opticalBlackLowerReference,
            upperReference: opticalBlackUpperReference,
            darkTargetPasses: 0
        );
        try Self.validateChannelValues(zeroOffsets);
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 1,
            values: zeroOffsets
        );
        _ = try await Self.sendDocumentRead(connection);
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x00);
        try await delay(Self.darkSettleNanoseconds);
        try await Self.sendCorrectionRegisters(connection);
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.darkRegisterBlockHexadecimalStrings
        );
        let firstDarkOffsets = try engine.opticalBlackOffsets(
            lowerReference: opticalBlackLowerReference,
            upperReference: opticalBlackUpperReference,
            darkTargetPasses: 1
        );
        try Self.validateChannelValues(firstDarkOffsets);
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 1,
            values: firstDarkOffsets
        );
        let darkReferenceLength = profile.darkLineLength * 16;
        let darkReferences = try await Self.captureReference(
            on: connection,
            startStatus: 0xa1,
            totalLength: darkReferenceLength,
            chunkLength: profile.darkLineLength,
            stopRegisterValue: 0x02,
            waitForStop: true
        );

        let buildInput = PlustekEPhotoZ300M21CalibrationBuildInput(
            resolution: resolution,
            opticalBlackLowerReference: opticalBlackLowerReference,
            opticalBlackUpperReference: opticalBlackUpperReference,
            whiteReference: whiteReference,
            darkReferences: darkReferences
        );
        let artifact = try engine.build(input: buildInput);
        try Self.validate(
            artifact,
            profile: profile,
            channelGains: channelGains
        );

        try await Self.upload(
            artifact.packedUpload,
            to: Self.calibrationMemoryAddress,
            connection: connection
        );
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 5...7,
            address: 1,
            values: artifact.channelOffsets
        );
        _ = try await Self.sendDocumentRead(connection);
        try await delay(Self.lampSettleNanoseconds);
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendCorrectionRegisters(connection);

        let validationTimingTable = profile.validationTimingTable();
        guard validationTimingTable.count == 512 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }
        for memoryAddress in Self.validationTimingMemoryAddresses {
            try await Self.upload(
                validationTimingTable,
                to: memoryAddress,
                connection: connection
            );
        }
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.validationRegisterBlockHexadecimalStrings
        );
        let validationReferenceLength = profile.darkLineLength * 256;
        let validationReference = try await Self.captureReference(
            on: connection,
            startStatus: 0xa5,
            totalLength: validationReferenceLength,
            chunkLength: profile.darkLineLength,
            stopRegisterValue: 0x22,
            waitForStop: false
        );

        let report = PlustekEPhotoZ300M21CalibrationResolutionReport(
            resolutionDotsPerInch: resolution.rawValue,
            opticalBlackReferenceLength: opticalBlackLowerReference.count,
            whiteReferenceLength: whiteReference.count,
            darkReferenceLength: darkReferences.count,
            validationReferenceLength: validationReference.count,
            channelOffsets: artifact.channelOffsets,
            channelGains: artifact.channelGains,
            flashAddress: artifact.flashAddress,
            flashCapacity: artifact.flashCapacity,
            flashSectorCount: artifact.flashSectorCount,
            tableLength: artifact.tableData.count,
            packedUploadLength: artifact.packedUpload.count,
            tableSHA256: Self.sha256(artifact.tableData),
            packedUploadSHA256: Self.sha256(artifact.packedUpload),
            validationReferenceSHA256: Self.sha256(validationReference)
        );
        return (report, artifact);
    }

    private static func prepareResolution(
        _ profile: PlustekEPhotoZ300M21CalibrationResolutionProfile,
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws {
        try await Self.requireClosedCalibrationCover(on: connection);
        try await Self.sendClockWrite(
            connection,
            index: 0x0010,
            value: profile.samplingClockValue
        );
        try await Self.sendClockWrite(
            connection,
            index: 0x0013,
            value: profile.samplingClockValue
        );
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: profile.setupRegisterBlockHexadecimalStrings
        );
        try await Self.sendAnalogFrontEndValues(
            connection,
            channels: 0...7,
            address: 0,
            values: [
                0x78,
                0x80,
                UInt16(profile.analogFrontEndGain),
                UInt16(profile.analogFrontEndGain),
                UInt16(profile.analogFrontEndGain),
                0x80,
                0x80,
                0x80,
            ]
        );
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendRegisterWrite(connection, address: 0x03, value: 0x10);
        try await delay(Self.lampSettleNanoseconds);
        _ = try await Self.sendDocumentRead(connection);
        _ = try await Self.sendDocumentRead(connection);
        try await Self.sendCorrectionRegisters(connection);
    }

    private static func synchronizeCalibrationArtifact(
        artifact: PlustekEPhotoZ300M21CalibrationBuildArtifact,
        resolution: PlustekEPhotoZ300ScanResolution,
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws -> PlustekEPhotoZ300M21ValidationQuiescenceReport {
        let quiescence = try await Self.waitForValidationQuiescence(
            resolution: resolution,
            on: connection,
            delay: delay
        );
        _ = try await Self.sendRead(
            connection,
            value: 0x018e,
            index: 0x0022,
            length: 2
        );
        _ = try await Self.sendDocumentRead(connection);
        try await Self.upload(
            artifact.packedUpload,
            to: Self.calibrationMemoryAddress,
            connection: connection
        );
        _ = try await Self.sendDocumentRead(connection);
        _ = try await Self.sendRead(
            connection,
            value: 0x018e,
            index: 0x0022,
            length: 2
        );
        _ = try await Self.sendDocumentRead(connection);
        return quiescence;
    }

    private static func dischargeCalibrationSheet(
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws -> PlustekEPhotoZ300M21CalibrationDischargeReport {
        try await Self.sendRegisterBlocks(
            connection,
            hexadecimalStrings: PlustekEPhotoZ300M21CalibrationStaticProfile
                .sheetDischargeRegisterBlockHexadecimalStrings
        );

        let timingTable = PlustekEPhotoZ300M21CalibrationStaticProfile
            .sheetDischargeTimingTable();
        guard timingTable.count == 512 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }
        for memoryAddress in Self.sheetTimingMemoryAddresses {
            try await Self.upload(
                timingTable,
                to: memoryAddress,
                connection: connection
            );
        }
        try await Self.sendRegisterWrite(connection, address: 0x0f, value: 0x01);

        let movementStartedAt = DispatchTime.now().uptimeNanoseconds;
        var statusTransitions: [UInt8] = [];
        for attemptIndex in 0..<Self.dischargePollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendDocumentRead(connection);
            let status = try Self.statusByte(response);
            if statusTransitions.last != status {
                statusTransitions.append(status);
            }
            if status & 0x01 == 0 {
                try await Self.applyCalibrationCompletionState(on: connection);
                let settledStatus = try Self.statusByte(
                    try await Self.sendDocumentRead(connection)
                );
                return PlustekEPhotoZ300M21CalibrationDischargeReport(
                    movementStatusTransitions: statusTransitions,
                    movementPollCount: attemptIndex + 1,
                    movementElapsedMilliseconds: Self.elapsedMilliseconds(
                        since: movementStartedAt
                    ),
                    settledStatus: settledStatus
                );
            }
            if attemptIndex + 1 < Self.dischargePollLimit {
                try await delay(Self.dischargePollNanoseconds);
            }
        }

        throw PlustekEPhotoZ300M21CalibrationProtocolError
            .calibrationSheetDischargeTimedOut(
                statusTransitions: statusTransitions,
                pollCount: Self.dischargePollLimit,
                elapsedMilliseconds: Self.elapsedMilliseconds(
                    since: movementStartedAt
                )
            );
    }

    private static func elapsedMilliseconds(since start: UInt64) -> UInt64 {
        let current = DispatchTime.now().uptimeNanoseconds;
        guard current >= start else {
            return 0;
        }
        return (current - start) / 1_000_000;
    }

    private static func waitForValidationQuiescence(
        resolution: PlustekEPhotoZ300ScanResolution,
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws -> PlustekEPhotoZ300M21ValidationQuiescenceReport {
        let startedAt = DispatchTime.now().uptimeNanoseconds;
        let whiteShadingData = try await Self.pollValidationEnableBit(
            .data,
            limit: Self.whiteShadingDataPollLimit,
            on: connection,
            delay: delay
        );
        if whiteShadingData.waited {
            try await delay(Self.validationSettleNanoseconds);
        }

        let whiteShadingMotor = try await Self.pollValidationEnableBit(
            .motor,
            limit: Self.whiteShadingMotorPollLimit,
            on: connection,
            delay: delay
        );
        if whiteShadingMotor.waited {
            try await delay(Self.validationSettleNanoseconds);
        }

        try await delay(Self.validationSettleNanoseconds);
        let adfShadingMotor = try await Self.pollValidationEnableBit(
            .motor,
            limit: Self.adfShadingMotorPollLimit,
            on: connection,
            delay: delay
        );
        if adfShadingMotor.waited {
            try await delay(Self.validationSettleNanoseconds);
        }

        let adfShadingData = try await Self.pollValidationEnableBit(
            .data,
            limit: Self.adfShadingDataPollLimit,
            on: connection,
            delay: delay
        );
        if adfShadingData.waited {
            try await delay(Self.validationSettleNanoseconds);
        }

        let finalState = try await Self.validationState(on: connection);
        let dataPollCount = whiteShadingData.pollCount
            + adfShadingData.pollCount;
        let motorPollCount = whiteShadingMotor.pollCount
            + adfShadingMotor.pollCount;
        let elapsedMilliseconds = Self.elapsedMilliseconds(since: startedAt);
        guard !finalState.dataEnabled,
              !finalState.motorEnabled else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError
                .validationQuiescenceTimedOut(
                    resolutionDotsPerInch: resolution.rawValue,
                    dataEnabled: finalState.dataEnabled,
                    motorEnabled: finalState.motorEnabled,
                    dataPollCount: dataPollCount,
                    motorPollCount: motorPollCount,
                    elapsedMilliseconds: elapsedMilliseconds
                );
        }
        return PlustekEPhotoZ300M21ValidationQuiescenceReport(
            resolutionDotsPerInch: resolution.rawValue,
            phases: [
                Self.validationPhaseReport(
                    .whiteShadingData,
                    result: whiteShadingData
                ),
                Self.validationPhaseReport(
                    .whiteShadingMotor,
                    result: whiteShadingMotor
                ),
                Self.validationPhaseReport(
                    .adfShadingMotor,
                    result: adfShadingMotor
                ),
                Self.validationPhaseReport(
                    .adfShadingData,
                    result: adfShadingData
                ),
            ],
            finalDataEnabled: finalState.dataEnabled,
            finalMotorEnabled: finalState.motorEnabled,
            dataPollCount: dataPollCount,
            motorPollCount: motorPollCount,
            elapsedMilliseconds: elapsedMilliseconds
        );
    }

    private enum ValidationEnableBit {
        case data;
        case motor;
    }

    private struct ValidationPollResult {
        internal let initialEnabled: Bool;
        internal let finalEnabled: Bool;
        internal let pollCount: Int;
        internal let waited: Bool;
        internal let elapsedMilliseconds: UInt64;
    }

    private static func pollValidationEnableBit(
        _ enableBit: ValidationEnableBit,
        limit: Int,
        on connection: any PlustekEPhotoZ300USBConnection,
        delay: PlustekEPhotoZ300M21Delay
    ) async throws -> ValidationPollResult {
        let startedAt = DispatchTime.now().uptimeNanoseconds;
        var enabled = true;
        var initialEnabled: Bool?;
        var pollCount = 0;
        var waited = false;
        for attemptIndex in 0..<limit {
            try Task.checkCancellation();
            enabled = try await Self.validationEnableBitIsEnabled(
                enableBit,
                on: connection
            );
            if initialEnabled == nil {
                initialEnabled = enabled;
            }
            pollCount = attemptIndex + 1;
            if !enabled {
                break;
            }
            if attemptIndex + 1 < limit {
                waited = true;
                try await delay(Self.validationPollNanoseconds);
            }
        }
        guard let initialEnabled else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }
        return ValidationPollResult(
            initialEnabled: initialEnabled,
            finalEnabled: enabled,
            pollCount: pollCount,
            waited: waited,
            elapsedMilliseconds: Self.elapsedMilliseconds(since: startedAt)
        );
    }

    private static func validationPhaseReport(
        _ phase: PlustekEPhotoZ300M21ValidationQuiescencePhase,
        result: ValidationPollResult
    ) -> PlustekEPhotoZ300M21ValidationQuiescencePhaseReport {
        return PlustekEPhotoZ300M21ValidationQuiescencePhaseReport(
            phase: phase,
            initialEnabled: result.initialEnabled,
            finalEnabled: result.finalEnabled,
            pollCount: result.pollCount,
            settleApplied: result.waited,
            elapsedMilliseconds: result.elapsedMilliseconds
        );
    }

    private static func validationState(
        on connection: any PlustekEPhotoZ300USBConnection
    ) async throws -> (dataEnabled: Bool, motorEnabled: Bool) {
        return (
            dataEnabled: try await Self.validationEnableBitIsEnabled(
                .data,
                on: connection
            ),
            motorEnabled: try await Self.validationEnableBitIsEnabled(
                .motor,
                on: connection
            )
        );
    }

    private static func validationEnableBitIsEnabled(
        _ enableBit: ValidationEnableBit,
        on connection: any PlustekEPhotoZ300USBConnection
    ) async throws -> Bool {
        let registerIndex: UInt16 = switch enableBit {
            case .data: 0x0022;
            case .motor: 0x0122;
        };
        let response = try await Self.sendRead(
            connection,
            value: 0x018e,
            index: registerIndex,
            length: 2
        );
        return try Self.statusByte(response) & 0x01 != 0;
    }

    private static func applyCalibrationCompletionState(
        on connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        let registerWrites: [(address: UInt8, value: UInt8)] = [
            (0x03, 0x00),
            (0x3a, 0x00),
            (0x35, 0x0f),
            (0x3a, 0x00),
            (0x35, 0x0f),
            (0x32, 0x02),
        ];
        for registerWrite in registerWrites {
            try await Self.sendRegisterWrite(
                connection,
                address: registerWrite.address,
                value: registerWrite.value
            );
        }
    }

    private static func captureReference(
        on connection: any PlustekEPhotoZ300USBConnection,
        startStatus: UInt8,
        totalLength: Int,
        chunkLength: Int,
        stopRegisterValue: UInt8,
        waitForStop: Bool
    ) async throws -> Data {
        guard totalLength > 0,
              chunkLength > 0,
              totalLength.isMultiple(of: chunkLength) else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }

        try await Self.sendRegisterWrite(connection, address: 0x01, value: 0x03);
        try await Self.sendRegisterWrite(connection, address: 0x0f, value: 0x01);
        try await Self.waitForAcquisitionStart(
            connection,
            expectedStatus: startStatus
        );
        let statusIndexes: [UInt16] = [0x0222, 0x0322, 0x0422, 0x0522];
        for statusIndex in statusIndexes {
            _ = try await Self.sendRead(
                connection,
                value: 0x018e,
                index: statusIndex,
                length: 2
            );
        }

        try await Self.prepareBulkRead(
            connection,
            address: Self.controllerMemoryAddress,
            length: totalLength
        );
        var reference = Data();
        reference.reserveCapacity(totalLength);
        for _ in 0..<(totalLength / chunkLength) {
            reference.append(
                try await connection.readBulk(
                    endpointAddress: Self.bulkInputEndpoint,
                    length: chunkLength,
                    timeoutSeconds: Self.bulkTimeoutSeconds
                )
            );
        }
        try await Self.waitForControllerTransfer(connection);
        try await Self.sendRegisterWrite(
            connection,
            address: 0x01,
            value: stopRegisterValue
        );
        if waitForStop {
            try await Self.waitForAcquisitionStop(connection);
            _ = try await Self.sendDocumentRead(connection);
        }

        return reference;
    }

    private static func waitForAcquisitionStart(
        _ connection: any PlustekEPhotoZ300USBConnection,
        expectedStatus: UInt8
    ) async throws {
        var lastStatus: UInt8 = 0;
        for _ in 0..<Self.acquisitionPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendDocumentRead(connection);
            lastStatus = try Self.statusByte(response);
            if lastStatus == expectedStatus {
                return;
            }
            await Task.yield();
        }

        throw PlustekEPhotoZ300M21CalibrationProtocolError
            .acquisitionStartTimedOut(
                expectedStatus: expectedStatus,
                lastStatus: lastStatus
            );
    }

    private static func waitForAcquisitionStop(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        for _ in 0..<Self.controllerPollLimit {
            try Task.checkCancellation();
            let response = try await Self.sendRead(
                connection,
                value: 0x018e,
                index: 0x0022,
                length: 2
            );
            if try Self.statusByte(response) == 0x30 {
                return;
            }
            await Task.yield();
        }

        throw PlustekEPhotoZ300M21CalibrationProtocolError.acquisitionStopTimedOut;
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

        throw PlustekEPhotoZ300M21CalibrationProtocolError.controllerTransferTimedOut;
    }

    private static func upload(
        _ data: Data,
        to address: UInt32,
        connection: any PlustekEPhotoZ300USBConnection
    ) async throws {
        try await Self.sendWrite(
            connection,
            value: Self.memoryTransferValue,
            index: Self.memoryWriteIndex,
            payload: Self.transferDescriptor(
                address: address,
                length: UInt32(data.count)
            )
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
        for hexadecimalString in hexadecimalStrings {
            try await Self.sendWrite(
                connection,
                value: Self.registerWriteValue,
                index: 0,
                payload: try Self.data(from: hexadecimalString)
            );
        }
    }

    private static func sendRegisterValues(
        _ connection: any PlustekEPhotoZ300USBConnection,
        address: UInt8,
        values: [UInt8]
    ) async throws {
        for value in values {
            try await Self.sendRegisterWrite(
                connection,
                address: address,
                value: value
            );
        }
    }

    private static func sendAnalogFrontEndValues(
        _ connection: any PlustekEPhotoZ300USBConnection,
        channels: ClosedRange<Int>,
        address: UInt8,
        values: [UInt16]
    ) async throws {
        guard channels.count == values.count else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }
        for (channelIndex, value) in zip(channels, values) {
            guard value <= 511 else {
                throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
            }
            try await Self.sendWrite(
                connection,
                value: Self.registerWriteValue,
                index: 0,
                payload: Data([
                    0x51,
                    UInt8(channelIndex),
                    0x5d,
                    address,
                    0x5e,
                    UInt8(truncatingIfNeeded: value),
                ])
            );
        }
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

    private static func sendRegisterWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        address: UInt8,
        value: UInt8
    ) async throws {
        try await Self.sendWrite(
            connection,
            value: Self.registerWriteValue,
            index: 0,
            payload: Data([address, value])
        );
    }

    private static func sendDocumentRead(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws -> Data {
        return try await Self.sendRead(
            connection,
            value: 0x018e,
            index: 0x0122,
            length: 2
        );
    }

    private static func sendCoverSensorRead(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async throws -> Data {
        return try await Self.sendRead(
            connection,
            value: 0x008e,
            index: 0x3222,
            length: 2
        );
    }

    private static func sendRead(
        _ connection: any PlustekEPhotoZ300USBConnection,
        value: UInt16,
        index: UInt16,
        length: Int
    ) async throws -> Data {
        return try await connection.sendControlTransfer(
            try PlustekEPhotoZ300USBControlTransfer(
                direction: .deviceToHost,
                request: Self.vendorRequest,
                value: value,
                index: index,
                expectedResponseLength: length,
                timeoutSeconds: Self.controlTimeoutSeconds
            )
        );
    }

    private static func sendWrite(
        _ connection: any PlustekEPhotoZ300USBConnection,
        value: UInt16,
        index: UInt16,
        payload: Data
    ) async throws {
        _ = try await connection.sendControlTransfer(
            try PlustekEPhotoZ300USBControlTransfer(
                direction: .hostToDevice,
                request: Self.vendorRequest,
                value: value,
                index: index,
                payload: payload,
                timeoutSeconds: Self.controlTimeoutSeconds
            )
        );
    }

    private static func transferDescriptor(
        address: UInt32,
        length: UInt32
    ) -> Data {
        var data = Self.littleEndianData(address);
        data.append(Self.littleEndianData(length));
        return data;
    }

    private static func data(from hexadecimalString: String) throws -> Data {
        guard hexadecimalString.count.isMultiple(of: 2) else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
        }

        var data = Data();
        data.reserveCapacity(hexadecimalString.count / 2);
        var index = hexadecimalString.startIndex;
        while index < hexadecimalString.endIndex {
            let end = hexadecimalString.index(index, offsetBy: 2);
            let byteString = String(hexadecimalString[index..<end]);
            guard let byte = UInt8(byteString, radix: 16) else {
                throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidProfileData;
            }
            data.append(byte);
            index = end;
        }

        return data;
    }

    private static func statusByte(_ response: Data) throws -> UInt8 {
        guard response.count == 2,
              response[1] == 0x55 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidStatusResponse;
        }

        return response[0];
    }

    private static func validateChannelValues(_ values: [UInt16]) throws {
        guard values.count == 3,
              values.allSatisfy({ value in
                  value <= 511
              }) else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
        }
    }

    private static func validate(
        _ artifact: PlustekEPhotoZ300M21CalibrationBuildArtifact,
        profile: PlustekEPhotoZ300M21CalibrationResolutionProfile,
        channelGains: [UInt16]
    ) throws {
        try Self.validateChannelValues(artifact.channelOffsets);
        try Self.validateChannelValues(artifact.channelGains);
        guard artifact.channelGains == channelGains,
              artifact.tableData.count <= Int(artifact.flashCapacity),
              artifact.packedUpload.count > artifact.tableData.count,
              artifact.flashSectorCount > 0 else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
        }
        let expectedPackedLength = PlustekEPhotoZ300M21ScanConfiguration
            .configuration(for: profile.resolution)
            .packedCalibrationLength;
        guard artifact.packedUpload.count == expectedPackedLength else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
        }
    }

    private static func littleEndianData(_ value: UInt32) -> Data {
        return Data([
            UInt8(truncatingIfNeeded: value),
            UInt8(truncatingIfNeeded: value >> 8),
            UInt8(truncatingIfNeeded: value >> 16),
            UInt8(truncatingIfNeeded: value >> 24),
        ]);
    }

    private static func sha256(_ data: Data) -> String {
        return SHA256.hash(data: data).map { byte in
            String(format: "%02x", byte)
        }.joined();
    }
}

///
/// Plustek ePhoto Z300 M21 Read-Only Calibration Connection.
///
/// Rejects every command in the controller's persistent flash family before it
/// can reach IOUSBHost while permitting volatile controller RAM transfers.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21ReadOnlyCalibrationConnection:
    PlustekEPhotoZ300USBConnection {
    private let base: any PlustekEPhotoZ300USBConnection;

    ///
    /// Plustek ePhoto Z300 M21 Read-Only Calibration Connection - Constructor.
    ///
    /// Wraps one session-owned scanner connection without taking close
    /// ownership away from the session controller.
    ///
    /// - Parameter base: Session-owned connection.
    ///
    /// - Since: 1.0.0
    ///
    internal init(base: any PlustekEPhotoZ300USBConnection) {
        self.base = base;
    }

    ///
    /// Plustek ePhoto Z300 M21 Read-Only Calibration Connection - Send Control Transfer.
    ///
    /// Blocks value `0x008B`, which owns flash address, erase, and write
    /// operations in the observed M21U protocol.
    ///
    /// - Parameter transfer: Requested transfer.
    /// - Returns: Device response.
    /// - Throws: A safety or USB transport error.
    ///
    /// - Since: 1.0.0
    ///
    internal func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        if transfer.direction == .hostToDevice,
           transfer.value == 0x008b {
            throw PlustekEPhotoZ300M21CalibrationProtocolError
                .persistentStorageCommandRejected;
        }

        return try await base.sendControlTransfer(transfer);
    }

    ///
    /// Plustek ePhoto Z300 M21 Read-Only Calibration Connection - Read Bulk.
    ///
    /// Forwards volatile sensor reads without retaining their data.
    ///
    /// - Parameters:
    ///   - endpointAddress: USB endpoint address.
    ///   - length: Requested byte count.
    ///   - timeoutSeconds: Transfer timeout.
    /// - Returns: Sensor data.
    /// - Throws: A USB transport error.
    ///
    /// - Since: 1.0.0
    ///
    internal func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        return try await base.readBulk(
            endpointAddress: endpointAddress,
            length: length,
            timeoutSeconds: timeoutSeconds
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Read-Only Calibration Connection - Write Bulk.
    ///
    /// Forwards controller RAM uploads after their `0x0082` descriptors pass
    /// through the guarded control-transfer boundary.
    ///
    /// - Parameters:
    ///   - endpointAddress: USB endpoint address.
    ///   - data: Volatile controller payload.
    ///   - timeoutSeconds: Transfer timeout.
    /// - Throws: A USB transport error.
    ///
    /// - Since: 1.0.0
    ///
    internal func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        try await base.writeBulk(
            endpointAddress: endpointAddress,
            data: data,
            timeoutSeconds: timeoutSeconds
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Read-Only Calibration Connection - Close.
    ///
    /// Leaves closure to the outer session controller that owns this wrapper's
    /// underlying scanner connection.
    ///
    /// - Since: 1.0.0
    ///
    internal func close() async {}
}
