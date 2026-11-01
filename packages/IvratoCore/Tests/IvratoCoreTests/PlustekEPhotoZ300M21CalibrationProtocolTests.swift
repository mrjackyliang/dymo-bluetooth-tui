import CryptoKit;
#if os(macOS)
import Darwin;
#endif
import Foundation;
#if canImport(IvratoEngine)
import IvratoEngine;
#endif
@testable import IvratoCore;
import XCTest;

///
/// Plustek ePhoto Z300 M21 Calibration Protocol Tests.
///
/// Verifies the complete non-persistent calibration lifecycle with generated
/// references while keeping physical hardware tests explicitly opt in.
///
/// - Since: 1.0.0
///
internal final class PlustekEPhotoZ300M21CalibrationProtocolTests: XCTestCase {
    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Matches Timing Tables.
    ///
    /// Locks generated feeder tables to the structural hashes measured during
    /// the official M21U calibration capture.
    ///
    /// - Since: 1.0.0
    ///
    internal func testMatchesObservedTimingTables() {
        let sheetTable = PlustekEPhotoZ300M21CalibrationStaticProfile
            .sheetLoadingTimingTable();
        let dischargeTable = PlustekEPhotoZ300M21CalibrationStaticProfile
            .sheetDischargeTimingTable();
        let dotsPerInch300Table = PlustekEPhotoZ300M21CalibrationResolutionProfile
            .configuration(for: .dotsPerInch300)
            .validationTimingTable();
        let dotsPerInch600Table = PlustekEPhotoZ300M21CalibrationResolutionProfile
            .configuration(for: .dotsPerInch600)
            .validationTimingTable();

        XCTAssertEqual(sheetTable.count, 512);
        XCTAssertEqual(Self.sha256(sheetTable).prefix(12), "6d6a6b43f431");
        XCTAssertEqual(dischargeTable.count, 512);
        XCTAssertEqual(
            Self.sha256(dischargeTable),
            "69997f85c7d40c4ce7d95a38b58e8205c6a565497d7e9a483a0d57c488b975ce"
        );
        XCTAssertEqual(Self.sha256(dotsPerInch300Table).prefix(12), "c9dea7e3a3b9");
        XCTAssertEqual(Self.sha256(dotsPerInch600Table).prefix(12), "a9ab1dd7a17b");
        XCTAssertEqual(
            PlustekEPhotoZ300M21CalibrationStaticProfile.sheetLoadingMovementUnits,
            4_000
        );
        XCTAssertEqual(
            PlustekEPhotoZ300M21CalibrationStaticProfile.sheetDischargeMovementUnits,
            6_500
        );
        XCTAssertNotEqual(
            PlustekEPhotoZ300M21CalibrationStaticProfile.sheetDischargeMovementUnits,
            7_000
        );
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Rejects Flash Commands.
    ///
    /// Proves a persistent command is stopped before it reaches the underlying
    /// USB connection used by a read-only calibration session.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsPersistentFlashCommand() async throws {
        let base = FakeM21CalibrationConnection();
        let connection = PlustekEPhotoZ300M21ReadOnlyCalibrationConnection(
            base: base
        );
        let transfer = try PlustekEPhotoZ300USBControlTransfer(
            direction: .hostToDevice,
            request: 0xa0,
            value: 0x008b,
            index: 0x0012,
            payload: Data([0x02, 0x00, 0x00])
        );

        do {
            _ = try await connection.sendControlTransfer(transfer);
            XCTFail("The read-only connection accepted a flash erase command.");
        } catch {
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21CalibrationProtocolError,
                .persistentStorageCommandRejected
            );
        }
        let snapshot = await base.snapshot();
        XCTAssertTrue(snapshot.controlTransfers.isEmpty);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Requires Manual Recovery Past Sensor.
    ///
    /// Prevents another blind feeder run after the sheet has moved beyond the
    /// document sensor but remains physically inside the scanner.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRequiresManualRecoveryAtPostDischargeStatus() async throws {
        let connection = FakeM21CalibrationConnection(
            preflightDocumentStatuses: [0xf8],
            idleDocumentStatus: 0xf8
        );

