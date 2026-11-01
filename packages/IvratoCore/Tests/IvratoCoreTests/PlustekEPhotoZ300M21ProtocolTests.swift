import Foundation;
import ImageIO;
import XCTest;
@testable import IvratoCore;

///
/// Plustek ePhoto Z300 M21 Protocol Tests.
///
/// Exercises the complete semantic scan lifecycle through a deterministic fake
/// USB connection and keeps physical-hardware coverage explicitly opt in.
///
/// - Since: 1.0.0
///
internal final class PlustekEPhotoZ300M21ProtocolTests: XCTestCase {
    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Verifies Ready Connection.
    ///
    /// The retained-session probe must remain a single read-only document
    /// sensor request so periodic checks cannot move a photo.
    ///
    /// - Since: 1.0.0
    ///
    internal func testVerifiesReadyConnectionWithReadOnlySensorRequest() async throws {
        let connection = FakeM21Connection(
            calibrationData: Data(repeating: 0, count: 16_384),
            documentResponses: [Data([0xa5, 0x55])]
        );

        try await PlustekEPhotoZ300M21Protocol.verifyReadyConnection(
            on: connection
        );

        let snapshot = await connection.snapshot();
        XCTAssertEqual(snapshot.controlTransfers.count, 1);
        XCTAssertEqual(snapshot.documentSensorReadCount, 1);
        XCTAssertTrue(snapshot.bulkWriteLengths.isEmpty);
        XCTAssertEqual(snapshot.bulkReadCount, 0);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Exposes Fixed Geometry.
    ///
    /// Confirms each scan mode uses the device-defined dimensions and transfer
    /// lengths established during M21U qualification.
    ///
    /// - Since: 1.0.0
    ///
    internal func testExposesFixedGeometry() {
        let configuration300 = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let configuration600 = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch600
        );

        XCTAssertEqual(configuration300.pixelWidth, 2_550);
        XCTAssertEqual(configuration300.bytesPerLine, 7_650);
        XCTAssertEqual(configuration300.linesPerBulkRead, 8);
        XCTAssertEqual(configuration300.postfeedLineCount, 1_200);
        XCTAssertEqual(configuration300.channelLineSeparation, 6);
        XCTAssertEqual(configuration300.calibrationFlashAddress, 0x0002_0000);
        XCTAssertEqual(configuration300.calibrationFlashLength, 32_768);
        XCTAssertEqual(configuration300.packedCalibrationLength, 31_080);
        XCTAssertEqual(configuration300.cisLampWarmupNanoseconds, 3_200_000_000);
        XCTAssertEqual(configuration300.scanControllerSettleNanoseconds, 160_000_000);
        XCTAssertEqual(configuration300.analogFrontEndSettleNanoseconds, 120_000_000);
        XCTAssertEqual(configuration600.pixelWidth, 5_100);
        XCTAssertEqual(configuration600.bytesPerLine, 15_300);
        XCTAssertEqual(configuration600.linesPerBulkRead, 4);
        XCTAssertEqual(configuration600.postfeedLineCount, 2_352);
        XCTAssertEqual(configuration600.channelLineSeparation, 12);
        XCTAssertEqual(configuration600.calibrationFlashAddress, 0x0003_0000);
        XCTAssertEqual(configuration600.calibrationFlashLength, 65_536);
        XCTAssertEqual(configuration600.packedCalibrationLength, 62_168);
        XCTAssertEqual(configuration600.cisLampWarmupNanoseconds, 500_000_000);
        XCTAssertEqual(configuration600.scanControllerSettleNanoseconds, 60_000_000);
        XCTAssertEqual(configuration600.analogFrontEndSettleNanoseconds, 15_000_000);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Preserves Readiness Timing.
    ///
    /// Verifies initialization and 300 DPI acquisition retain the measured
    /// controller, CIS illumination, and analog front-end settling phases.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPreservesReadinessTiming() async throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let connection = FakeM21Connection(
            calibrationData: Self.syntheticCalibrationData(configuration: configuration)
        );
        let recorder = M21DelayRecorder();
        let delay: PlustekEPhotoZ300M21Delay = { nanoseconds in
            await recorder.append(nanoseconds);
        };

