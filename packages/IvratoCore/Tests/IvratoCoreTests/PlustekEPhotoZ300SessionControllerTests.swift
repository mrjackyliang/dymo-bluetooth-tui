import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// Plustek ePhoto Z300 Session Controller Tests.
///
/// Exercises lifecycle cleanup through a fake USB boundary without touching
/// physical hardware.
///
/// - Since: 1.0.0
///
internal final class PlustekEPhotoZ300SessionControllerTests: XCTestCase {
    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Retains Ready Session.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRetainsReadySessionUntilDeactivation() async throws {
        let connection = FakeZ300Connection();
        let initializationRecorder = FakeZ300InitializationRecorder();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );
        let initialization: PlustekEPhotoZ300SessionController.Initialization = { _ in
            await initializationRecorder.record();
        };

        try await controller.activate(
            on: Self.device,
            initialization: initialization
        );
        try await controller.activate(
            on: Self.device,
            initialization: initialization
        );
        let result = try await controller.perform(
            on: Self.device,
            initialization: initialization,
            operation: { _ in "finished" }
        );

        let readyState = await controller.state;
        let isClosedWhileReady = await connection.isClosed();
        let initializationCount = await initializationRecorder.count();
        let transfersWhileReady = await connection.controlTransfers();
        XCTAssertEqual(result, "finished");
        XCTAssertEqual(readyState, .ready);
        XCTAssertFalse(isClosedWhileReady);
        XCTAssertEqual(initializationCount, 1);
        XCTAssertTrue(transfersWhileReady.isEmpty);

        try await controller.deactivate();

        let idleState = await controller.state;
        let isClosedAfterDeactivation = await connection.isClosed();
        let transfersAfterDeactivation = await connection.controlTransfers();
        XCTAssertEqual(transfersAfterDeactivation, Self.cleanupTransfers);
        XCTAssertTrue(isClosedAfterDeactivation);
        XCTAssertEqual(idleState, .idle);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Reopens Stale Session.
    ///
    /// A power cycle can leave application state ready while the claimed USB
    /// interface is dead. Reconciliation must close that stale interface and
    /// initialize a newly opened connection.
    ///
    /// - Since: 1.0.0
    ///
    internal func testReopensSessionAfterLivenessFailure() async throws {
        let staleConnection = FakeZ300Connection();
        let replacementConnection = FakeZ300Connection();
        let initializationRecorder = FakeZ300InitializationRecorder();
        let transport = SequencedFakeZ300Transport(
            connections: [staleConnection, replacementConnection]
        );
        let controller = PlustekEPhotoZ300SessionController(transport: transport);
        let initialization: PlustekEPhotoZ300SessionController.Initialization = { _ in
            await initializationRecorder.record();
        };

        try await controller.activate(
            on: Self.device,
            initialization: initialization
        );
        try await controller.reconcile(
            on: Self.device,
            initialization: initialization,
            livenessCheck: { _ in
                throw FakeZ300Error.livenessFailed;
            }
        );

        let state = await controller.state;
        let staleConnectionIsClosed = await staleConnection.isClosed();
        let replacementConnectionIsClosed = await replacementConnection.isClosed();
        let initializationCount = await initializationRecorder.count();
        XCTAssertEqual(state, .ready);
        XCTAssertTrue(staleConnectionIsClosed);
        XCTAssertFalse(replacementConnectionIsClosed);
        XCTAssertEqual(initializationCount, 2);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Invalidates Missing Session.
    ///
    /// Confirmed USB removal releases only local state because disconnected
    /// hardware cannot receive the ordinary cleanup sequence.
    ///
    /// - Since: 1.0.0
    ///
    internal func testInvalidatesSessionWhenDeviceIsMissing() async throws {
        let connection = FakeZ300Connection();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );

        try await controller.activate(
            on: Self.device,
            initialization: { _ in }
        );
        await controller.invalidateDisconnectedSession();

        let state = await controller.state;
        let isClosed = await connection.isClosed();
        let transfers = await connection.controlTransfers();
        XCTAssertEqual(state, .idle);
        XCTAssertTrue(isClosed);
        XCTAssertTrue(transfers.isEmpty);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Restores Ready Session.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRestoresReadySessionAfterOperationError() async throws {
        let connection = FakeZ300Connection();
        let initializationRecorder = FakeZ300InitializationRecorder();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );
        let initialization: PlustekEPhotoZ300SessionController.Initialization = { _ in
            await initializationRecorder.record();
        };

        do {
            let _: String = try await controller.perform(
                on: Self.device,
                initialization: initialization,
                operation: { _ in throw FakeZ300Error.operationFailed }
            );
            XCTFail("Expected operation failure.");
        } catch {
            XCTAssertEqual(error as? FakeZ300Error, .operationFailed);
        }

        let readyState = await controller.state;
        let isClosedWhileReady = await connection.isClosed();
        let initializationCount = await initializationRecorder.count();
        let transfersAfterRestoration = await connection.controlTransfers();
        XCTAssertEqual(readyState, .ready);
        XCTAssertFalse(isClosedWhileReady);
        XCTAssertEqual(initializationCount, 2);
        XCTAssertEqual(transfersAfterRestoration, Self.cleanupTransfers);

        try await controller.deactivate();

        let isClosedAfterDeactivation = await connection.isClosed();
        let transfersAfterDeactivation = await connection.controlTransfers();
        XCTAssertTrue(isClosedAfterDeactivation);
        XCTAssertEqual(
            transfersAfterDeactivation,
            Self.cleanupTransfers + Self.cleanupTransfers
        );
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Restores Ready Session After Cancellation.
    ///
    /// Cancellation belongs to the requested scan only. Recovery must run in a
    /// fresh task so its initialization delays do not inherit cancellation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRestoresReadySessionAfterCancellation() async throws {
        let connection = FakeZ300Connection();
        let initializationRecorder = FakeZ300InitializationRecorder();
        let operationGate = FakeZ300CancellationGate();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );
        let initialization: PlustekEPhotoZ300SessionController.Initialization = { _ in
            try Task.checkCancellation();
            await initializationRecorder.record();
        };

