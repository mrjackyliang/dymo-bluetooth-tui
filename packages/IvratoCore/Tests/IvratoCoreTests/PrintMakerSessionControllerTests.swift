import Foundation;
import XCTest;
@testable import IvratoCore;

/// PrintMaker retained-session orchestration tests using observed wire fixtures.
///
/// - Since: 1.0.0
///
internal final class PrintMakerSessionControllerTests: XCTestCase {
    /// Negotiates once, retains readiness, and disconnects only on deactivation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testActivatesRetainedSessionThroughPortableEngine() async throws {
        let transport = StubPrintMakerRetainedTransport(
            statusResponses: [makeStatus(supplyLevel: 100)]
        );
        let controller = PrintMakerSessionController(
            engine: makePrintMakerEngine(),
            transport: transport
        );
        let identifier = try XCTUnwrap(
            UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")
        );

        let snapshot = try await controller.activate(deviceIdentifier: identifier);
        let commands = await transport.commands();
        let state = await controller.currentState();

        XCTAssertEqual(snapshot.interfaceConfiguration.packetSize, 514);
        XCTAssertEqual(snapshot.connectionConfiguration.maximumTargetMessageSize, 1_000);
        XCTAssertEqual(snapshot.identity.superModel, 19_944);
        XCTAssertEqual(snapshot.status.supplyLevel, 100);
        XCTAssertEqual(commands, [0x0A, 0x24, 0x04, 0x08]);
        XCTAssertEqual(state, .ready);