        try await PlustekEPhotoZ300M21Protocol.initialize(
            on: connection,
            delay: delay
        );
        _ = try await PlustekEPhotoZ300M21Protocol.scan(
            on: connection,
            resolution: .dotsPerInch300,
            delay: delay
        );
        let durations = await recorder.durations;

        XCTAssertEqual(durations, [
            100_000_000,
            50_000_000,
            50_000_000,
            50_000_000,
            3_200_000_000,
            160_000_000,
            120_000_000,
        ]);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Waits for Document Transition.
    ///
    /// Verifies an empty ready state is polled until insertion changes the
    /// M21U document sensor to its loaded state.
    ///
    /// - Since: 1.0.0
    ///
    internal func testWaitsForDocumentTransition() async throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let connection = FakeM21Connection(
            calibrationData: Self.syntheticCalibrationData(configuration: configuration),
            documentResponses: [
                Data([0xd8, 0x55]),
                Data([0xd8, 0x55]),
                Data([0xd0, 0x55]),
            ]
        );
        let recorder = M21DelayRecorder();

        try await PlustekEPhotoZ300M21Protocol.waitForDocument(
            on: connection,
            pollLimit: 3,
            delay: { nanoseconds in
                await recorder.append(nanoseconds);
            }
        );
        let durations = await recorder.durations;
        let snapshot = await connection.snapshot();

        XCTAssertEqual(durations, [25_000_000, 25_000_000]);
        XCTAssertEqual(snapshot.documentSensorReadCount, 3);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Builds Initialization Plan.
    ///
    /// Locks the named startup plan to the observed 56 control operations while
    /// avoiding any captured calibration or image bytes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testBuildsInitializationPlan() throws {
        let transfers = try PlustekEPhotoZ300M21Protocol.initializationTransfers();

        XCTAssertEqual(transfers.count, 56);
        XCTAssertEqual(transfers.first?.direction, .deviceToHost);
        XCTAssertEqual(transfers.first?.value, 0x008a);
        XCTAssertEqual(transfers.first?.index, 0x26fe);
        XCTAssertEqual(transfers.last?.direction, .deviceToHost);
        XCTAssertEqual(transfers.last?.value, 0x008e);
        XCTAssertEqual(transfers.last?.index, 0);
        XCTAssertFalse(transfers.contains { transfer in
            transfer.payload.count > 128
        });
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Encodes Transfer Descriptor.
    ///
    /// Verifies controller memory descriptors use the little-endian wire layout
    /// required before every bulk endpoint operation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testEncodesTransferDescriptor() {
        let descriptor = PlustekEPhotoZ300M21Protocol.transferDescriptor(
            address: 0x1001_4000,
            length: 31_080
        );

