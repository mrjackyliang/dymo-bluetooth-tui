import Foundation;

/// Session-level failures that require adapter or qualification policy.
///
/// - Since: 1.0.0
///
internal enum PrintMakerSessionError: Error, Equatable, Sendable {
    /// An operation required a negotiated ready session.
    ///
    /// - Since: 1.0.0
    ///
    case notReady;

    /// Connected identity did not match the qualified PrintMaker family.
    ///
    /// - Since: 1.0.0
    ///
    case identityMismatch;

    /// Printer returned a command-specific HPLPP error.
    ///
    /// - Since: 1.0.0
    ///
    case deviceRejected(command: UInt8, errorCode: UInt8);

    /// Allocation qualification was attempted with an unsafe queue or supply.
    ///
    /// - Since: 1.0.0
    ///
    case unsafeAllocationPreflight;

    /// Drop acknowledgement completed but status still reported a current job.
    ///
    /// - Since: 1.0.0
    ///
    case cleanupNotVerified;

    /// A previous ambiguous operation requires explicit device cleanup.
    ///
    /// - Since: 1.0.0
    ///
    case recoveryRequired;
}

/// Negotiated and redacted facts retained for one ready PrintMaker session.
///
/// - Since: 1.0.0
///
internal struct PrintMakerSessionSnapshot: Equatable, Sendable {
    /// Stable Core Bluetooth identifier selected by the user.
    ///
    /// - Since: 1.0.0
    ///
    internal let deviceIdentifier: UUID;

    /// Native acknowledged-write limit.
    ///
    /// - Since: 1.0.0
    ///
    internal let nativeWriteLimit: Int;

    /// BLE-envelope configuration selected by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let interfaceConfiguration: PrintMakerInterfaceConfigurationModel;

    /// HPLPP configuration selected by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let connectionConfiguration: PrintMakerConnectionConfigurationModel;

    /// Redacted identity used for profile validation.
    ///
    /// - Since: 1.0.0
    ///
    internal let identity: PrintMakerIdentityModel;

    /// Most recently observed fixed-width status.
    ///
    /// - Since: 1.0.0
    ///
    internal var status: PrintMakerStatusModel;
}

/// Safe result from allocating and immediately dropping a no-raster job.
///
/// - Since: 1.0.0
///
internal struct PrintMakerAllocationDropQualification: Equatable, Sendable {
    /// Ephemeral file handle returned by Print Start.
    ///
    /// - Since: 1.0.0
    ///
    internal let fileHandle: UInt8;

    /// Exact job identifier used for Drop Job.
    ///
    /// - Since: 1.0.0
    ///
    internal let jobIdentifier: UInt16;

    /// Post-drop status proving the queue returned to zero.
    ///
    /// - Since: 1.0.0
    ///
    internal let finalStatus: PrintMakerStatusModel;
}