        await controller.deactivate();
        let finalState = await controller.currentState();
        let disconnectCount = await transport.disconnectCount();
        XCTAssertEqual(finalState, .disconnected);
        XCTAssertEqual(disconnectCount, 1);
    }

    /// Keeps controller state ready until native disconnection completes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDeactivationAwaitsNativeDisconnectConfirmation() async throws {
        let transport = StubPrintMakerRetainedTransport(
            statusResponses: [makeStatus(supplyLevel: 100)],
            blockDisconnectUntilCompleted: true
        );
        let controller = PrintMakerSessionController(
            engine: makePrintMakerEngine(),
            transport: transport
        );
        let identifier = try XCTUnwrap(
            UUID(uuidString: "ABABABAB-ABAB-ABAB-ABAB-ABABABABABAB")
        );

        _ = try await controller.activate(deviceIdentifier: identifier);
        async let deactivation: Void = controller.deactivate();
        await transport.waitForDisconnectRequest();

        let stateBeforeConfirmation = await controller.currentState();
        XCTAssertEqual(stateBeforeConfirmation, .ready);

        await transport.completeDisconnect();
        await deactivation;

        let finalState = await controller.currentState();
        XCTAssertEqual(finalState, .disconnected);
    }

    /// Allocates no raster, drops the exact returned job, and proves queue zero.
    ///
    /// - Since: 1.0.0
    ///
    internal func testQualifiesAllocationAndImmediateDropWithoutRasterTransfer() async throws {
        let transport = StubPrintMakerRetainedTransport(
            statusResponses: [
                makeStatus(supplyLevel: 0),
                makeStatus(supplyLevel: 0),
                makeStatus(supplyLevel: 0),
            ]
        );
        let controller = PrintMakerSessionController(
            engine: makePrintMakerEngine(),
            transport: transport
        );
        let identifier = try XCTUnwrap(
            UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")
        );

        _ = try await controller.activate(deviceIdentifier: identifier);
        let result = try await controller.qualifyAllocationAndImmediateDrop();
        let messages = await transport.messages();
        let commands = messages.compactMap(\.first);
        let dropMessage = try XCTUnwrap(messages.first(where: { message in
            message.first == 0x32
        }));
        let state = await controller.currentState();

        XCTAssertEqual(result.fileHandle, 7);
        XCTAssertEqual(result.jobIdentifier, 0x1234);
        XCTAssertEqual(result.finalStatus.currentJob, 0);
        XCTAssertEqual(dropMessage, Data([0x32, 0x34, 0x12]));
        XCTAssertFalse(commands.contains(0x0E));
        XCTAssertEqual(state, .ready);
    }

    /// Refuses allocation while the ink supply remains connected.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsAllocationQualificationWithConnectedSupply() async throws {
        let transport = StubPrintMakerRetainedTransport(
            statusResponses: [
                makeStatus(supplyLevel: 100),
                makeStatus(supplyLevel: 100),
            ]
        );
        let controller = PrintMakerSessionController(
            engine: makePrintMakerEngine(),
            transport: transport
        );
        let identifier = try XCTUnwrap(
            UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")
        );

        _ = try await controller.activate(deviceIdentifier: identifier);

        do {
            _ = try await controller.qualifyAllocationAndImmediateDrop();
            XCTFail("Connected supply must block qualification allocation.");
        } catch let error as PrintMakerSessionError {
            XCTAssertEqual(error, .unsafeAllocationPreflight);
        }

        let commands = await transport.commands();
        let state = await controller.currentState();
        XCTAssertFalse(commands.contains(0x0C));
        XCTAssertEqual(state, .ready);
    }

    /// Treats a lost Print Start response as an unresolved device job.
    ///
    /// - Since: 1.0.0
    ///
    internal func testAllocationTimeoutRequiresRecovery() async throws {
        let transport = StubPrintMakerRetainedTransport(
            statusResponses: [
                makeStatus(supplyLevel: 0),
                makeStatus(supplyLevel: 0),
            ],
            failureCommand: 0x0C
        );
        let controller = PrintMakerSessionController(
            engine: makePrintMakerEngine(),
            transport: transport
        );
        let identifier = try XCTUnwrap(
            UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")
        );

        _ = try await controller.activate(deviceIdentifier: identifier);

        do {
            _ = try await controller.qualifyAllocationAndImmediateDrop();
            XCTFail("Ambiguous allocation timeout must fail qualification.");
        } catch BluetoothGATTTransportError.timedOut {
            // Expected timeout from the synthetic retained transport.
        }

        let recoveryState = await controller.currentState();
        let connectedDisconnectCount = await transport.disconnectCount();
        XCTAssertEqual(recoveryState, .recoveryRequired);
        XCTAssertEqual(connectedDisconnectCount, 0);

        await controller.deactivate();
        let deactivatedState = await controller.currentState();
        let finalDisconnectCount = await transport.disconnectCount();
        XCTAssertEqual(deactivatedState, .recoveryRequired);
        XCTAssertEqual(finalDisconnectCount, 1);
    }

    /// Chooses the real Rust bridge when generated bindings are enabled.
    ///
    /// - Since: 1.0.0
    ///
    private func makePrintMakerEngine() -> any PrintMakerProtocolEngine {
        #if canImport(IvratoEngine)
        return RustPrintMakerProtocolEngine();
        #else
        return SyntheticPrintMakerProtocolEngine();
        #endif
    }

    /// Creates the physically observed fixed-width status response.
    ///
    /// - Since: 1.0.0
    ///
    private func makeStatus(
        supplyLevel: UInt8,
        currentJob: UInt16 = 0
    ) -> Data {
        let job = currentJob.littleEndian;
        return Data([
            0x09,
            0x01, 0x01, 0x00, 0x00, 0x00,
            0x02, 0x01,
            0x03, 0x24,
            0x04, 0x00,
            0x05, UInt8(truncatingIfNeeded: job), UInt8(truncatingIfNeeded: job >> 8),
            0x06, 0x01,
            0x0A, 0xFF,
            0x0B, supplyLevel,
        ]);
    }
}

/// Creates the deterministic fallback engine for other PrintMaker tests.
///
/// - Since: 1.0.0
///
internal func makeSyntheticPrintMakerProtocolEngineForTests()
    -> any PrintMakerProtocolEngine {
    return SyntheticPrintMakerProtocolEngine();
}