        try await controller.activate(
            on: Self.device,
            initialization: initialization
        );
        let operationTask = Task {
            return try await controller.perform(
                on: Self.device,
                initialization: initialization,
                operation: { _ in
                    await operationGate.markStarted();
                    try await Task.sleep(nanoseconds: 10_000_000_000);
                    return "unreachable";
                }
            );
        };
        await operationGate.waitUntilStarted();
        operationTask.cancel();

        do {
            _ = try await operationTask.value;
            XCTFail("Expected cancellation.");
        } catch {
            XCTAssertTrue(error is CancellationError);
        }

        let readyState = await controller.state;
        let isClosedWhileReady = await connection.isClosed();
        let initializationCount = await initializationRecorder.count();
        let transfersAfterRestoration = await connection.controlTransfers();
        XCTAssertEqual(readyState, .ready);
        XCTAssertFalse(isClosedWhileReady);
        XCTAssertEqual(initializationCount, 2);
        XCTAssertEqual(transfersAfterRestoration, Self.cleanupTransfers);

        try await controller.deactivate();
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Cleans Up Success.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCleansUpSuccessfulOperation() async throws {
        let connection = FakeZ300Connection();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );

        let result = try await controller.run(
            on: Self.device,
            initialization: { _ in },
            operation: { _ in "finished" }
        );

        let transfers = await connection.controlTransfers();
        let isClosed = await connection.isClosed();
        let state = await controller.state;
        XCTAssertEqual(result, "finished");
        XCTAssertEqual(transfers, Self.cleanupTransfers);
        XCTAssertTrue(isClosed);
        XCTAssertEqual(state, .idle);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Cleans Up Operation Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCleansUpOperationError() async throws {
        let connection = FakeZ300Connection();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );

        do {
            let _: String = try await controller.run(
                on: Self.device,
                initialization: { _ in },
                operation: { _ in throw FakeZ300Error.operationFailed }
            );
            XCTFail("Expected operation failure.");
        } catch {
            XCTAssertEqual(error as? FakeZ300Error, .operationFailed);
        }

        let transfers = await connection.controlTransfers();
        let isClosed = await connection.isClosed();
        let state = await controller.state;
        XCTAssertEqual(transfers, Self.cleanupTransfers);
        XCTAssertTrue(isClosed);
        XCTAssertEqual(state, .idle);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Cleans Up Initialization Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCleansUpInitializationError() async throws {
        let connection = FakeZ300Connection();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );

        do {
            let _: String = try await controller.run(
                on: Self.device,
                initialization: { _ in throw FakeZ300Error.initializationFailed },
                operation: { _ in "unreachable" }
            );
            XCTFail("Expected initialization failure.");
        } catch {
            XCTAssertEqual(error as? FakeZ300Error, .initializationFailed);
        }