        XCTAssertEqual(
            descriptor,
            Data([0x00, 0x40, 0x01, 0x10, 0x68, 0x79, 0x00, 0x00])
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Packs Synthetic Calibration.
    ///
    /// Uses generated samples to verify M21U calibration validation and block
    /// padding without checking a real device's unique correction table in.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPacksSyntheticCalibration() throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let flashData = Self.syntheticCalibrationData(configuration: configuration);
        let header = try PlustekEPhotoZ300M21Calibration.parseHeader(
            from: flashData,
            configuration: configuration
        );
        let packedData = try PlustekEPhotoZ300M21Calibration.pack(
            flashData,
            configuration: configuration
        );

        XCTAssertEqual(header.channelOffsets, [11, 22, 33]);
        XCTAssertEqual(header.channelGains, [44, 55, 66]);
        XCTAssertEqual(header.sampleWordCount, 7_650);
        XCTAssertEqual(packedData.count, 31_080);
        XCTAssertEqual(
            packedData.subdata(in: 504..<512),
            Data(repeating: 0, count: 8)
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Builds Gamma Table.
    ///
    /// Locks the activation table to the byte order and wraparound observed on
    /// the tested M21U instead of a host-endian integer representation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testBuildsObservedGammaTable() {
        let table = PlustekEPhotoZ300M21StaticProfile.linearGammaRamp();

        XCTAssertEqual(table.count, 512);
        XCTAssertEqual(
            table.prefix(8),
            Data([0x00, 0x01, 0x00, 0x02, 0x00, 0x03, 0x00, 0x04])
        );
        XCTAssertEqual(
            table.suffix(8),
            Data([0x00, 0xfd, 0x00, 0xfe, 0x00, 0xff, 0x00, 0x00])
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Uses Hardware End Signal.
    ///
    /// Proves acquisition retains the measured postfeed after the scanner's end
    /// signal and never guesses the photo boundary from image pixels.
    ///
    /// - Since: 1.0.0
    ///
    internal func testUsesHardwareEndSignalAndMeasuredPostfeed() throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let block = Self.syntheticImageBlock(length: configuration.bulkReadLength);
        var stream = PlustekEPhotoZ300M21ScanStream(configuration: configuration);

        XCTAssertFalse(
            try stream.append(block: block, status: Data([0xf3, 0x55]))
        );
        for blockIndex in 0..<149 {
            XCTAssertFalse(
                try stream.append(block: block, status: Data([0xf3, 0x55])),
                "Postfeed completed early at block \(blockIndex)."
            );
        }
        XCTAssertTrue(
            try stream.append(block: block, status: Data([0xf3, 0x55]))
        );

        let scan = try stream.rawScan();
        XCTAssertEqual(scan.pixelHeight, 1_208);
        XCTAssertEqual(scan.imageData.count, 7_650 * 1_208);
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Rejects Empty Sensor Data.
    ///
    /// Prevents a successful feeder cycle with a uniform USB payload from being
    /// reported as a completed scan.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsEmptySensorData() throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let block = Data(repeating: 0, count: configuration.bulkReadLength);
        var stream = PlustekEPhotoZ300M21ScanStream(configuration: configuration);

        XCTAssertFalse(
            try stream.append(block: block, status: Data([0xf3, 0x55]))
        );
        for _ in 0..<149 {
            XCTAssertFalse(
                try stream.append(block: block, status: Data([0xf3, 0x55]))
            );
        }
        XCTAssertTrue(
            try stream.append(block: block, status: Data([0xf3, 0x55]))
        );
        XCTAssertThrowsError(try stream.rawScan()) { error in
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21ScanStreamError,
                .emptySensorData
            );
        };
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Registers Sensor Rows.
    ///
    /// Ensures sensor correction selects each color from its measured CIS row
    /// while reversing whole pixels into the visual orientation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRegistersSensorRowsAndMirrorsPixels() {
        let source = Data([
            10, 11, 12,
            13, 14, 15,
            20, 21, 22,
            23, 24, 25,
            30, 31, 32,
            33, 34, 35,
        ]);
        let corrected = PlustekEPhotoZ300ImageEncoder.registeredAndHorizontallyMirroredData(
            source,
            pixelWidth: 2,
            pixelHeight: 3,
            channelLineSeparation: 1
        );

        XCTAssertEqual(
            corrected,
            Data([
                33, 24, 15,
                30, 21, 12,
            ])
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Completes Fake Scan.
    ///
    /// Runs initialization, calibration upload, activation, acquisition, stop,
    /// outer cleanup, image encoding, and connection close through one fake.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCompletesFakeEndToEndScan() async throws {
        let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
            for: .dotsPerInch300
        );
        let connection = FakeM21Connection(
            calibrationData: Self.syntheticCalibrationData(configuration: configuration)
        );
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeM21Transport(connection: connection)
        );

        let scan = try await controller.run(
            on: Self.m21Device,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(
                    on: connection,
                    delay: { _ in }
                );
            },
            operation: { connection in
                try await PlustekEPhotoZ300M21Protocol.scan(
                    on: connection,
                    resolution: .dotsPerInch300,
                    delay: { _ in }
                );
            }
        );
        let imageData = try PlustekEPhotoZ300ImageEncoder.encodePNG(scan);
        let imageSource = try XCTUnwrap(
            CGImageSourceCreateWithData(imageData as CFData, nil)
        );
        let encodedImage = try XCTUnwrap(
            CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
        );
        let snapshot = await connection.snapshot();
        let cleanupTransfers = try PlustekEPhotoZ300Protocol.cleanupTransfers();
        let finalState = await controller.state;