        do {
            _ = try await PlustekEPhotoZ300M21CalibrationProtocol
                .recoverCalibrationSheet(
                    on: connection
                );
            XCTFail("Recovery moved a sheet beyond the document sensor.");
        } catch {
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21CalibrationProtocolError,
                .manualCalibrationSheetRecoveryRequired(lastStatus: 0xf8)
            );
        }
        let snapshot = await connection.snapshot();
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Waits for Calibration Sheet.
    ///
    /// Verifies the empty-to-stable-ready sensor transition completes before
    /// any feeder command is sent and preserves the installed driver's settle.
    ///
    /// - Since: 1.0.0
    ///
    internal func testWaitsForCalibrationSheetBeforeProgrammingFeeder() async throws {
        let connection = FakeM21CalibrationConnection();
        let delayRecorder = FakeM21CalibrationDelayRecorder();

        try await PlustekEPhotoZ300M21CalibrationProtocol.waitForCalibrationSheet(
            on: connection,
            pollLimit: 2,
            delay: { nanoseconds in
                await delayRecorder.record(nanoseconds);
            }
        );
        let snapshot = await connection.snapshot();
        let recordedDelays = await delayRecorder.values();

        XCTAssertEqual(snapshot.calibrationSheetDocumentPreflightReadCount, 3);
        XCTAssertEqual(snapshot.calibrationSheetCoverReadCount, 0);
        XCTAssertFalse(snapshot.hostWritePrecededCalibrationSheet);
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
        XCTAssertEqual(recordedDelays, [25_000_000, 200_000_000]);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Rejects Missing Sheet.
    ///
    /// Proves a missing calibration sheet times out without programming the
    /// feeder, writing bulk data, or issuing a persistent command.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDoesNotProgramFeederWhenCalibrationSheetIsMissing() async throws {
        let connection = FakeM21CalibrationConnection(
            preflightDocumentStatuses: [0xd8]
        );

        do {
            try await PlustekEPhotoZ300M21CalibrationProtocol.waitForCalibrationSheet(
                on: connection,
                pollLimit: 2,
                delay: { _ in }
            );
            XCTFail("Calibration continued without the original sheet.");
        } catch {
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21CalibrationProtocolError,
                .calibrationSheetMissing
            );
        }
        let snapshot = await connection.snapshot();

        XCTAssertEqual(snapshot.calibrationSheetDocumentPreflightReadCount, 2);
        XCTAssertEqual(snapshot.calibrationSheetCoverReadCount, 0);
        XCTAssertFalse(snapshot.hostWritePrecededCalibrationSheet);
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
        XCTAssertEqual(snapshot.bulkReadCount, 0);
        XCTAssertTrue(snapshot.bulkWriteLengths.isEmpty);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Waits For User Start.
    ///
    /// Holds the complete calibration after stable sheet detection and proves
    /// no feeder or bulk write occurs until the application authorizes start.
    ///
    /// - Since: 1.0.0
    ///
    internal func testWaitsForExplicitAuthorizationBeforeProgrammingFeeder() async throws {
        let connection = FakeM21CalibrationConnection();
        let authorization = FakeM21CalibrationStartAuthorization();
        let calibrationTask = Task {
            try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                on: connection,
                engine: FakeM21CalibrationEngine(),
                awaitStartAuthorization: {
                    try await authorization.wait();
                },
                delay: { _ in }
            );
        };

        await authorization.waitUntilRequested();
        let waitingSnapshot = await connection.snapshot();

        XCTAssertEqual(waitingSnapshot.calibrationSheetDocumentPreflightReadCount, 3);
        XCTAssertFalse(waitingSnapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
        XCTAssertEqual(waitingSnapshot.bulkReadCount, 0);
        XCTAssertTrue(waitingSnapshot.bulkWriteLengths.isEmpty);

        await authorization.authorize();
        _ = try await calibrationTask.value;
        let completedSnapshot = await connection.snapshot();

        XCTAssertTrue(completedSnapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
        XCTAssertGreaterThan(completedSnapshot.bulkReadCount, 0);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Revalidates Sheet.
    ///
    /// Removes the detected sheet at the authorization boundary and proves a
    /// stale ready state cannot program or start the feeder.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRevalidatesCalibrationSheetAfterAuthorization() async throws {
        let connection = FakeM21CalibrationConnection();

        do {
            _ = try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                on: connection,
                engine: FakeM21CalibrationEngine(),
                awaitStartAuthorization: {
                    await connection.setCalibrationSheetPresent(false);
                },
                delay: { _ in }
            );
            XCTFail("Calibration moved a sheet that was no longer detected.");
        } catch {
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21CalibrationProtocolError,
                .calibrationSheetMissing
            );
        }
        let snapshot = await connection.snapshot();

        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
        });
        XCTAssertEqual(snapshot.bulkReadCount, 0);
        XCTAssertTrue(snapshot.bulkWriteLengths.isEmpty);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Requires Closed Cover.
    ///
    /// Proves the tested CCD sheetfed branch checks the maintenance cover after
    /// loading and before its first resolution pass.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRequiresClosedCoverBeforeFirstResolution() async throws {
        let connection = FakeM21CalibrationConnection(
            preflightDocumentStatuses: [0xd0],
            coverStatuses: [0x7c]
        );

        do {
            _ = try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                on: connection,
                engine: FakeM21CalibrationEngine(),
                awaitStartAuthorization: {},
                delay: { _ in }
            );
            XCTFail("Calibration continued with the maintenance cover open.");
        } catch {
            XCTAssertEqual(
                error as? PlustekEPhotoZ300M21CalibrationProtocolError,
                .calibrationCoverOpen
            );
        }
        let snapshot = await connection.snapshot();

        XCTAssertEqual(snapshot.calibrationSheetDocumentPreflightReadCount, 2);
        XCTAssertEqual(snapshot.calibrationSheetCoverReadCount, 1);
        XCTAssertFalse(snapshot.hostWritePrecededCalibrationSheet);
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x0083
                && transfer.payload == Data([0x01, 0x03])
        });
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Completes Dry Run.
    ///
    /// Exercises both calibration resolutions, volatile table validation,
    /// outer cleanup, and the absence of every persistent flash command.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCompletesReadOnlyDryRun() async throws {
        let fakeConnection = FakeM21CalibrationConnection();
        let delayRecorder = FakeM21CalibrationDelayRecorder();
        let quiescenceRecorder = FakeM21CalibrationQuiescenceRecorder();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeM21CalibrationTransport(connection: fakeConnection)
        );
        let report = try await controller.run(
            on: Self.m21Device,
            initialization: { _ in },
            operation: { connection in
                try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                    on: connection,
                    engine: FakeM21CalibrationEngine(),
                    awaitStartAuthorization: {},
                    onValidationQuiescence: { quiescence in
                        let snapshot = await fakeConnection.snapshot();
                        let dischargeWasProgrammed = snapshot.controlTransfers
                            .contains { transfer in
                                transfer.direction == .hostToDevice
                                    && transfer.value == 0x0083
                                    && transfer.payload.count == 28
                                    && transfer.payload.starts(with: [0x3b, 0xfe])
                            };
                        await quiescenceRecorder.record(
                            quiescence,
                            beforeDischarge: !dischargeWasProgrammed
                        );
                    },
                    delay: { nanoseconds in
                        await delayRecorder.record(nanoseconds);
                    }
                );
            }
        );
        let snapshot = await fakeConnection.snapshot();
        let recordedDelays = await delayRecorder.values();
        let quiescenceObservations = await quiescenceRecorder.values();
        let finalState = await controller.state;

        XCTAssertEqual(report.resolutions.count, 2);
        XCTAssertEqual(
            report.resolutions.map { resolution in
                resolution.resolutionDotsPerInch
            },
            [300, 600]
        );
        XCTAssertEqual(
            report.resolutions.map { resolution in
                resolution.whiteReferenceLength
            },
            [15_840, 31_680]
        );
        XCTAssertEqual(
            report.resolutions.map { resolution in
                resolution.darkReferenceLength
            },
            [244_800, 489_600]
        );
        XCTAssertEqual(
            report.resolutions.map { resolution in
                resolution.validationReferenceLength
            },
            [3_916_800, 7_833_600]
        );
        for resolution in report.resolutions {
            XCTAssertEqual(resolution.tableSHA256.count, 64);
            XCTAssertEqual(resolution.packedUploadSHA256.count, 64);
            XCTAssertEqual(resolution.validationReferenceSHA256.count, 64);
        }
        XCTAssertEqual(
            report.validationQuiescence.map { quiescence in
                quiescence.resolutionDotsPerInch
            },
            [300, 600]
        );
        for quiescence in report.validationQuiescence {
            XCTAssertEqual(
                quiescence.phases.map { phase in phase.phase },
                [
                .whiteShadingData,
                .whiteShadingMotor,
                .adfShadingMotor,
                .adfShadingData,
                ]
            );
            XCTAssertEqual(
                quiescence.phases.map { phase in phase.pollCount },
                [2, 2, 1, 1]
            );
            XCTAssertEqual(
                quiescence.phases.map { phase in phase.settleApplied },
                [true, true, false, false]
            );
            XCTAssertEqual(
                quiescence.phases.map { phase in phase.initialEnabled },
                [true, true, false, false]
            );
            XCTAssertEqual(
                quiescence.phases.map { phase in phase.finalEnabled },
                [false, false, false, false]
            );
            XCTAssertEqual(quiescence.dataPollCount, 3);
            XCTAssertEqual(quiescence.motorPollCount, 3);
            XCTAssertFalse(quiescence.finalDataEnabled);
            XCTAssertFalse(quiescence.finalMotorEnabled);
        }
        XCTAssertEqual(
            quiescenceObservations.map { observation in
                observation.report
            },
            report.validationQuiescence
        );
        XCTAssertTrue(quiescenceObservations.allSatisfy { observation in
            observation.beforeDischarge
        });
        XCTAssertEqual(
            report.discharge.movementStatusTransitions,
            [0xd5, 0xdd, 0xfd, 0xfc]
        );
        XCTAssertEqual(report.discharge.movementPollCount, 4);
        XCTAssertEqual(report.discharge.settledStatus, 0xf8);
        XCTAssertEqual(
            recordedDelays.filter { nanoseconds in
                nanoseconds == 1_000_000
            }.count,
            7
        );
        XCTAssertEqual(
            recordedDelays.filter { nanoseconds in
                nanoseconds == 10_000_000
            }.count,
            10
        );
        XCTAssertEqual(
            recordedDelays.filter { nanoseconds in
                nanoseconds == 25_000_000
            }.count,
            1
        );
        XCTAssertEqual(
            recordedDelays.filter { nanoseconds in
                nanoseconds == 200_000_000
            }.count,
            2
        );
        XCTAssertEqual(snapshot.calibrationSheetDocumentPreflightReadCount, 3);
        XCTAssertEqual(snapshot.calibrationSheetCoverReadCount, 2);
        XCTAssertFalse(snapshot.hostWritePrecededCalibrationSheet);
        XCTAssertEqual(snapshot.validationDataRegisterReadCount, 8);
        XCTAssertEqual(snapshot.validationMotorRegisterReadCount, 8);
        XCTAssertEqual(snapshot.bulkReadCount, 554);
        XCTAssertEqual(snapshot.bulkWriteLengths, [
            512,
            512,
            31_080,
            512,
            512,
            512,
            31_080,
            62_168,
            512,
            512,
            512,
            62_168,
            512,
            512,
        ]);
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x008b
        });
        try Self.assertObservedSheetDischargeWriteOrder(
            in: snapshot.writeEvents
        );
        try Self.assertAppliesCompletionStateAfterMovementStops(
            in: snapshot.controlEvents
        );
        try Self.assertFinalArtifactSynchronization(
            in: snapshot.controlTransfers
        );
        XCTAssertTrue(snapshot.isClosed);
        XCTAssertEqual(finalState, .idle);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Gates Discharge.
    ///
    /// Proves the sheet-discharge profile cannot start while the final
    /// validation acquisition still reports enabled scan data and motor bits.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDoesNotDischargeWhileValidationRemainsActive() async throws {
        let connection = FakeM21CalibrationConnection(
            validationRemainsActive: true
        );

        do {
            _ = try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                on: connection,
                engine: FakeM21CalibrationEngine(),
                awaitStartAuthorization: {},
                delay: { _ in }
            );
            XCTFail("Discharge began before validation stopped.");
        } catch let error as PlustekEPhotoZ300M21CalibrationProtocolError {
            guard case let .validationQuiescenceTimedOut(
                resolutionDotsPerInch,
                dataEnabled,
                motorEnabled,
                dataPollCount,
                motorPollCount,
                _
            ) = error else {
                return XCTFail("Unexpected calibration error: \(error)");
            }
            XCTAssertEqual(resolutionDotsPerInch, 300);
            XCTAssertTrue(dataEnabled);
            XCTAssertTrue(motorEnabled);
            XCTAssertEqual(dataPollCount, 51_000);
            XCTAssertEqual(motorPollCount, 1_700);
        }

        let snapshot = await connection.snapshot();
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x0083
                && transfer.payload.count == 28
                && transfer.payload.starts(with: [0x3b, 0xfe])
        });
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x008b
        });
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Gates Active Motor.
    ///
    /// Proves a stopped data path is insufficient to begin discharge while
    /// the validation motor-enable bit remains set.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDoesNotDischargeWhileValidationMotorRemainsActive() async throws {
        let connection = FakeM21CalibrationConnection(
            validationMotorRemainsActive: true
        );

        do {
            _ = try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                on: connection,
                engine: FakeM21CalibrationEngine(),
                awaitStartAuthorization: {},
                delay: { _ in }
            );
            XCTFail("Discharge began before the validation motor stopped.");
        } catch let error as PlustekEPhotoZ300M21CalibrationProtocolError {
            guard case let .validationQuiescenceTimedOut(
                resolutionDotsPerInch,
                dataEnabled,
                motorEnabled,
                dataPollCount,
                motorPollCount,
                _
            ) = error else {
                return XCTFail("Unexpected calibration error: \(error)");
            }
            XCTAssertEqual(resolutionDotsPerInch, 300);
            XCTAssertFalse(dataEnabled);
            XCTAssertTrue(motorEnabled);
            XCTAssertEqual(dataPollCount, 3);
            XCTAssertEqual(motorPollCount, 1_700);
        }

        let snapshot = await connection.snapshot();
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x0083
                && transfer.payload.count == 28
                && transfer.payload.starts(with: [0x3b, 0xfe])
        });
        XCTAssertFalse(snapshot.controlTransfers.contains { transfer in
            transfer.direction == .hostToDevice
                && transfer.value == 0x008b
        });
    }

    #if os(macOS)
    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Calibrates Physical Hardware.
    ///
    /// Runs the read-only 300 and 600 DPI qualification only through the
    /// explicit hardware command and reports structural metadata and hashes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCalibratesPhysicalHardwareWhenEnabled() async throws {
        guard ProcessInfo.processInfo.environment[
            "IVRATO_Z300_HARDWARE_CALIBRATION_DRY_RUN"
        ] == "1" else {
            throw XCTSkip(
                "Run the hardware:z300-calibration-dry-run workspace script."
            );
        }

        #if canImport(IvratoEngine)
        let transport = IOUSBHostPlustekEPhotoZ300Transport();
        let devices = try await transport.discover();
        let device = try XCTUnwrap(devices.first { device in
            device.variant == .m21u
        });
        let authorizationFileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "ivrato-z300-calibration-\(ProcessInfo.processInfo.processIdentifier).start"
            );
        try? FileManager.default.removeItem(at: authorizationFileURL);
        defer {
            try? FileManager.default.removeItem(at: authorizationFileURL);
        }
        let controller = PlustekEPhotoZ300SessionController(
            transport: transport
        );
        let report = try await controller.run(
            on: device,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(
                    on: connection
                );
                print(
                    "Z300 calibration: initialized and waiting for the original calibration sheet."
                );
                fflush(stdout);
            },
            operation: { connection in
                try await PlustekEPhotoZ300M21CalibrationProtocol.dryRun(
                    on: connection,
                    engine: RustM21CalibrationEngine(),
                    awaitStartAuthorization: {
                        print(
                            "Z300 calibration: sheet detected and stable. "
                                + "Create \(authorizationFileURL.path) to start; "
                                + "the sheet will begin moving immediately."
                        );
                        fflush(stdout);
                        while !FileManager.default.fileExists(
                            atPath: authorizationFileURL.path
                        ) {
                            try await Task.sleep(nanoseconds: 100_000_000);
                        }
                        try FileManager.default.removeItem(
                            at: authorizationFileURL
                        );
                    },
                    onValidationQuiescence: { quiescence in
                        Self.printValidationQuiescenceReport(quiescence);
                    }
                );
            }
        );
        let finalState = await controller.state;

        XCTAssertEqual(
            report.resolutions.map { resolution in
                resolution.resolutionDotsPerInch
            },
            [300, 600]
        );
        XCTAssertTrue(report.resolutions.allSatisfy { resolution in
            resolution.opticalBlackReferenceLength == 3_072
                && resolution.tableSHA256.count == 64
                && resolution.packedUploadSHA256.count == 64
                && resolution.validationReferenceSHA256.count == 64
        });
        XCTAssertEqual(finalState, .idle);
        Self.printQualificationReport(report, device: device);
        #else
        XCTFail("The generated IvratoEngine module is unavailable.");
        #endif
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Protocol Tests - Recovers Physical Calibration Sheet.
    ///
    /// Runs the flash-blocked feeder discharge independently so an interrupted
    /// qualification can release a retained calibration sheet.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRecoversPhysicalCalibrationSheetWhenEnabled() async throws {
        guard ProcessInfo.processInfo.environment[
            "IVRATO_Z300_HARDWARE_CALIBRATION_SHEET_RECOVERY"
        ] == "1" else {
            throw XCTSkip(
                "Run the hardware:z300-calibration-sheet-recovery workspace script."
            );
        }

        let transport = IOUSBHostPlustekEPhotoZ300Transport();
        let devices = try await transport.discover();
        let device = try XCTUnwrap(devices.first { device in
            device.variant == .m21u
        });
        let controller = PlustekEPhotoZ300SessionController(
            transport: transport
        );
        let discharge = try await controller.run(
            on: device,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(
                    on: connection
                );
            },
            operation: { connection in
                return try await PlustekEPhotoZ300M21CalibrationProtocol
                    .recoverCalibrationSheet(on: connection);
            }
        );
        let finalState = await controller.state;

        XCTAssertEqual(finalState, .idle);
        print(
            "Z300 calibration sheet recovery: states="
                + Self.hexadecimalStatuses(
                    discharge.movementStatusTransitions
                )
                + " polls=\(discharge.movementPollCount)"
                + " elapsedMs=\(discharge.movementElapsedMilliseconds)"
                + " settled="
                + String(format: "%02X", discharge.settledStatus)
        );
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

    private static func sha256(_ data: Data) -> String {
        return SHA256.hash(data: data).map { byte in
            String(format: "%02x", byte)
        }.joined();
    }

    private static func hexadecimalStatuses(_ statuses: [UInt8]) -> String {
        return statuses.map { status in
            String(format: "%02X", status)
        }.joined(separator: "->");
    }

    private static func assertFinalArtifactSynchronization(
        in transfers: [PlustekEPhotoZ300USBControlTransfer]
    ) throws {
        let descriptor = Data([
            0x00, 0x40, 0x01, 0x10,
            0xd8, 0xf2, 0x00, 0x00,
        ]);
        let uploadIndex = try XCTUnwrap(
            transfers.lastIndex { transfer in
                transfer.direction == .hostToDevice
                    && transfer.value == 0x0082
                    && transfer.index == 0x0001
                    && transfer.payload == descriptor
            }
        );
        XCTAssertGreaterThanOrEqual(uploadIndex, 2);
        XCTAssertGreaterThan(transfers.count, uploadIndex + 5);
        Self.assertRead(
            transfers[uploadIndex - 2],
            value: 0x018e,
            index: 0x0022
        );
        Self.assertRead(
            transfers[uploadIndex - 1],
            value: 0x018e,
            index: 0x0122
        );
        Self.assertRead(
            transfers[uploadIndex + 1],
            value: 0x008e,
            index: 0x0018
        );
        Self.assertRead(
            transfers[uploadIndex + 2],
            value: 0x018e,
            index: 0x0122
        );
        Self.assertRead(
            transfers[uploadIndex + 3],
            value: 0x018e,
            index: 0x0022
        );
        Self.assertRead(
            transfers[uploadIndex + 4],
            value: 0x018e,
            index: 0x0122
        );
        XCTAssertEqual(transfers[uploadIndex + 5].direction, .hostToDevice);
        XCTAssertEqual(transfers[uploadIndex + 5].value, 0x0083);
        XCTAssertEqual(
            transfers[uploadIndex + 5].payload,
            Data([
                0x3b, 0xfe, 0x01, 0x22, 0x04, 0x42, 0x05, 0x48,
                0x3d, 0x00, 0x3e, 0x08, 0x3f, 0xb6, 0xa6, 0x00,
                0xa7, 0x00, 0xa8, 0x00, 0xa9, 0x00, 0x02, 0x18,
                0xae, 0x00, 0xaf, 0xff,
            ])
        );
    }

    private static func assertObservedSheetDischargeWriteOrder(
        in events: [FakeM21CalibrationWriteEvent]
    ) throws {
        let registerBlock = Data([
            0x3b, 0xfe, 0x01, 0x22, 0x04, 0x42, 0x05, 0x48,
            0x3d, 0x00, 0x3e, 0x08, 0x3f, 0xb6, 0xa6, 0x00,
            0xa7, 0x00, 0xa8, 0x00, 0xa9, 0x00, 0x02, 0x18,
            0xae, 0x00, 0xaf, 0xff,
        ]);
        let timingTable = PlustekEPhotoZ300M21CalibrationStaticProfile
            .sheetDischargeTimingTable();
        let startIndex = try XCTUnwrap(
            events.lastIndex(of: .control(
                value: 0x0083,
                index: 0,
                payload: registerBlock
            ))
        );
        let expected: [FakeM21CalibrationWriteEvent] = [
            .control(value: 0x0083, index: 0, payload: registerBlock),
            .control(
                value: 0x0082,
                index: 1,
                payload: Data([0x00, 0xc0, 0x00, 0x10, 0x00, 0x02, 0x00, 0x00])
            ),
            .bulk(timingTable),
            .control(
                value: 0x0082,
                index: 1,
                payload: Data([0x00, 0x00, 0x01, 0x10, 0x00, 0x02, 0x00, 0x00])
            ),
            .bulk(timingTable),
            .control(value: 0x0083, index: 0, payload: Data([0x0f, 0x01])),
            .control(value: 0x0083, index: 0, payload: Data([0x03, 0x00])),
            .control(value: 0x0083, index: 0, payload: Data([0x3a, 0x00])),
            .control(value: 0x0083, index: 0, payload: Data([0x35, 0x0f])),
            .control(value: 0x0083, index: 0, payload: Data([0x3a, 0x00])),
            .control(value: 0x0083, index: 0, payload: Data([0x35, 0x0f])),
            .control(value: 0x0083, index: 0, payload: Data([0x32, 0x02])),
        ];
        let endIndex = startIndex + expected.count;
        XCTAssertLessThanOrEqual(endIndex, events.count);
        guard endIndex <= events.count else {
            return;
        }
        XCTAssertEqual(Array(events[startIndex..<endIndex]), expected);
    }

    private static func assertAppliesCompletionStateAfterMovementStops(
        in events: [FakeM21CalibrationControlEvent]
    ) throws {
        let movementStart = FakeM21CalibrationControlEvent.write(
            value: 0x0083,
            index: 0,
            payload: Data([0x0f, 0x01])
        );
        let startIndex = try XCTUnwrap(events.lastIndex(of: movementStart));
        let expected: [FakeM21CalibrationControlEvent] = [
            movementStart,
            .read(value: 0x018e, index: 0x0122),
            .read(value: 0x018e, index: 0x0122),
            .read(value: 0x018e, index: 0x0122),
            .read(value: 0x018e, index: 0x0122),
            .write(value: 0x0083, index: 0, payload: Data([0x03, 0x00])),
            .write(value: 0x0083, index: 0, payload: Data([0x3a, 0x00])),
            .write(value: 0x0083, index: 0, payload: Data([0x35, 0x0f])),
            .write(value: 0x0083, index: 0, payload: Data([0x3a, 0x00])),
            .write(value: 0x0083, index: 0, payload: Data([0x35, 0x0f])),
            .write(value: 0x0083, index: 0, payload: Data([0x32, 0x02])),
            .read(value: 0x018e, index: 0x0122),
        ];
        let endIndex = startIndex + expected.count;
        XCTAssertLessThanOrEqual(endIndex, events.count);
        guard endIndex <= events.count else {
            return;
        }
        XCTAssertEqual(Array(events[startIndex..<endIndex]), expected);
    }

    private static func assertRead(
        _ transfer: PlustekEPhotoZ300USBControlTransfer,
        value: UInt16,
        index: UInt16
    ) {
        XCTAssertEqual(transfer.direction, .deviceToHost);
        XCTAssertEqual(transfer.value, value);
        XCTAssertEqual(transfer.index, index);
    }

    #if os(macOS) && canImport(IvratoEngine)
    private static func printQualificationReport(
        _ report: PlustekEPhotoZ300M21CalibrationDryRunReport,
        device: PlustekEPhotoZ300USBDevice
    ) {
        let vendorIdentifier = String(
            format: "%04X",
            device.vendorIdentifier
        );
        let productIdentifier = String(
            format: "%04X",
            device.productIdentifier
        );
        print(
            "Z300 calibration dry run: vendor=\(vendorIdentifier) "
                + "product=\(productIdentifier) "
                + "resolutions=\(report.resolutions.count) "
                + "dischargeStates="
                + Self.hexadecimalStatuses(
                    report.discharge.movementStatusTransitions
                )
                + " polls=\(report.discharge.movementPollCount)"
                + " elapsedMs=\(report.discharge.movementElapsedMilliseconds)"
                + " settled="
                + String(format: "%02X", report.discharge.settledStatus)
        );
        for resolution in report.resolutions {
            print(
                "dpi=\(resolution.resolutionDotsPerInch) "
                    + "opticalBlackBytes=\(resolution.opticalBlackReferenceLength) "
                    + "whiteBytes=\(resolution.whiteReferenceLength) "
                    + "darkBytes=\(resolution.darkReferenceLength) "
                    + "validationBytes=\(resolution.validationReferenceLength) "
                    + "tableBytes=\(resolution.tableLength) "
                    + "packedBytes=\(resolution.packedUploadLength) "
                    + "tableSHA256=\(resolution.tableSHA256) "
                    + "packedSHA256=\(resolution.packedUploadSHA256) "
                    + "validationSHA256=\(resolution.validationReferenceSHA256)"
            );
        }
    }

    private static func printValidationQuiescenceReport(
        _ quiescence: PlustekEPhotoZ300M21ValidationQuiescenceReport
    ) {
        print(
            "dpi=\(quiescence.resolutionDotsPerInch) "
                + "validationStopData=\(!quiescence.finalDataEnabled) "
                + "validationStopMotor=\(!quiescence.finalMotorEnabled) "
                + "dataPolls=\(quiescence.dataPollCount) "
                + "motorPolls=\(quiescence.motorPollCount) "
                + "elapsedMs=\(quiescence.elapsedMilliseconds)"
        );
        for phase in quiescence.phases {
            print(
                "validationPhase=\(phase.phase.rawValue) "
                    + "initialEnabled=\(phase.initialEnabled) "
                    + "finalEnabled=\(phase.finalEnabled) "
                    + "polls=\(phase.pollCount) "
                    + "settled=\(phase.settleApplied) "
                    + "elapsedMs=\(phase.elapsedMilliseconds)"
            );
        }
        fflush(stdout);
    }
    #endif
}

