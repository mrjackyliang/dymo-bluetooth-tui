import Foundation;

///
/// Plustek ePhoto Z300 Session State.
///
/// Describes native transport ownership while the portable Rust state machine
/// remains the source of truth for user-facing device operations.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300SessionState: Equatable, Sendable {
    case idle;
    case opening;
    case initializing;
    case ready;
    case operating;
    case cleaningUp;
    case recoveryRequired;
}

///
/// Plustek ePhoto Z300 Session Error.
///
/// Preserves both the requested operation failure and a cleanup failure when
/// the scanner can no longer be assumed to be idle.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300SessionError: LocalizedError, Equatable, Sendable {
    case busy;
    case cleanupFailed(String);
    case operationAndCleanupFailed(operation: String, cleanup: String);

    ///
    /// Plustek ePhoto Z300 Session Error - Error Description.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .busy: do {
                return String(localized: "The Plustek ePhoto Z300 is already in use or requires recovery.", bundle: .module);
            }

            case let .cleanupFailed(message): do {
                return String(
                    localized: "The Plustek ePhoto Z300 could not return to its idle state: \(message)",
                    bundle: .module,
                    comment: "The placeholder is the underlying error message."
                );
            }

            case let .operationAndCleanupFailed(operation, cleanup): do {
                return String(
                    localized: "The Plustek ePhoto Z300 operation failed (\(operation)) and cleanup also failed (\(cleanup)).",
                    bundle: .module,
                    comment: "The placeholders are the operation error message and the cleanup error message."
                );
            }
        }
    }
}