/// In-memory retained transport that replays physically observed responses.
///
/// - Since: 1.0.0
///
private actor StubPrintMakerRetainedTransport: BluetoothGATTRetainedSessionTransporting {
    /// Status replies consumed in request order.
    ///
    /// - Since: 1.0.0
    ///
    private var statusResponses: [Data];

    /// Optional request command that should time out.
    ///
    /// - Since: 1.0.0
    ///
    private let failureCommand: UInt8?;

    /// Whether disconnect waits for explicit native-style completion.
    ///
    /// - Since: 1.0.0
    ///
    private let blockDisconnectUntilCompleted: Bool;

    /// Complete decoded requests received from the controller.
    ///
    /// - Since: 1.0.0
    ///
    private var recordedMessages: [Data] = [];

    /// Number of explicit native disconnects.
    ///
    /// - Since: 1.0.0
    ///
    private var recordedDisconnectCount: Int = 0;

    /// Whether a disconnect request reached the transport.
    ///
    /// - Since: 1.0.0
    ///
    private var disconnectWasRequested: Bool = false;

    /// Observers awaiting the first disconnect request.
    ///
    /// - Since: 1.0.0
    ///
    private var disconnectRequestObservers: [CheckedContinuation<Void, Never>] = [];

    /// Blocked disconnect awaiting simulated native confirmation.
    ///
    /// - Since: 1.0.0
    ///
    private var pendingDisconnect: CheckedContinuation<Void, Never>?;

    /// Creates an observed-response script for one controller test.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate init(
        statusResponses: [Data],
        failureCommand: UInt8? = nil,
        blockDisconnectUntilCompleted: Bool = false
    ) {
        self.statusResponses = statusResponses;
        self.failureCommand = failureCommand;
        self.blockDisconnectUntilCompleted = blockDisconnectUntilCompleted;
    }

    /// Reports the physically observed acknowledged-write limit.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func connect(
        _ request: BluetoothGATTRetainedSessionRequest
    ) async throws -> Int {
        return 512;
    }

    /// Reassembles request envelopes and supplies one observed response.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func exchange(
        _ request: BluetoothGATTRetainedExchangeRequest
    ) async throws -> Data {
        let message = try reassemble(request.writes);
        recordedMessages.append(message);

        guard let command = message.first else {
            throw BluetoothGATTTransportError.writeFailed;
        }

        if command == failureCommand {
            throw BluetoothGATTTransportError.timedOut;
        }

        let response: Data;
        switch command {
            case 0x0A: do {
                response = Data([0x0B, 0x01, 0x02, 0x02, 0x00]);
            }

            case 0x24: do {
                response = Data([0x25, 0xE8, 0x03, 0x21]);
            }

            case 0x04: do {
                response = Self.identityResponse();
            }

            case 0x08: do {
                guard !statusResponses.isEmpty else {
                    throw BluetoothGATTTransportError.notificationFailed;
                }

                response = statusResponses.removeFirst();
            }

            case 0x0C: do {
                response = Data([0x0D, 0x07, 0x34, 0x12]);
            }

            case 0x32: do {
                guard message == Data([0x32, 0x34, 0x12]) else {
                    throw BluetoothGATTTransportError.writeFailed;
                }

                response = Data([0x33]);
            }

            default: do {
                throw BluetoothGATTTransportError.notificationFailed;
            }
        }

        switch try request.handleNotification(Data([0x81]) + response) {
            case .complete(let decoded): do {
                return decoded;
            }

            case .ignore, .waitForMore, .acknowledge: do {
                throw BluetoothGATTTransportError.notificationFailed;
            }
        }
    }

    /// Records an explicit release of the retained native session.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func disconnect() async {
        recordedDisconnectCount += 1;
        disconnectWasRequested = true;

        let observers = disconnectRequestObservers;
        disconnectRequestObservers = [];
        observers.forEach { continuation in
            continuation.resume();
        };

        guard blockDisconnectUntilCompleted else {
            return;
        }

        await withCheckedContinuation { continuation in
            pendingDisconnect = continuation;
        };
    }

    /// Waits until deactivation reaches the retained transport.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func waitForDisconnectRequest() async {
        guard !disconnectWasRequested else {
            return;
        }

        await withCheckedContinuation { continuation in
            disconnectRequestObservers.append(continuation);
        };
    }

    /// Simulates Core Bluetooth's terminal disconnect callback.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func completeDisconnect() {
        pendingDisconnect?.resume();
        pendingDisconnect = nil;
    }

    /// Returns request command identifiers in transmission order.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func commands() -> [UInt8] {
        return recordedMessages.compactMap(\.first);
    }

    /// Returns complete request messages in transmission order.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func messages() -> [Data] {
        return recordedMessages;
    }

    /// Returns the explicit disconnect count.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func disconnectCount() -> Int {
        return recordedDisconnectCount;
    }

    /// Reassembles serialized BLE envelopes from the controller.
    ///
    /// - Since: 1.0.0
    ///
    private func reassemble(_ packets: [Data]) throws -> Data {
        var message = Data();
        for (index, packet) in packets.enumerated() {
            guard let header = packet.first,
                  header & 0x7F == UInt8(index + 1),
                  (index + 1 < packets.count || header & 0x80 != 0) else {
                throw BluetoothGATTTransportError.writeFailed;
            }

            message.append(packet.dropFirst());
        }

        return message;
    }

    /// Creates the redacted identity fixture shared with Rust tests.
    ///
    /// - Since: 1.0.0
    ///
    private static func identityResponse() -> Data {
        var response = Data([0x05, 0x01, 0x10]);
        response.append(Data("PRINTMAKER_2111D".utf8));
        response.append(Data([0x02, 0x01, 0x00, 0x03, 0x0D]));
        response.append(Data("PRINTMAKER QA".utf8));
        response.append(Data([
            0x04, 0x00,
            0x07, 0x01,
            0x08, 0x01, 0x00,
            0x09, 0xE8, 0x4D,
            0x0A, 0x01, 0x00,
            0x0C, 0x05,
        ]));
        response.append(Data("27154".utf8));
        response.append(Data([
            0x0D, 0x00,
            0x0E, 0x01, 0x02, 0x03, 0x04,
        ]));
        return response;
    }
}