#if canImport(IvratoEngine)
///
/// Rust M21 Calibration Engine.
///
/// Adapts the generated UniFFI surface to the native acquisition protocol so
/// calibration math stays in the portable Ivrato engine.
///
/// - Since: 1.0.0
///
private struct RustM21CalibrationEngine: PlustekEPhotoZ300M21CalibrationEngine {
    fileprivate func opticalBlackOffsets(
        lowerReference: Data,
        upperReference: Data,
        darkTargetPasses: UInt8
    ) throws -> [UInt16] {
        return try deriveZ300OpticalBlackOffsets(
            lowerReference: lowerReference,
            upperReference: upperReference,
            darkTargetPasses: darkTargetPasses
        );
    }

    fileprivate func whiteGains(reference: Data) throws -> [UInt16] {
        return try deriveZ300WhiteGains(whiteReference: reference);
    }

    fileprivate func build(
        input: PlustekEPhotoZ300M21CalibrationBuildInput
    ) throws -> PlustekEPhotoZ300M21CalibrationBuildArtifact {
        let artifact = try buildZ300CalibrationArtifact(
            resolution: Self.engineResolution(input.resolution),
            opticalBlackLowerReference: input.opticalBlackLowerReference,
            opticalBlackUpperReference: input.opticalBlackUpperReference,
            whiteReference: input.whiteReference,
            darkReferences: input.darkReferences
        );
        return PlustekEPhotoZ300M21CalibrationBuildArtifact(
            channelOffsets: artifact.header.channelOffsets,
            channelGains: artifact.header.channelGains,
            flashAddress: artifact.flashAddress,
            flashCapacity: artifact.flashCapacity,
            flashSectorCount: artifact.flashSectorCount,
            tableData: artifact.tableData,
            packedUpload: artifact.packedUpload
        );
    }