        XCTAssertEqual(scan.pixelWidth, 2_550);
        XCTAssertEqual(scan.pixelHeight, 1_208);
        XCTAssertEqual(encodedImage.width, 2_550);
        XCTAssertEqual(encodedImage.height, 1_196);
        XCTAssertFalse(imageData.isEmpty);
        XCTAssertEqual(snapshot.bulkReadCount, 152);
        XCTAssertEqual(snapshot.scanStatusReadCount, 302);
        XCTAssertEqual(snapshot.bulkWriteLengths, [
            31_080,
            512,
            512,
            512,
            512,
            512,
            512,
        ]);
        XCTAssertEqual(
            Array(snapshot.controlTransfers.suffix(cleanupTransfers.count)),
            cleanupTransfers
        );
        XCTAssertTrue(snapshot.isClosed);
        XCTAssertEqual(finalState, .idle);
    }

    #if os(macOS)
    ///
    /// Plustek ePhoto Z300 M21 Protocol Tests - Scans Physical Hardware.
    ///
    /// Runs only when qualification variables explicitly name a resolution and
    /// output path, keeping normal test runs independent of connected hardware.
    ///
    /// - Since: 1.0.0
    ///
    internal func testScansPhysicalHardwareWhenEnabled() async throws {
        let environment = ProcessInfo.processInfo.environment;
        guard let resolutionString = environment["IVRATO_Z300_HARDWARE_SCAN_DPI"],
              let outputPath = environment["IVRATO_Z300_HARDWARE_SCAN_OUTPUT"] else {
            throw XCTSkip(
                "Set IVRATO_Z300_HARDWARE_SCAN_DPI and IVRATO_Z300_HARDWARE_SCAN_OUTPUT."
            );
        }

        let resolution: PlustekEPhotoZ300ScanResolution;
        switch resolutionString {
            case "300": do {
                resolution = .dotsPerInch300;
            }

            case "600": do {
                resolution = .dotsPerInch600;
            }

            default: do {
                XCTFail("Hardware scan DPI must be 300 or 600.");
                return;
            }
        }

        let hardwareTransport = IOUSBHostPlustekEPhotoZ300Transport();
        let transport: any PlustekEPhotoZ300USBTransport;
        if environment["IVRATO_Z300_HARDWARE_DIAGNOSTICS"] == "1" {
            transport = DiagnosticM21Transport(base: hardwareTransport);
        } else {
            transport = hardwareTransport;
        }
        let devices = try await transport.discover();
        let device = try XCTUnwrap(devices.first { device in
            device.variant == .m21u
        });
        let controller = PlustekEPhotoZ300SessionController(transport: transport);
        if environment["IVRATO_Z300_HARDWARE_PREFLIGHT_ONLY"] == "1" {
            let configuration = PlustekEPhotoZ300M21ScanConfiguration.configuration(
                for: resolution
            );
            let _: Bool = try await controller.run(
                on: device,
                initialization: { connection in
                    try await PlustekEPhotoZ300M21Protocol.initialize(on: connection);
                },
                operation: { connection in
                    try await PlustekEPhotoZ300M21Protocol.prepareScan(
                        on: connection,
                        configuration: configuration
                    );
                    return true;
                }
            );
            let finalState = await controller.state;
            XCTAssertEqual(finalState, .idle);
            return;
        }
        let scan = try await controller.run(
            on: device,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(on: connection);
            },
            operation: { connection in
                try await PlustekEPhotoZ300M21Protocol.scan(
                    on: connection,
                    resolution: resolution,
                    documentPollLimit: 12_000
                );
            }
        );
        let imageData = try PlustekEPhotoZ300ImageEncoder.encodePNG(scan);
        try imageData.write(to: URL(fileURLWithPath: outputPath), options: .atomic);
        let finalState = await controller.state;

        XCTAssertEqual(scan.pixelWidth, resolution.rawValue * 17 / 2);
        XCTAssertGreaterThan(scan.pixelHeight, 0);
        XCTAssertEqual(scan.imageData.count, scan.pixelWidth * scan.pixelHeight * 3);
        XCTAssertFalse(imageData.isEmpty);
        XCTAssertEqual(finalState, .idle);
    }
    #endif

    private static let m21Device = PlustekEPhotoZ300USBDevice(
        identifier: "07B3:143D:00000001",
        name: "Plustek ePhoto Z300",
        variant: .m21u,
        vendorIdentifier: 0x07b3,
        productIdentifier: 0x143d,
        locationIdentifier: 1,
        serialNumber: nil
    );

    private static func syntheticCalibrationData(
        configuration: PlustekEPhotoZ300M21ScanConfiguration
    ) -> Data {
        let sampleWordCount = configuration.pixelWidth * 3;
        var bytes = [UInt8](repeating: 0, count: 32);
        Self.writeUInt16(11, to: &bytes, offset: 0);
        Self.writeUInt16(22, to: &bytes, offset: 2);
        Self.writeUInt16(33, to: &bytes, offset: 4);
        Self.writeUInt16(44, to: &bytes, offset: 6);
        Self.writeUInt16(55, to: &bytes, offset: 8);
        Self.writeUInt16(66, to: &bytes, offset: 10);
        Self.writeUInt16(UInt16(configuration.dotsPerInch), to: &bytes, offset: 12);
        Self.writeUInt32(1, to: &bytes, offset: 16);
        Self.writeUInt32(UInt32(sampleWordCount), to: &bytes, offset: 20);
        Self.writeUInt32(UInt32(configuration.pixelWidth), to: &bytes, offset: 24);
        for sampleIndex in 0..<sampleWordCount {
            let sample = UInt32(sampleIndex);
            bytes.append(UInt8(truncatingIfNeeded: sample));
            bytes.append(UInt8(truncatingIfNeeded: sample >> 8));
            bytes.append(UInt8(truncatingIfNeeded: sample >> 16));
            bytes.append(UInt8(truncatingIfNeeded: sample >> 24));
        }
        if bytes.count < configuration.calibrationFlashLength {
            bytes.append(
                contentsOf: repeatElement(
                    UInt8(0),
                    count: configuration.calibrationFlashLength - bytes.count
                )
            );
        }

        return Data(bytes);
    }

    private static func syntheticImageBlock(length: Int) -> Data {
        return Data((0..<length).map { byteIndex in
            UInt8(truncatingIfNeeded: byteIndex)
        });
    }

    private static func writeUInt16(
        _ value: UInt16,
        to bytes: inout [UInt8],
        offset: Int
    ) {
        bytes[offset] = UInt8(truncatingIfNeeded: value);
        bytes[offset + 1] = UInt8(truncatingIfNeeded: value >> 8);
    }

    private static func writeUInt32(
        _ value: UInt32,
        to bytes: inout [UInt8],
        offset: Int
    ) {
        bytes[offset] = UInt8(truncatingIfNeeded: value);
        bytes[offset + 1] = UInt8(truncatingIfNeeded: value >> 8);
        bytes[offset + 2] = UInt8(truncatingIfNeeded: value >> 16);
        bytes[offset + 3] = UInt8(truncatingIfNeeded: value >> 24);
    }
}