/// Small deterministic fallback used when generated Rust bindings are absent.
///
/// - Since: 1.0.0
///
private struct SyntheticPrintMakerProtocolEngine: PrintMakerProtocolEngine {
    /// Qualified GATT profile mirrored from observed constants.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let gattProfile = PrintMakerGATTProfileModel(
        serviceIdentifier: "6822D239-7B61-4718-BDC1-189221946209",
        transmitIdentifier: "6822D239-7B61-4718-BDC1-DE55B3F9051E",
        receiveIdentifier: "6822D239-7B61-4718-BDC1-772FA9983658",
        pairingIdentifier: "6822D239-7B61-4718-BDC1-3DD5ACDD2EEE",
        superModel: 19_944
    );

    /// Parses the observed six-byte service-data shape.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseAdvertisement(
        _ serviceData: Data
    ) throws -> PrintMakerAdvertisementModel {
        guard serviceData.count == 6 else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerAdvertisementModel(
            superModel: UInt16(serviceData[0]) | UInt16(serviceData[1]) << 8,
            flags: UInt16(serviceData[2]) | UInt16(serviceData[3]) << 8,
            subModel: UInt16(serviceData[4]) | UInt16(serviceData[5]) << 8
        );
    }

    /// Returns the observed interface request.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func interfaceConfigurationRequest() -> Data {
        return Data([0x0A, 0x01, 0x00]);
    }

    /// Parses the observed interface response.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseInterfaceConfiguration(
        _ response: Data
    ) throws -> PrintMakerInterfaceConfigurationModel {
        guard response == Data([0x0B, 0x01, 0x02, 0x02, 0x00]) else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerInterfaceConfigurationModel(
            packetSize: 514,
            upstreamAcknowledgementPeriod: 0
        );
    }

    /// Returns the observed connection request shape.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func connectionSetupRequest(
        maximumHostMessageSize: UInt16
    ) throws -> Data {
        let bytes = maximumHostMessageSize.littleEndian;
        return Data([
            0x24,
            UInt8(truncatingIfNeeded: bytes),
            UInt8(truncatingIfNeeded: bytes >> 8),
        ]);
    }

    /// Parses the observed connection response.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseConnectionSetup(
        _ response: Data
    ) throws -> PrintMakerConnectionConfigurationModel {
        guard response == Data([0x25, 0xE8, 0x03, 0x21]) else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerConnectionConfigurationModel(
            maximumTargetMessageSize: 1_000,
            securityLevel: 33
        );
    }

    /// Returns the qualified redacted identity request.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func identityRequest() -> Data {
        return Data([0x04, 0x01, 0x02, 0x03, 0x04, 0x07, 0x08, 0x09, 0x0A, 0x0C, 0x0D, 0x0E]);
    }

    /// Returns identity values represented by the observed test fixture.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseIdentity(_ response: Data) throws -> PrintMakerIdentityModel {
        guard response.first == 0x05 else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerIdentityModel(
            softwareVersion: "PRINTMAKER_2111D",
            protocolVersion: 1,
            immutableName: "PRINTMAKER QA",
            customNamePresent: false,
            securityMode: 1,
            featureSetVersion: 1,
            superModel: 19_944,
            subModel: 1,
            hardwareVersion: "27154",
            setupState: 0,
            bornOnDatePresent: true
        );
    }

    /// Returns the qualified eight-field status request.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func statusRequest() -> Data {
        return Data([0x08, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x0A, 0x0B]);
    }

    /// Parses the observed fixed-width status fixture.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseStatus(_ response: Data) throws -> PrintMakerStatusModel {
        guard response.count == 21,
              response.first == 0x09 else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerStatusModel(
            systemFlags: 1,
            printStatus: response[7],
            batteryLevel: response[9],
            printProgress: response[11],
            currentJob: UInt16(response[13]) | UInt16(response[14]) << 8,
            batteryStatus: response[16],
            supplyType: response[18],
            supplyLevel: response[20]
        );
    }

    /// Creates the observed Print Start request.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func printStartRequest(jpegLength: UInt32) throws -> Data {
        guard jpegLength > 0 else {
            throw BluetoothGATTTransportError.writeFailed;
        }

        let length = jpegLength.littleEndian;
        return Data([
            0x0C, 0x01,
            UInt8(truncatingIfNeeded: length),
            UInt8(truncatingIfNeeded: length >> 8),
            UInt8(truncatingIfNeeded: length >> 16),
            UInt8(truncatingIfNeeded: length >> 24),
        ]);
    }

    /// Parses the observed allocation response.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parsePrintAllocation(
        _ response: Data
    ) throws -> PrintMakerAllocationModel {
        guard response.count == 4,
              response.first == 0x0D else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerAllocationModel(
            fileHandle: response[1],
            jobIdentifier: UInt16(response[2]) | UInt16(response[3]) << 8
        );
    }

    /// Creates exact-job cleanup.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func dropJobRequest(jobIdentifier: UInt16) -> Data {
        let identifier = jobIdentifier.littleEndian;
        return Data([
            0x32,
            UInt8(truncatingIfNeeded: identifier),
            UInt8(truncatingIfNeeded: identifier >> 8),
        ]);
    }

    /// Validates the observed empty cleanup acknowledgement.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseDropJobResponse(_ response: Data) throws {
        guard response == Data([0x33]) else {
            throw BluetoothGATTTransportError.notificationFailed;
        }
    }

    /// Maps supported requests to their paired responses.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func expectedResponseCommand(for request: Data) throws -> UInt8 {
        let mapping: [UInt8: UInt8] = [
            0x04: 0x05,
            0x08: 0x09,
            0x0A: 0x0B,
            0x0C: 0x0D,
            0x24: 0x25,
            0x32: 0x33,
        ];
        guard let command = request.first,
              let response = mapping[command] else {
            throw BluetoothGATTTransportError.writeFailed;
        }

        return response;
    }

    /// Classifies a complete response, error, or target event.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func classifyIncomingMessage(
        _ message: Data,
        expectedResponseCommand: UInt8
    ) throws -> PrintMakerIncomingMessageKindModel {
        switch message.first {
            case 0x01: return .deviceError;
            case 0x03: return .targetEvent;
            case expectedResponseCommand: return .expectedResponse;
            default: throw BluetoothGATTTransportError.notificationFailed;
        }
    }

    /// Parses command and reason from a device error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseDeviceError(
        _ message: Data
    ) throws -> PrintMakerDeviceErrorModel {
        guard message.count == 3,
              message.first == 0x01 else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerDeviceErrorModel(command: message[1], errorCode: message[2]);
    }

    /// Parses an unsolicited event identifier and payload.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func parseTargetEvent(
        _ message: Data
    ) throws -> PrintMakerTargetEventModel {
        guard message.count >= 3,
              message.first == 0x03 else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        return PrintMakerTargetEventModel(
            identifier: UInt16(message[1]) | UInt16(message[2]) << 8,
            payload: Data(message.dropFirst(3))
        );
    }

    /// Fragments a complete request using the qualified envelope header.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func fragment(
        _ message: Data,
        negotiatedPacketSize: Int,
        nativeWriteLimit: Int
    ) throws -> [Data] {
        let packetSize = min(negotiatedPacketSize, nativeWriteLimit);
        guard packetSize >= 2 else {
            throw BluetoothGATTTransportError.writeFailed;
        }

        let payloadSize = packetSize - 1;
        var packets: [Data] = [];
        var offset = 0;
        while offset < message.count {
            let length = min(payloadSize, message.count - offset);
            let sequence = UInt8(packets.count + 1);
            let isFinal = offset + length == message.count;
            var packet = Data([isFinal ? sequence | 0x80 : sequence]);
            packet.append(message[offset..<(offset + length)]);
            packets.append(packet);
            offset += length;
        }

        return packets;
    }

    /// Creates a stateful synthetic envelope assembler.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func makeEnvelopeAssembler(
        maximumMessageSize: Int,
        upstreamAcknowledgementPeriod: UInt8
    ) throws -> any PrintMakerEnvelopeAssembling {
        return SyntheticPrintMakerEnvelopeAssembler(
            maximumMessageSize: maximumMessageSize,
            upstreamAcknowledgementPeriod: upstreamAcknowledgementPeriod
        );
    }

    /// Applies the same safety transitions verified in Rust tests.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func transition(
        from state: PrintMakerSessionStateModel,
        event: PrintMakerSessionEventModel
    ) throws -> PrintMakerSessionStateModel {
        switch (state, event) {
            case (.disconnected, .beginConnection): return .configuringInterface;
            case (.configuringInterface, .interfaceConfigured): return .configuringConnection;
            case (.configuringConnection, .connectionConfigured): return .ready;
            case (.ready, .beginAllocation): return .allocatingJob;
            case (.allocatingJob, .allocationSucceeded): return .jobAllocated;
            case (.jobAllocated, .beginDrop),
                 (.recoveryRequired, .beginDrop): return .droppingJob;
            case (.droppingJob, .dropVerified): return .ready;
            case (.allocatingJob, .operationFailed),
                 (.jobAllocated, .operationFailed),
                 (.droppingJob, .operationFailed): return .recoveryRequired;
            case (.configuringInterface, .operationFailed),
                 (.configuringConnection, .operationFailed),
                 (.ready, .operationFailed): return .disconnected;
            case (.configuringInterface, .disconnected),
                 (.configuringConnection, .disconnected),
                 (.ready, .disconnected): return .disconnected;
            case (.allocatingJob, .disconnected),
                 (.jobAllocated, .disconnected),
                 (.droppingJob, .disconnected),
                 (.recoveryRequired, .disconnected): return .recoveryRequired;
            default: throw BluetoothGATTTransportError.notificationFailed;
        }
    }
}