    private static func engineResolution(
        _ resolution: PlustekEPhotoZ300ScanResolution
    ) -> Z300ScanResolution {
        switch resolution {
            case .dotsPerInch300: do {
                return .dpi300;
            }

            case .dotsPerInch600: do {
                return .dpi600;
            }
        }
    }
}
#endif

///
/// Fake M21 Calibration Engine.
///
/// Supplies deterministic staged values and generated artifact geometry while
/// protocol tests focus on native transfer ordering and safety.
///
/// - Since: 1.0.0
///
private struct FakeM21CalibrationEngine: PlustekEPhotoZ300M21CalibrationEngine {
    fileprivate func opticalBlackOffsets(
        lowerReference: Data,
        upperReference: Data,
        darkTargetPasses: UInt8
    ) throws -> [UInt16] {
        guard !lowerReference.isEmpty,
              !upperReference.isEmpty else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
        }
        if darkTargetPasses == 1 {
            return [279, 293, 298];
        }
        if lowerReference.first == 1 || lowerReference.first == 22 {
            return [295, 302, 308];
        }

        return [281, 297, 302];
    }

    fileprivate func whiteGains(reference: Data) throws -> [UInt16] {
        guard !reference.isEmpty else {
            throw PlustekEPhotoZ300M21CalibrationProtocolError.invalidEngineResult;
        }

        return [42, 19, 18];
    }

    fileprivate func build(
        input: PlustekEPhotoZ300M21CalibrationBuildInput
    ) throws -> PlustekEPhotoZ300M21CalibrationBuildArtifact {
        switch input.resolution {
            case .dotsPerInch300: do {
                return PlustekEPhotoZ300M21CalibrationBuildArtifact(
                    channelOffsets: [277, 289, 294],
                    channelGains: [42, 19, 18],
                    flashAddress: 0x0002_0000,
                    flashCapacity: 32_768,
                    flashSectorCount: 8,
                    tableData: Data(repeating: 0x30, count: 30_632),
                    packedUpload: Data(repeating: 0x31, count: 31_080)
                );
            }

            case .dotsPerInch600: do {
                return PlustekEPhotoZ300M21CalibrationBuildArtifact(
                    channelOffsets: [278, 285, 293],
                    channelGains: [42, 19, 18],
                    flashAddress: 0x0003_0000,
                    flashCapacity: 65_536,
                    flashSectorCount: 16,
                    tableData: Data(repeating: 0x60, count: 61_232),
                    packedUpload: Data(repeating: 0x61, count: 62_168)
                );
            }
        }
    }
}