///
/// Plustek ePhoto Z300 Session Controller.
///
/// Serializes exclusive USB sessions and attempts the verified cleanup after
/// initialization, operation, and cancellation failures. A failed cleanup
/// blocks new work until an explicit recovery succeeds.
///
/// - Since: 1.0.0
///
internal actor PlustekEPhotoZ300SessionController {
    internal typealias Initialization = @Sendable (
        any PlustekEPhotoZ300USBConnection
    ) async throws -> Void;
    internal typealias LivenessCheck = @Sendable (
        any PlustekEPhotoZ300USBConnection
    ) async throws -> Void;
    internal typealias Operation<Output: Sendable> = @Sendable (
        any PlustekEPhotoZ300USBConnection
    ) async throws -> Output;

    internal private(set) var state: PlustekEPhotoZ300SessionState = .idle;

    private let transport: any PlustekEPhotoZ300USBTransport;
    private var activeConnection: (any PlustekEPhotoZ300USBConnection)?;
    private var activeDeviceIdentifier: String?;

    ///
    /// Plustek ePhoto Z300 Session Controller - Constructor.
    ///
    /// - Parameter transport: Transport.
    ///
    /// - Since: 1.0.0
    ///
    internal init(transport: any PlustekEPhotoZ300USBTransport) {
        self.transport = transport;
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Activate.
    ///
    /// Claims and initializes one scanner, then keeps its connection in the
    /// blue ready state for later operations. Repeated activation of the same
    /// device is idempotent.
    ///
    /// - Parameters:
    ///   - device: Device to retain.
    ///   - initialization: Device-specific readiness sequence.
    /// - Throws: A transport, initialization, cleanup, or busy error.
    ///
    /// - Since: 1.0.0
    ///
    internal func activate(
        on device: PlustekEPhotoZ300USBDevice,
        initialization: Initialization
    ) async throws {
        if state == .ready,
           activeDeviceIdentifier == device.identifier,
           activeConnection != nil {
            return;
        }

        guard state == .idle, activeConnection == nil else {
            throw PlustekEPhotoZ300SessionError.busy;
        }

        state = .opening;
        let connection: any PlustekEPhotoZ300USBConnection;
        do {
            connection = try await transport.open(device);
        } catch {
            state = .idle;
            throw error;
        }

        do {
            state = .initializing;
            try await initialization(connection);
            activeConnection = connection;
            activeDeviceIdentifier = device.identifier;
            state = .ready;
        } catch {
            let initializationError = error;
            state = .cleaningUp;
            let cleanupError = await cleanup(connection);
            await connection.close();
            activeConnection = nil;
            activeDeviceIdentifier = nil;

            if let cleanupError {
                state = .recoveryRequired;
                throw PlustekEPhotoZ300SessionError.operationAndCleanupFailed(
                    operation: Self.message(for: initializationError),
                    cleanup: Self.message(for: cleanupError)
                );
            }

            state = .idle;
            throw initializationError;
        }
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Reconcile.
    ///
    /// Verifies a retained ready interface before trusting it. A failed probe
    /// means the USB device was reset or reconnected, so the stale connection
    /// is closed without sending cleanup to hardware that is no longer there.
    /// A fresh connection then receives the normal initialization sequence.
    ///
    /// - Parameters:
    ///   - device: Currently discovered scanner.
    ///   - initialization: Device-specific readiness sequence.
    ///   - livenessCheck: Read-only retained-connection probe.
    /// - Throws: A busy, transport, liveness, or initialization error.
    ///
    /// - Since: 1.0.0
    ///
    internal func reconcile(
        on device: PlustekEPhotoZ300USBDevice,
        initialization: Initialization,
        livenessCheck: LivenessCheck
    ) async throws {
        if state == .ready,
           activeDeviceIdentifier == device.identifier,
           let connection = activeConnection {
            do {
                try await livenessCheck(connection);
                return;
            } catch {
                await discardRetainedConnection();
            }
        } else if state == .recoveryRequired {
            await discardRetainedConnection();
        }

        try await activate(on: device, initialization: initialization);
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Invalidate Disconnected Session.
    ///
    /// Releases local ownership after discovery confirms that the scanner is
    /// absent. Cleanup is intentionally skipped because no reachable device is
    /// available to receive it.
    ///
    /// - Since: 1.0.0
    ///
    internal func invalidateDisconnectedSession() async {
        guard state != .opening,
              state != .initializing,
              state != .operating,
              state != .cleaningUp else {
            return;
        }

        await discardRetainedConnection();
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Perform.
    ///
    /// Runs work through the retained ready connection. A failed operation is
    /// cleaned up and reinitialized so recoverable errors leave the scanner
    /// blue and ready instead of leaking partially prepared controller state.
    ///
    /// - Parameters:
    ///   - device: Device that owns the retained session.
    ///   - initialization: Device-specific readiness sequence.
    ///   - operation: Operation to perform.
    /// - Returns: Operation result.
    /// - Throws: A transport, operation, restoration, or busy error.
    ///
    /// - Since: 1.0.0
    ///
    internal func perform<Output: Sendable>(
        on device: PlustekEPhotoZ300USBDevice,
        initialization: @escaping Initialization,
        operation: Operation<Output>
    ) async throws -> Output {
        try await activate(on: device, initialization: initialization);

        guard state == .ready,
              activeDeviceIdentifier == device.identifier,
              let connection = activeConnection else {
            throw PlustekEPhotoZ300SessionError.busy;
        }

        state = .operating;
        do {
            let result = try await operation(connection);
            state = .ready;
            return result;
        } catch {
            let operationError = error;
            try await restoreReadyState(
                connection: connection,
                initialization: initialization,
                operationError: operationError
            );
            throw operationError;
        }
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Deactivate.
    ///
    /// Sends the qualified blue-to-yellow shutdown sequence and releases the
    /// retained USB interface. Calling this while already idle is safe.
    ///
    /// - Throws: A busy or cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    internal func deactivate() async throws {
        if state == .idle, activeConnection == nil {
            return;
        }

        guard state == .ready,
              let connection = activeConnection else {
            throw PlustekEPhotoZ300SessionError.busy;
        }

        state = .cleaningUp;
        let cleanupError = await cleanup(connection);
        await connection.close();
        activeConnection = nil;
        activeDeviceIdentifier = nil;

        guard let cleanupError else {
            state = .idle;
            return;
        }

        state = .recoveryRequired;
        throw PlustekEPhotoZ300SessionError.cleanupFailed(
            Self.message(for: cleanupError)
        );
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Run.
    ///
    /// Claims one scanner, runs a separately supplied semantic initializer and
    /// operation, then performs cleanup and closes the native interface.
    ///
    /// - Parameters:
    ///   - device: Device.
    ///   - initialization: Initialization.
    ///   - operation: Operation.
    /// - Returns: Operation result.
    /// - Throws: A transport, operation, busy, or cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    internal func run<Output: Sendable>(
        on device: PlustekEPhotoZ300USBDevice,
        initialization: Initialization,
        operation: Operation<Output>
    ) async throws -> Output {
        guard state == .idle, activeConnection == nil else {
            throw PlustekEPhotoZ300SessionError.busy;
        }

        state = .opening;
        let connection: any PlustekEPhotoZ300USBConnection;
        do {
            connection = try await transport.open(device);
        } catch {
            state = .idle;
            throw error;
        }

        let operationResult: Result<Output, Error>;
        do {
            state = .initializing;
            try await initialization(connection);
            state = .ready;
            state = .operating;
            operationResult = .success(try await operation(connection));
        } catch {
            operationResult = .failure(error);
        }

        state = .cleaningUp;
        let cleanupError = await cleanup(connection);
        await connection.close();

        if let cleanupError {
            state = .recoveryRequired;
            switch operationResult {
                case .success: do {
                    throw PlustekEPhotoZ300SessionError.cleanupFailed(
                        Self.message(for: cleanupError)
                    );
                }

                case let .failure(operationError): do {
                    throw PlustekEPhotoZ300SessionError.operationAndCleanupFailed(
                        operation: Self.message(for: operationError),
                        cleanup: Self.message(for: cleanupError)
                    );
                }
            }
        }

        state = .idle;
        return try operationResult.get();
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Recover.
    ///
    /// Opens the scanner without initialization and issues the verified cleanup
    /// sequence. This covers a stale blue state left by an interrupted process.
    ///
    /// - Parameter device: Device.
    /// - Throws: A transport, busy, or cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    internal func recover(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws {
        guard (state == .idle || state == .recoveryRequired),
              activeConnection == nil else {
            throw PlustekEPhotoZ300SessionError.busy;
        }

        state = .opening;
        let connection: any PlustekEPhotoZ300USBConnection;
        do {
            connection = try await transport.open(device);
        } catch {
            state = .recoveryRequired;
            throw error;
        }

        state = .cleaningUp;
        let cleanupError = await cleanup(connection);
        await connection.close();

        guard let cleanupError else {
            state = .idle;
            return;
        }

        state = .recoveryRequired;
        throw PlustekEPhotoZ300SessionError.cleanupFailed(
            Self.message(for: cleanupError)
        );
    }

    private func restoreReadyState(
        connection: any PlustekEPhotoZ300USBConnection,
        initialization: @escaping Initialization,
        operationError: Error
    ) async throws {
        let restorationTask = Task { [self] in
            try await restoreReadyStateAfterFailure(
                connection: connection,
                initialization: initialization,
                operationError: operationError
            );
        };
        try await restorationTask.value;
    }

    ///
    /// Plustek ePhoto Z300 Session Controller - Restore Ready State After Failure.
    ///
    /// Runs in a fresh unstructured task so cancellation of the requested scan
    /// cannot also cancel the cleanup and initialization needed to keep the
    /// retained scanner session blue and ready.
    ///
    /// - Parameters:
    ///   - connection: Retained scanner connection.
    ///   - initialization: Device-specific readiness sequence.
    ///   - operationError: Original operation failure preserved for reporting.
    /// - Throws: A combined operation and restoration error.
    ///
    /// - Since: 1.0.0
    ///
    private func restoreReadyStateAfterFailure(
        connection: any PlustekEPhotoZ300USBConnection,
        initialization: Initialization,
        operationError: Error
    ) async throws {
        state = .cleaningUp;
        if let cleanupError = await cleanup(connection) {
            await connection.close();
            activeConnection = nil;
            activeDeviceIdentifier = nil;
            state = .recoveryRequired;
            throw PlustekEPhotoZ300SessionError.operationAndCleanupFailed(
                operation: Self.message(for: operationError),
                cleanup: Self.message(for: cleanupError)
            );
        }

        do {
            state = .initializing;
            try await initialization(connection);
            state = .ready;
        } catch {
            await connection.close();
            activeConnection = nil;
            activeDeviceIdentifier = nil;
            state = .recoveryRequired;
            throw PlustekEPhotoZ300SessionError.operationAndCleanupFailed(
                operation: Self.message(for: operationError),
                cleanup: String(
                    localized: "The scanner could not return to its ready state: \(Self.message(for: error))",
                    bundle: .module,
                    comment: "The placeholder is the underlying error message."
                )
            );
        }
    }

    private func cleanup(
        _ connection: any PlustekEPhotoZ300USBConnection
    ) async -> Error? {
        do {
            let transfers = try PlustekEPhotoZ300Protocol.cleanupTransfers();
            for transfer in transfers {
                _ = try await connection.sendControlTransfer(transfer);
            }

            return nil;
        } catch {
            return error;
        }
    }

    private func discardRetainedConnection() async {
        if let activeConnection {
            await activeConnection.close();
        }

        activeConnection = nil;
        activeDeviceIdentifier = nil;
        state = .idle;
    }

    private static func message(for error: Error) -> String {
        if let localizedError = error as? LocalizedError,
           let errorDescription = localizedError.errorDescription {
            return errorDescription;
        }

        return error.localizedDescription;
    }
}