#if os(macOS)
///
/// Diagnostic M21 Transport.
///
/// Adds qualification-only summaries around the real USB transport without
/// retaining calibration payloads or image bytes.
///
/// - Since: 1.0.0
///
private struct DiagnosticM21Transport: PlustekEPhotoZ300USBTransport {
    private let base: any PlustekEPhotoZ300USBTransport;

    fileprivate init(base: any PlustekEPhotoZ300USBTransport) {
        self.base = base;
    }

    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return try await base.discover();
    }

    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        return DiagnosticM21Connection(base: try await base.open(device));
    }
}

///
/// Diagnostic M21 Connection.
///
/// Reports changes to controller reads and aggregate sensor byte statistics.
/// The summaries cannot reconstruct a calibration table or scanned photo.
///
/// - Since: 1.0.0
///
private actor DiagnosticM21Connection: PlustekEPhotoZ300USBConnection {
    private let base: any PlustekEPhotoZ300USBConnection;
    private var bulkReadCount: Int = 0;
    private var controlReadCounts: [String: Int] = [:];
    private var lastControlResponses: [String: Data] = [:];
    private var lastBulkSignature: M21BulkDiagnosticSignature?;

    fileprivate init(base: any PlustekEPhotoZ300USBConnection) {
        self.base = base;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        let response = try await base.sendControlTransfer(transfer);
        guard transfer.direction == .deviceToHost,
              !(transfer.value == 0x008a && transfer.index == 0x000f) else {
            return response;
        }

        let key = String(format: "%04X:%04X", transfer.value, transfer.index);
        let count = (controlReadCounts[key] ?? 0) + 1;
        let previousResponse = lastControlResponses[key];
        controlReadCounts[key] = count;
        lastControlResponses[key] = response;
        if previousResponse == nil
            || previousResponse != response
            || (transfer.value == 0x018e
                && transfer.index == 0x0022
                && count.isMultiple(of: 25)) {
            print(
                "IVRATO Z300 control read #\(count) \(key) "
                    + Self.hexSummary(response)
            );
        }

        return response;
    }

    fileprivate func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        let data = try await base.readBulk(
            endpointAddress: endpointAddress,
            length: length,
            timeoutSeconds: timeoutSeconds
        );
        bulkReadCount += 1;
        let signature = Self.signature(for: data);
        if bulkReadCount <= 5
            || bulkReadCount.isMultiple(of: 25)
            || signature != lastBulkSignature {
            print(
                "IVRATO Z300 bulk read #\(bulkReadCount) "
                    + "count=\(data.count) min=\(signature.minimum) "
                    + "max=\(signature.maximum) unique=\(signature.uniqueCount) "
                    + "dominant=\(signature.dominantByte) "
                    + "dominantCount=\(signature.dominantCount)"
            );
        }
        lastBulkSignature = signature;

        return data;
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        print("IVRATO Z300 bulk write count=\(data.count)");
        try await base.writeBulk(
            endpointAddress: endpointAddress,
            data: data,
            timeoutSeconds: timeoutSeconds
        );
    }

    fileprivate func close() async {
        await base.close();
    }

    private static func signature(for data: Data) -> M21BulkDiagnosticSignature {
        var histogram = [Int](repeating: 0, count: 256);
        for byte in data {
            histogram[Int(byte)] += 1;
        }
        let populatedBytes = histogram.indices.filter { byte in
            histogram[byte] > 0
        };
        let dominantByte = histogram.indices.max { left, right in
            histogram[left] < histogram[right]
        } ?? 0;

        return M21BulkDiagnosticSignature(
            minimum: populatedBytes.first ?? 0,
            maximum: populatedBytes.last ?? 0,
            uniqueCount: populatedBytes.count,
            dominantByte: dominantByte,
            dominantCount: histogram[dominantByte]
        );
    }

    private static func hexSummary(_ data: Data) -> String {
        return data.map { byte in
            String(format: "%02X", byte)
        }.joined(separator: " ");
    }
}