/// Serializes one retained PrintMaker session above native Bluetooth I/O.
///
/// - Since: 1.0.0
///
internal actor PrintMakerSessionController {
    /// Host-side message limit offered during connection setup.
    ///
    /// - Since: 1.0.0
    ///
    private static let maximumHostMessageSize: UInt16 = 4_096;

    /// Complete native connection timeout.
    ///
    /// - Since: 1.0.0
    ///
    private static let connectionTimeoutSeconds: Double = 20;

    /// Normal request and response timeout.
    ///
    /// - Since: 1.0.0
    ///
    private static let exchangeTimeoutSeconds: Double = 12;

    /// Portable HPLPP codec and cleanup state machine.
    ///
    /// - Since: 1.0.0
    ///
    private let engine: any PrintMakerProtocolEngine;

    /// Native retained GATT connection boundary.
    ///
    /// - Since: 1.0.0
    ///
    private let transport: any BluetoothGATTRetainedSessionTransporting;

    /// Current portable lifecycle state.
    ///
    /// - Since: 1.0.0
    ///
    private var state: PrintMakerSessionStateModel = .disconnected;

    /// Most recent negotiated and redacted session snapshot.
    ///
    /// - Since: 1.0.0
    ///
    private var snapshot: PrintMakerSessionSnapshot?;

    /// Packet size used for outbound BLE envelopes.
    ///
    /// - Since: 1.0.0
    ///
    private var negotiatedPacketSize: Int = 20;

    /// Complete response bound used by the Rust envelope decoder.
    ///
    /// - Since: 1.0.0
    ///
    private var maximumTargetMessageSize: Int = 65_535;

    /// Printer-requested response-fragment acknowledgement period.
    ///
    /// - Since: 1.0.0
    ///
    private var upstreamAcknowledgementPeriod: UInt8 = 0;

    /// Native write limit returned after endpoint subscription.
    ///
    /// - Since: 1.0.0
    ///
    private var nativeWriteLimit: Int = 0;

    /// Known allocated job retained until verified cleanup.
    ///
    /// - Since: 1.0.0
    ///
    private var activeAllocation: PrintMakerAllocationModel?;

    /// Creates a session from independent native and portable boundaries.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        engine: any PrintMakerProtocolEngine,
        transport: any BluetoothGATTRetainedSessionTransporting
    ) {
        self.engine = engine;
        self.transport = transport;
    }

    /// Current portable lifecycle state for adapter policy and diagnostics.
    ///
    /// - Since: 1.0.0
    ///
    internal func currentState() -> PrintMakerSessionStateModel {
        return state;
    }

    /// Most recent ready-session facts, or nil before successful activation.
    ///
    /// - Since: 1.0.0
    ///
    internal func currentSnapshot() -> PrintMakerSessionSnapshot? {
        return snapshot;
    }

    /// Connects, negotiates, validates identity, and reads initial status.
    ///
    /// - Since: 1.0.0
    ///
    @discardableResult
    internal func activate(
        deviceIdentifier: UUID
    ) async throws -> PrintMakerSessionSnapshot {
        if state == .ready,
           let snapshot = snapshot,
           snapshot.deviceIdentifier == deviceIdentifier {
            return snapshot;
        }

        guard state == .disconnected else {
            throw state == .recoveryRequired
                ? PrintMakerSessionError.recoveryRequired
                : PrintMakerSessionError.notReady;
        }

        do {
            try transition(.beginConnection);
            let profile = engine.gattProfile;
            let request = BluetoothGATTRetainedSessionRequest(
                deviceIdentifier: deviceIdentifier,
                serviceIdentifier: profile.serviceIdentifier,
                writeCharacteristicIdentifier: profile.transmitIdentifier,
                notificationCharacteristicIdentifier: profile.receiveIdentifier,
                requiredCharacteristicIdentifiers: [profile.pairingIdentifier],
                timeoutSeconds: Self.connectionTimeoutSeconds
            );
            nativeWriteLimit = try await transport.connect(request);
            negotiatedPacketSize = nativeWriteLimit;
            maximumTargetMessageSize = 65_535;
            upstreamAcknowledgementPeriod = 0;

            let interfaceResponse = try await exchange(
                engine.interfaceConfigurationRequest()
            );
            let interfaceConfiguration = try engine.parseInterfaceConfiguration(
                interfaceResponse
            );
            negotiatedPacketSize = Int(interfaceConfiguration.packetSize);
            upstreamAcknowledgementPeriod = interfaceConfiguration
                .upstreamAcknowledgementPeriod;
            try transition(.interfaceConfigured);

            let connectionRequest = try engine.connectionSetupRequest(
                maximumHostMessageSize: Self.maximumHostMessageSize
            );
            let connectionResponse = try await exchange(connectionRequest);
            let connectionConfiguration = try engine.parseConnectionSetup(
                connectionResponse
            );
            maximumTargetMessageSize = Int(
                connectionConfiguration.maximumTargetMessageSize
            );
            try transition(.connectionConfigured);

            let identity = try engine.parseIdentity(
                await exchange(engine.identityRequest())
            );
            guard identity.superModel == profile.superModel else {
                throw PrintMakerSessionError.identityMismatch;
            }

            let status = try engine.parseStatus(
                await exchange(engine.statusRequest())
            );
            let snapshot = PrintMakerSessionSnapshot(
                deviceIdentifier: deviceIdentifier,
                nativeWriteLimit: nativeWriteLimit,
                interfaceConfiguration: interfaceConfiguration,
                connectionConfiguration: connectionConfiguration,
                identity: identity,
                status: status
            );
            self.snapshot = snapshot;

            return snapshot;
        } catch {
            await handleFailureAndDisconnect();
            throw error;
        }
    }

    /// Reads status without reconnecting or renegotiating the ready session.
    ///
    /// - Since: 1.0.0
    ///
    @discardableResult
    internal func refreshStatus() async throws -> PrintMakerStatusModel {
        guard state == .ready,
              var snapshot = snapshot else {
            throw state == .recoveryRequired
                ? PrintMakerSessionError.recoveryRequired
                : PrintMakerSessionError.notReady;
        }

        do {
            let status = try engine.parseStatus(
                await exchange(engine.statusRequest())
            );
            snapshot.status = status;
            self.snapshot = snapshot;
            return status;
        } catch {
            await handleFailureAndDisconnect();
            throw error;
        }
    }

    /// Allocates no raster bytes, drops the exact job, and proves queue zero.
    ///
    /// - Since: 1.0.0
    ///
    internal func qualifyAllocationAndImmediateDrop(
        declaredJPEGLength: UInt32 = 1
    ) async throws -> PrintMakerAllocationDropQualification {
        guard state == .ready else {
            throw state == .recoveryRequired
                ? PrintMakerSessionError.recoveryRequired
                : PrintMakerSessionError.notReady;
        }

        let preflight = try await refreshStatus();
        guard preflight.currentJob == 0,
              preflight.supplyLevel == 0 else {
            throw PrintMakerSessionError.unsafeAllocationPreflight;
        }

        do {
            try transition(.beginAllocation);
            let allocationResponse = try await exchange(
                engine.printStartRequest(jpegLength: declaredJPEGLength)
            );
            let allocation = try engine.parsePrintAllocation(allocationResponse);
            activeAllocation = allocation;
            try transition(.allocationSucceeded);

            try transition(.beginDrop);
            let dropResponse = try await exchange(
                engine.dropJobRequest(jobIdentifier: allocation.jobIdentifier)
            );
            try engine.parseDropJobResponse(dropResponse);

            let finalStatus = try engine.parseStatus(
                await exchange(engine.statusRequest())
            );
            guard finalStatus.currentJob == 0 else {
                throw PrintMakerSessionError.cleanupNotVerified;
            }

            try transition(.dropVerified);
            activeAllocation = nil;
            if var snapshot = snapshot {
                snapshot.status = finalStatus;
                self.snapshot = snapshot;
            }

            return PrintMakerAllocationDropQualification(
                fileHandle: allocation.fileHandle,
                jobIdentifier: allocation.jobIdentifier,
                finalStatus: finalStatus
            );
        } catch {
            try? transition(.operationFailed);
            throw error;
        }
    }

    /// Releases native resources without erasing an unresolved job state.
    ///
    /// - Since: 1.0.0
    ///
    internal func deactivate() async {
        await transport.disconnect();

        guard state != .disconnected else {
            resetNegotiatedSession();
            return;
        }

        if let nextState = try? engine.transition(from: state, event: .disconnected) {
            state = nextState;
        }

        if state == .disconnected {
            resetNegotiatedSession();
        }
    }

    /// Sends one message and routes fragments, target events, and errors.
    ///
    /// - Since: 1.0.0
    ///
    private func exchange(_ message: Data) async throws -> Data {
        guard nativeWriteLimit >= 2,
              negotiatedPacketSize >= 2 else {
            throw PrintMakerSessionError.notReady;
        }

        let expectedCommand = try engine.expectedResponseCommand(for: message);
        let assembler = try engine.makeEnvelopeAssembler(
            maximumMessageSize: maximumTargetMessageSize,
            upstreamAcknowledgementPeriod: upstreamAcknowledgementPeriod
        );
        let writes = try engine.fragment(
            message,
            negotiatedPacketSize: negotiatedPacketSize,
            nativeWriteLimit: nativeWriteLimit
        );
        let engine = engine;
        let request = BluetoothGATTRetainedExchangeRequest(
            writes: writes,
            timeoutSeconds: Self.exchangeTimeoutSeconds,
            handleNotification: { packet in
                switch try assembler.consume(packet) {
                    case .acknowledgement: do {
                        return .ignore;
                    }

                    case .fragmentAccepted(let acknowledgementRequired): do {
                        return acknowledgementRequired
                            ? .acknowledge(Data([0]))
                            : .waitForMore;
                    }

                    case .message(let response): do {
                        switch try engine.classifyIncomingMessage(
                            response,
                            expectedResponseCommand: expectedCommand
                        ) {
                            case .expectedResponse: do {
                                return .complete(response);
                            }

                            case .deviceError: do {
                                let deviceError = try engine.parseDeviceError(response);
                                throw PrintMakerSessionError.deviceRejected(
                                    command: deviceError.command,
                                    errorCode: deviceError.errorCode
                                );
                            }

                            case .targetEvent: do {
                                _ = try engine.parseTargetEvent(response);
                                return .waitForMore;
                            }
                        }
                    }
                }
            }
        );

        return try await transport.exchange(request);
    }

    /// Applies one Rust-owned lifecycle transition.
    ///
    /// - Since: 1.0.0
    ///
    private func transition(_ event: PrintMakerSessionEventModel) throws {
        state = try engine.transition(from: state, event: event);
    }

    /// Preserves job uncertainty while releasing a failed native session.
    ///
    /// - Since: 1.0.0
    ///
    private func handleFailureAndDisconnect() async {
        try? transition(.operationFailed);
        await transport.disconnect();

        if state != .disconnected,
           state != .recoveryRequired {
            try? transition(.disconnected);
        }

        if state == .disconnected {
            resetNegotiatedSession();
        }
    }

    /// Clears negotiation values only when no unresolved job remains.
    ///
    /// - Since: 1.0.0
    ///
    private func resetNegotiatedSession() {
        snapshot = nil;
        negotiatedPacketSize = 20;
        maximumTargetMessageSize = 65_535;
        upstreamAcknowledgementPeriod = 0;
        nativeWriteLimit = 0;
        activeAllocation = nil;
    }
}