///
/// Fake M21 Calibration Connection Snapshot.
///
/// Retains transfer metadata only so tests can inspect safety and lifecycle
/// behavior without retaining synthetic sensor payloads.
///
/// - Since: 1.0.0
///
private struct FakeM21CalibrationConnectionSnapshot: Sendable {
    fileprivate let controlTransfers: [PlustekEPhotoZ300USBControlTransfer];
    fileprivate let writeEvents: [FakeM21CalibrationWriteEvent];
    fileprivate let controlEvents: [FakeM21CalibrationControlEvent];
    fileprivate let bulkReadCount: Int;
    fileprivate let bulkWriteLengths: [Int];
    fileprivate let isClosed: Bool;
    fileprivate let calibrationSheetDocumentPreflightReadCount: Int;
    fileprivate let calibrationSheetCoverReadCount: Int;
    fileprivate let hostWritePrecededCalibrationSheet: Bool;
    fileprivate let validationDataRegisterReadCount: Int;
    fileprivate let validationMotorRegisterReadCount: Int;
}

private enum FakeM21CalibrationWriteEvent: Equatable, Sendable {
    case control(value: UInt16, index: UInt16, payload: Data);
    case bulk(Data);
}

private enum FakeM21CalibrationControlEvent: Equatable, Sendable {
    case read(value: UInt16, index: UInt16);
    case write(value: UInt16, index: UInt16, payload: Data);
}