/// Stateful synthetic decoder matching the qualified BLE envelope shape.
///
/// - Since: 1.0.0
///
private final class SyntheticPrintMakerEnvelopeAssembler: PrintMakerEnvelopeAssembling, @unchecked Sendable {
    /// Complete-message bound.
    ///
    /// - Since: 1.0.0
    ///
    private let maximumMessageSize: Int;

    /// Fragment acknowledgement cadence.
    ///
    /// - Since: 1.0.0
    ///
    private let upstreamAcknowledgementPeriod: UInt8;

    /// Next required fragment sequence.
    ///
    /// - Since: 1.0.0
    ///
    private var expectedSequence: UInt8 = 1;

    /// Incomplete response bytes.
    ///
    /// - Since: 1.0.0
    ///
    private var message = Data();

    /// Creates an empty decoder.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate init(
        maximumMessageSize: Int,
        upstreamAcknowledgementPeriod: UInt8
    ) {
        self.maximumMessageSize = maximumMessageSize;
        self.upstreamAcknowledgementPeriod = upstreamAcknowledgementPeriod;
    }

    /// Consumes one serialized notification packet.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func consume(_ packet: Data) throws -> PrintMakerEnvelopeEventModel {
        guard let header = packet.first else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        if packet == Data([0]) {
            return .acknowledgement;
        }

        let sequence = header & 0x7F;
        guard sequence == expectedSequence else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        message.append(packet.dropFirst());
        guard message.count <= maximumMessageSize else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        if header & 0x80 != 0 {
            let complete = message;
            try reset();
            return .message(complete);
        }

        expectedSequence += 1;
        return .fragmentAccepted(
            acknowledgementRequired: upstreamAcknowledgementPeriod != 0
                && sequence % upstreamAcknowledgementPeriod == 0
        );
    }

    /// Clears incomplete response state.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func reset() throws {
        expectedSequence = 1;
        message = Data();
    }
}