        let transfers = await connection.controlTransfers();
        let isClosed = await connection.isClosed();
        let state = await controller.state;
        XCTAssertEqual(transfers, Self.cleanupTransfers);
        XCTAssertTrue(isClosed);
        XCTAssertEqual(state, .idle);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Cleans Up Cancellation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCleansUpCancellation() async throws {
        let connection = FakeZ300Connection();
        let controller = PlustekEPhotoZ300SessionController(
            transport: FakeZ300Transport(connection: connection)
        );

        do {
            let _: String = try await controller.run(
                on: Self.device,
                initialization: { _ in },
                operation: { _ in throw CancellationError() }
            );
            XCTFail("Expected cancellation.");
        } catch {
            XCTAssertTrue(error is CancellationError);
        }

        let transfers = await connection.controlTransfers();
        let isClosed = await connection.isClosed();
        let state = await controller.state;
        XCTAssertEqual(transfers, Self.cleanupTransfers);
        XCTAssertTrue(isClosed);
        XCTAssertEqual(state, .idle);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller Tests - Requires Recovery.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRequiresRecoveryAfterCleanupFailure() async throws {
        let failedConnection = FakeZ300Connection(failingControlTransferIndex: 2);
        let recoveryConnection = FakeZ300Connection();
        let transport = SequencedFakeZ300Transport(
            connections: [failedConnection, recoveryConnection]
        );
        let controller = PlustekEPhotoZ300SessionController(transport: transport);

        do {
            let _: String = try await controller.run(
                on: Self.device,
                initialization: { _ in },
                operation: { _ in "finished" }
            );
            XCTFail("Expected cleanup failure.");
        } catch {
            guard case .cleanupFailed = error as? PlustekEPhotoZ300SessionError else {
                XCTFail("Unexpected error: \(error)");
                return;
            }
        }

        let failedState = await controller.state;
        let failedConnectionIsClosed = await failedConnection.isClosed();
        XCTAssertEqual(failedState, .recoveryRequired);
        XCTAssertTrue(failedConnectionIsClosed);

        try await controller.recover(Self.device);

        let recoveryTransfers = await recoveryConnection.controlTransfers();
        let recoveryConnectionIsClosed = await recoveryConnection.isClosed();
        let recoveredState = await controller.state;
        XCTAssertEqual(recoveryTransfers, Self.cleanupTransfers);
        XCTAssertTrue(recoveryConnectionIsClosed);
        XCTAssertEqual(recoveredState, .idle);
    }

    private static let device = PlustekEPhotoZ300USBDevice(
        identifier: "07B3:143D:00000001",
        name: "Plustek ePhoto Z300",
        variant: .m21u,
        vendorIdentifier: 0x07b3,
        productIdentifier: 0x143d,
        locationIdentifier: 1,
        serialNumber: nil
    );

    private static var cleanupTransfers: [PlustekEPhotoZ300USBControlTransfer] {
        return try! PlustekEPhotoZ300Protocol.cleanupTransfers();
    }
}

private enum FakeZ300Error: LocalizedError, Equatable {
    case initializationFailed;
    case livenessFailed;
    case operationFailed;
    case cleanupFailed;
    case noConnection;

    fileprivate var errorDescription: String? {
        switch self {
            case .initializationFailed: do {
                return "Initialization failed.";
            }

            case .livenessFailed: do {
                return "Liveness check failed.";
            }

            case .operationFailed: do {
                return "Operation failed.";
            }

            case .cleanupFailed: do {
                return "Cleanup failed.";
            }

            case .noConnection: do {
                return "No fake connection remains.";
            }
        }
    }
}

private actor FakeZ300Connection: PlustekEPhotoZ300USBConnection {
    private let failingControlTransferIndex: Int?;
    private var transfers: [PlustekEPhotoZ300USBControlTransfer] = [];
    private var closed: Bool = false;

    fileprivate init(failingControlTransferIndex: Int? = nil) {
        self.failingControlTransferIndex = failingControlTransferIndex;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        if transfers.count == failingControlTransferIndex {
            throw FakeZ300Error.cleanupFailed;
        }

        transfers.append(transfer);
        return Data();
    }

    fileprivate func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        return Data();
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {}

    fileprivate func close() async {
        closed = true;
    }

    fileprivate func controlTransfers() -> [PlustekEPhotoZ300USBControlTransfer] {
        return transfers;
    }

    fileprivate func isClosed() -> Bool {
        return closed;
    }
}

private actor FakeZ300InitializationRecorder {
    private var initializationCount: Int = 0;

    fileprivate func record() {
        initializationCount += 1;
    }

    fileprivate func count() -> Int {
        return initializationCount;
    }
}

private actor FakeZ300CancellationGate {
    private var isStarted: Bool = false;
    private var continuations: [CheckedContinuation<Void, Never>] = [];

    fileprivate func markStarted() {
        isStarted = true;
        for continuation in continuations {
            continuation.resume();
        }
        continuations.removeAll();
    }

    fileprivate func waitUntilStarted() async {
        guard !isStarted else {
            return;
        }

        await withCheckedContinuation { continuation in
            continuations.append(continuation);
        };
    }
}

private struct FakeZ300Transport: PlustekEPhotoZ300USBTransport {
    fileprivate let connection: FakeZ300Connection;

    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return [];
    }

    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        return connection;
    }
}

private actor SequencedFakeZ300Transport: PlustekEPhotoZ300USBTransport {
    private var connections: [FakeZ300Connection];

    fileprivate init(connections: [FakeZ300Connection]) {
        self.connections = connections;
    }

    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return [];
    }

    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        guard !connections.isEmpty else {
            throw FakeZ300Error.noConnection;
        }

        return connections.removeFirst();
    }
}