private actor FakeM21CalibrationDelayRecorder {
    private var recordedValues: [UInt64] = [];

    fileprivate func record(_ nanoseconds: UInt64) {
        recordedValues.append(nanoseconds);
    }

    fileprivate func values() -> [UInt64] {
        return recordedValues;
    }
}

///
/// Fake M21 Calibration Start Authorization.
///
/// Lets a test observe the exact point at which the driver requests a user
/// decision while holding the operation until the test explicitly authorizes.
///
/// - Since: 1.0.0
///
private actor FakeM21CalibrationStartAuthorization {
    private var isRequested: Bool = false;
    private var isAuthorized: Bool = false;
    private var authorizationContinuation: CheckedContinuation<Void, Error>?;
    private var requestContinuations: [CheckedContinuation<Void, Never>] = [];

    ///
    /// Fake M21 Calibration Start Authorization - Wait.
    ///
    /// Announces the authorization request, then suspends calibration.
    ///
    /// - Throws: A test-supplied authorization error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func wait() async throws {
        isRequested = true;
        for requestContinuation in requestContinuations {
            requestContinuation.resume();
        }
        requestContinuations.removeAll();

        if isAuthorized {
            return;
        }

        try await withCheckedThrowingContinuation { continuation in
            authorizationContinuation = continuation;
        };
    }

    ///
    /// Fake M21 Calibration Start Authorization - Wait Until Requested.
    ///
    /// Suspends the assertion path until the driver reaches its user gate.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func waitUntilRequested() async {
        if isRequested {
            return;
        }

        await withCheckedContinuation { continuation in
            requestContinuations.append(continuation);
        };
    }

    ///
    /// Fake M21 Calibration Start Authorization - Authorize.
    ///
    /// Releases the driver so the test can verify movement starts afterward.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func authorize() {
        isAuthorized = true;
        if let authorizationContinuation {
            authorizationContinuation.resume();
        }
        authorizationContinuation = nil;
    }
}