private struct M21BulkDiagnosticSignature: Equatable {
    fileprivate let minimum: Int;
    fileprivate let maximum: Int;
    fileprivate let uniqueCount: Int;
    fileprivate let dominantByte: Int;
    fileprivate let dominantCount: Int;
}
#endif

private struct FakeM21ConnectionSnapshot: Sendable {
    fileprivate let controlTransfers: [PlustekEPhotoZ300USBControlTransfer];
    fileprivate let bulkReadCount: Int;
    fileprivate let scanStatusReadCount: Int;
    fileprivate let documentSensorReadCount: Int;
    fileprivate let bulkWriteLengths: [Int];
    fileprivate let isClosed: Bool;
}

private actor M21DelayRecorder {
    private(set) var durations: [UInt64] = [];

    fileprivate func append(_ nanoseconds: UInt64) {
        durations.append(nanoseconds);
    }
}

private enum FakeM21Error: Error {
    case invalidFlashRead;
}

private actor FakeM21Connection: PlustekEPhotoZ300USBConnection {
    private let calibrationData: Data;
    private let documentResponses: [Data];
    private var selectedFlashBank: UInt32 = 0;
    private var flashReadOffset: Int = 0;
    private var documentResponseIndex: Int = 0;
    private var controlTransfers: [PlustekEPhotoZ300USBControlTransfer] = [];
    private var bulkReadCount: Int = 0;
    private var bulkWriteLengths: [Int] = [];
    private var isClosed: Bool = false;

    fileprivate init(
        calibrationData: Data,
        documentResponses: [Data] = [Data([0xa5, 0x55])]
    ) {
        self.calibrationData = calibrationData;
        self.documentResponses = documentResponses;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        controlTransfers.append(transfer);
        if transfer.direction == .hostToDevice,
           transfer.value == 0x008b,
           transfer.index == 0x000b,
           transfer.payload.count == 4 {
            selectedFlashBank = Self.readUInt32(transfer.payload);
            flashReadOffset = 0;
            return Data();
        }
        guard transfer.direction == .deviceToHost else {
            return Data();
        }
        if transfer.value == 0x008a,
           transfer.index == 0x000f,
           transfer.expectedResponseLength == 64 {
            guard selectedFlashBank == 0x0002_0000 else {
                return Data(repeating: 0, count: 64);
            }
            let end = flashReadOffset + 64;
            guard end <= calibrationData.count else {
                throw FakeM21Error.invalidFlashRead;
            }
            let data = calibrationData.subdata(in: flashReadOffset..<end);
            flashReadOffset = end;
            return data;
        }
        if transfer.value == 0x018e,
           transfer.index == 0x0122 {
            let responseIndex = min(
                documentResponseIndex,
                max(documentResponses.count - 1, 0)
            );
            documentResponseIndex += 1;
            return documentResponses.isEmpty
                ? Data([0xa5, 0x55])
                : documentResponses[responseIndex];
        }
        if transfer.value == 0x018e,
           transfer.index == 0x0022 {
            return Data([0xf3, 0x55]);
        }
        if transfer.value == 0x008e,
           transfer.index == 0x0018,
           transfer.expectedResponseLength == 1 {
            return Data([0x02]);
        }

        return Data(repeating: 0, count: transfer.expectedResponseLength);
    }

    fileprivate func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        bulkReadCount += 1;
        return Data((0..<length).map { byteIndex in
            UInt8(truncatingIfNeeded: byteIndex + bulkReadCount)
        });
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        bulkWriteLengths.append(data.count);
    }

    fileprivate func close() async {
        isClosed = true;
    }

    fileprivate func snapshot() -> FakeM21ConnectionSnapshot {
        let scanStatusReadCount = controlTransfers.filter { transfer in
            transfer.direction == .deviceToHost
                && transfer.value == 0x018e
                && transfer.index == 0x0022
        }.count;
        let documentSensorReadCount = controlTransfers.filter { transfer in
            transfer.direction == .deviceToHost
                && transfer.value == 0x018e
                && transfer.index == 0x0122
        }.count;
        return FakeM21ConnectionSnapshot(
            controlTransfers: controlTransfers,
            bulkReadCount: bulkReadCount,
            scanStatusReadCount: scanStatusReadCount,
            documentSensorReadCount: documentSensorReadCount,
            bulkWriteLengths: bulkWriteLengths,
            isClosed: isClosed
        );
    }

    private static func readUInt32(
        _ data: Data
    ) -> UInt32 {
        return UInt32(data[0])
            | (UInt32(data[1]) << 8)
            | (UInt32(data[2]) << 16)
            | (UInt32(data[3]) << 24);
    }
}

private struct FakeM21Transport: PlustekEPhotoZ300USBTransport {
    fileprivate let connection: FakeM21Connection;

    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return [];
    }

    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        return connection;
    }
}