private struct FakeM21CalibrationQuiescenceObservation: Sendable {
    fileprivate let report: PlustekEPhotoZ300M21ValidationQuiescenceReport;
    fileprivate let beforeDischarge: Bool;
}

private actor FakeM21CalibrationQuiescenceRecorder {
    private var recordedValues: [FakeM21CalibrationQuiescenceObservation] = [];

    fileprivate func record(
        _ report: PlustekEPhotoZ300M21ValidationQuiescenceReport,
        beforeDischarge: Bool
    ) {
        recordedValues.append(
            FakeM21CalibrationQuiescenceObservation(
                report: report,
                beforeDischarge: beforeDischarge
            )
        );
    }

    fileprivate func values() -> [FakeM21CalibrationQuiescenceObservation] {
        return recordedValues;
    }
}

///
/// Fake M21 Calibration Connection.
///
/// Simulates terminal sensor states and controller transfers for both dry-run
/// resolutions while recording only operation metadata.
///
/// - Since: 1.0.0
///
private actor FakeM21CalibrationConnection: PlustekEPhotoZ300USBConnection {
    private static let acquisitionStartStatuses: [UInt8] = [
        0xb5, 0xb5, 0xb5, 0xb5, 0xb5, 0xa1, 0xa5,
        0xb5, 0xb5, 0xb5, 0xb5, 0xb5, 0xa1, 0xa5,
    ];

    private var acquisitionIndex: Int = 0;
    private var acquisitionIsActive: Bool = false;
    private var controlTransfers: [PlustekEPhotoZ300USBControlTransfer] = [];
    private var writeEvents: [FakeM21CalibrationWriteEvent] = [];
    private var controlEvents: [FakeM21CalibrationControlEvent] = [];
    private var bulkReadCount: Int = 0;
    private var bulkWriteLengths: [Int] = [];
    private var isClosed: Bool = false;
    private var calibrationDischargeIsArmed: Bool = false;
    private var calibrationDischargeHasStarted: Bool = false;
    private var calibrationCompletionStateIsApplied: Bool = false;
    private var calibrationDischargeStatusIndex: Int = 0;
    private var validationQuiescenceIsActive: Bool = false;
    private var validationDataStatusReadCount: Int = 0;
    private var validationMotorStatusReadCount: Int = 0;
    private var validationDataRegisterReadCount: Int = 0;
    private var validationMotorRegisterReadCount: Int = 0;
    private var calibrationSheetDocumentStatusIndex: Int = 0;
    private var calibrationSheetDocumentPreflightReadCount: Int = 0;
    private var calibrationSheetDocumentPresentReadStreak: Int = 0;
    private var calibrationSheetCoverStatusIndex: Int = 0;
    private var calibrationSheetCoverReadCount: Int = 0;
    private var calibrationSheetDocumentIsPresent: Bool = false;
    private var calibrationSheetPreflightIsComplete: Bool = false;
    private var calibrationSheetLoadHasStarted: Bool = false;
    private var hostWritePrecededCalibrationSheet: Bool = false;
    private let preflightDocumentStatuses: [UInt8];
    private let coverStatuses: [UInt8];
    private let idleDocumentStatus: UInt8;
    private let validationRemainsActive: Bool;
    private let validationMotorRemainsActive: Bool;

    fileprivate init(
        preflightDocumentStatuses: [UInt8] = [0xd8, 0xd0],
        coverStatuses: [UInt8] = [0xfc],
        idleDocumentStatus: UInt8 = 0xf0,
        validationRemainsActive: Bool = false,
        validationMotorRemainsActive: Bool = false
    ) {
        self.preflightDocumentStatuses = preflightDocumentStatuses;
        self.coverStatuses = coverStatuses;
        self.idleDocumentStatus = idleDocumentStatus;
        self.validationRemainsActive = validationRemainsActive;
        self.validationMotorRemainsActive = validationMotorRemainsActive;
    }

    ///
    /// Fake M21 Calibration Connection - Set Calibration Sheet Present.
    ///
    /// Changes the stable sensor result after initial detection so tests can
    /// model removal or displacement during the user confirmation pause.
    ///
    /// - Parameter isPresent: Whether the entrance sensor still sees the sheet.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func setCalibrationSheetPresent(_ isPresent: Bool) {
        calibrationSheetDocumentIsPresent = isPresent;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        controlTransfers.append(transfer);
        if transfer.direction == .hostToDevice {
            writeEvents.append(.control(
                value: transfer.value,
                index: transfer.index,
                payload: transfer.payload
            ));
            controlEvents.append(.write(
                value: transfer.value,
                index: transfer.index,
                payload: transfer.payload
            ));
        } else {
            controlEvents.append(.read(
                value: transfer.value,
                index: transfer.index
            ));
        }
        if transfer.direction == .hostToDevice,
           !calibrationSheetIsReady {
            hostWritePrecededCalibrationSheet = true;
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload.count == 28,
           transfer.payload.starts(with: [0x3b, 0xfe]) {
            calibrationDischargeIsArmed = true;
            validationQuiescenceIsActive = false;
            return Data();
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload == Data([0x0f, 0x01]) {
            if calibrationDischargeIsArmed {
                calibrationDischargeHasStarted = true;
            } else {
                calibrationSheetLoadHasStarted = true;
            }
            return Data();
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload == Data([0x32, 0x02]),
           calibrationDischargeHasStarted {
            calibrationCompletionStateIsApplied = true;
            return Data();
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload == Data([0x01, 0x03]) {
            acquisitionIndex += 1;
            acquisitionIsActive = true;
            validationQuiescenceIsActive = false;
            return Data();
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload.count == 2,
           transfer.payload[0] == 0x01,
           transfer.payload[1] == 0x02 {
            acquisitionIsActive = false;
            return Data();
        }
        if transfer.direction == .hostToDevice,
           transfer.value == 0x0083,
           transfer.payload == Data([0x01, 0x22]) {
            acquisitionIsActive = false;
            validationQuiescenceIsActive = true;
            validationDataStatusReadCount = 0;
            validationMotorStatusReadCount = 0;
            return Data();
        }
        guard transfer.direction == .deviceToHost else {
            return Data();
        }
        if transfer.value == 0x008e,
           transfer.index == 0x3222 {
            let statusIndex = min(
                calibrationSheetCoverStatusIndex,
                coverStatuses.count - 1
            );
            let status = coverStatuses[statusIndex];
            calibrationSheetCoverStatusIndex += 1;
            calibrationSheetCoverReadCount += 1;
            return Data([status, 0x55]);
        }
        if transfer.value == 0x018e,
           transfer.index == 0x0122 {
            if validationQuiescenceIsActive {
                validationMotorRegisterReadCount += 1;
                if validationRemainsActive
                    || validationMotorRemainsActive {
                    return Data([0xd5, 0x55]);
                }
                let statusReadCount = validationMotorStatusReadCount;
                validationMotorStatusReadCount += 1;
                let status: UInt8 = statusReadCount == 0
                    ? 0xd5
                    : 0xd4;
                if validationDataStatusReadCount >= 4,
                   validationMotorStatusReadCount >= 4 {
                    validationQuiescenceIsActive = false;
                }
                return Data([status, 0x55]);
            }
            guard acquisitionIsActive,
                  acquisitionIndex > 0,
                  acquisitionIndex <= Self.acquisitionStartStatuses.count else {
                if calibrationDischargeHasStarted {
                    let statuses: [UInt8] = [0xd5, 0xdd, 0xfd, 0xfc];
                    guard calibrationDischargeStatusIndex < statuses.count else {
                        return Data([
                            calibrationCompletionStateIsApplied ? 0xf8 : 0xfc,
                            0x55,
                        ]);
                    }
                    let statusIndex = calibrationDischargeStatusIndex;
                    calibrationDischargeStatusIndex += 1;
                    return Data([statuses[statusIndex], 0x55]);
                }
                if !calibrationSheetLoadHasStarted {
                    if calibrationSheetPreflightIsComplete {
                        let status: UInt8 = calibrationSheetDocumentIsPresent
                            ? 0xd0
                            : 0xd8;
                        return Data([status, 0x55]);
                    }
                    let statusIndex = min(
                        calibrationSheetDocumentStatusIndex,
                        preflightDocumentStatuses.count - 1
                    );
                    let status = preflightDocumentStatuses[statusIndex];
                    calibrationSheetDocumentStatusIndex += 1;
                    calibrationSheetDocumentPreflightReadCount += 1;
                    calibrationSheetDocumentIsPresent = status & 0x08 == 0;
                    if calibrationSheetDocumentIsPresent {
                        calibrationSheetDocumentPresentReadStreak += 1;
                    } else {
                        calibrationSheetDocumentPresentReadStreak = 0;
                    }
                    calibrationSheetPreflightIsComplete =
                        calibrationSheetDocumentPresentReadStreak >= 2;
                    return Data([status, 0x55]);
                }
                return Data([idleDocumentStatus, 0x55]);
            }

            return Data([
                Self.acquisitionStartStatuses[acquisitionIndex - 1],
                0x55,
            ]);
        }
        if transfer.value == 0x018e,
           transfer.index == 0x0022 {
            if validationQuiescenceIsActive {
                validationDataRegisterReadCount += 1;
                if validationRemainsActive {
                    return Data([0x31, 0x55]);
                }
                let statusReadCount = validationDataStatusReadCount;
                validationDataStatusReadCount += 1;
                let status: UInt8 = statusReadCount == 0
                    ? 0x31
                    : 0x30;
                return Data([status, 0x55]);
            }
            return Data([0x30, 0x55]);
        }
        if transfer.value == 0x008e,
           transfer.index == 0x0018 {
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
        return Data(
            repeating: UInt8(truncatingIfNeeded: bulkReadCount),
            count: length
        );
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        bulkWriteLengths.append(data.count);
        writeEvents.append(.bulk(data));
    }

    fileprivate func close() async {
        isClosed = true;
    }

    fileprivate func snapshot() -> FakeM21CalibrationConnectionSnapshot {
        return FakeM21CalibrationConnectionSnapshot(
            controlTransfers: controlTransfers,
            writeEvents: writeEvents,
            controlEvents: controlEvents,
            bulkReadCount: bulkReadCount,
            bulkWriteLengths: bulkWriteLengths,
            isClosed: isClosed,
            calibrationSheetDocumentPreflightReadCount: calibrationSheetDocumentPreflightReadCount,
            calibrationSheetCoverReadCount: calibrationSheetCoverReadCount,
            hostWritePrecededCalibrationSheet: hostWritePrecededCalibrationSheet,
            validationDataRegisterReadCount: validationDataRegisterReadCount,
            validationMotorRegisterReadCount: validationMotorRegisterReadCount
        );
    }

    private var calibrationSheetIsReady: Bool {
        return calibrationSheetPreflightIsComplete;
    }
}

///
/// Fake M21 Calibration Transport.
///
/// Returns one deterministic fake connection to the shared session controller.
///
/// - Since: 1.0.0
///
private struct FakeM21CalibrationTransport: PlustekEPhotoZ300USBTransport {
    fileprivate let connection: FakeM21CalibrationConnection;

    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return [];
    }

    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        return connection;
    }
}
