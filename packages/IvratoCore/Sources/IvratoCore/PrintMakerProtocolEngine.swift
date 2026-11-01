import Foundation;

#if canImport(IvratoEngine)
import IvratoEngine;
#endif

/// Native-facing GATT identifiers supplied by the portable PrintMaker engine.
///
/// - Since: 1.0.0
///
internal struct PrintMakerGATTProfileModel: Equatable, Sendable {
    /// HPLPP service identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let serviceIdentifier: String;

    /// Host-to-printer characteristic identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let transmitIdentifier: String;

    /// Printer-to-host characteristic identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let receiveIdentifier: String;

    /// Read-only pairing-control characteristic identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let pairingIdentifier: String;

    /// Qualified PrintMaker family identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let superModel: UInt16;
}

/// Parsed service data used to identify a PrintMaker advertisement.
///
/// - Since: 1.0.0
///
internal struct PrintMakerAdvertisementModel: Equatable, Sendable {
    /// Advertised device-family identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let superModel: UInt16;

    /// Advertised availability and connection flags.
    ///
    /// - Since: 1.0.0
    ///
    internal let flags: UInt16;

    /// Optional advertised hardware-family identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let subModel: UInt16?;
}

/// BLE-envelope settings selected during interface configuration.
///
/// - Since: 1.0.0
///
internal struct PrintMakerInterfaceConfigurationModel: Equatable, Sendable {
    /// Maximum packet size declared by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let packetSize: UInt16;

    /// Response fragments between host acknowledgements.
    ///
    /// - Since: 1.0.0
    ///
    internal let upstreamAcknowledgementPeriod: UInt8;
}

/// HPLPP settings selected during connection setup.
///
/// - Since: 1.0.0
///
internal struct PrintMakerConnectionConfigurationModel: Equatable, Sendable {
    /// Maximum complete message accepted by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let maximumTargetMessageSize: UInt16;

    /// HPLPP security level selected by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let securityLevel: UInt8;
}

/// Redacted identity values needed for hardware-profile validation.
///
/// - Since: 1.0.0
///
internal struct PrintMakerIdentityModel: Equatable, Sendable {
    /// Firmware version.
    ///
    /// - Since: 1.0.0
    ///
    internal let softwareVersion: String?;

    /// HPLPP protocol version.
    ///
    /// - Since: 1.0.0
    ///
    internal let protocolVersion: UInt16?;

    /// Firmware-owned device-family name.
    ///
    /// - Since: 1.0.0
    ///
    internal let immutableName: String?;

    /// Whether a custom name exists without exposing its value.
    ///
    /// - Since: 1.0.0
    ///
    internal let customNamePresent: Bool;

    /// Identity security mode.
    ///
    /// - Since: 1.0.0
    ///
    internal let securityMode: UInt8?;

    /// Feature-table version.
    ///
    /// - Since: 1.0.0
    ///
    internal let featureSetVersion: UInt16?;

    /// Connected device-family identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let superModel: UInt16?;

    /// Connected hardware-family identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let subModel: UInt16?;

    /// Hardware revision.
    ///
    /// - Since: 1.0.0
    ///
    internal let hardwareVersion: String?;

    /// Firmware setup state.
    ///
    /// - Since: 1.0.0
    ///
    internal let setupState: UInt8?;

    /// Whether the printer supplied a born-on timestamp.
    ///
    /// - Since: 1.0.0
    ///
    internal let bornOnDatePresent: Bool;
}

/// Fixed-width PrintMaker status used by the generic adapter.
///
/// - Since: 1.0.0
///
internal struct PrintMakerStatusModel: Equatable, Sendable {
    /// Printer-wide status flags.
    ///
    /// - Since: 1.0.0
    ///
    internal let systemFlags: UInt32?;

    /// Current print-state identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let printStatus: UInt8?;

    /// Battery percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal let batteryLevel: UInt8?;

    /// Current job progress percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal let printProgress: UInt8?;

    /// Current job identifier, where zero means none.
    ///
    /// - Since: 1.0.0
    ///
    internal let currentJob: UInt16?;

    /// Battery-state identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let batteryStatus: UInt8?;

    /// Supply-type identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let supplyType: UInt8?;

    /// Supply percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal let supplyLevel: UInt8?;
}

/// File and job identifiers returned by Print Start.
///
/// - Since: 1.0.0
///
internal struct PrintMakerAllocationModel: Equatable, Sendable {
    /// Ephemeral file handle.
    ///
    /// - Since: 1.0.0
    ///
    internal let fileHandle: UInt8;

    /// Job identifier required for cleanup.
    ///
    /// - Since: 1.0.0
    ///
    internal let jobIdentifier: UInt16;
}

/// Printer-originated error fields retained for adapter policy.
///
/// - Since: 1.0.0
///
internal struct PrintMakerDeviceErrorModel: Equatable, Sendable {
    /// Rejected command.
    ///
    /// - Since: 1.0.0
    ///
    internal let command: UInt8;

    /// Device-defined reason code.
    ///
    /// - Since: 1.0.0
    ///
    internal let errorCode: UInt8;
}

/// Unsolicited target event retained without guessed semantics.
///
/// - Since: 1.0.0
///
internal struct PrintMakerTargetEventModel: Equatable, Sendable {
    /// Device-defined event identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let identifier: UInt16;

    /// Event payload.
    ///
    /// - Since: 1.0.0
    ///
    internal let payload: Data;
}

/// Complete-message routing result produced by the portable engine.
///
/// - Since: 1.0.0
///
internal enum PrintMakerIncomingMessageKindModel: Equatable, Sendable {
    /// Response matching the active request.
    ///
    /// - Since: 1.0.0
    ///
    case expectedResponse;

    /// Printer-originated error response.
    ///
    /// - Since: 1.0.0
    ///
    case deviceError;

    /// Unsolicited target event.
    ///
    /// - Since: 1.0.0
    ///
    case targetEvent;
}

/// Result of consuming one BLE envelope notification.
///
/// - Since: 1.0.0
///
internal enum PrintMakerEnvelopeEventModel: Equatable, Sendable {
    /// Standalone transport acknowledgement.
    ///
    /// - Since: 1.0.0
    ///
    case acknowledgement;

    /// Non-final fragment accepted by the decoder.
    ///
    /// - Since: 1.0.0
    ///
    case fragmentAccepted(acknowledgementRequired: Bool);

    /// Complete reassembled HPLPP message.
    ///
    /// - Since: 1.0.0
    ///
    case message(Data);
}

/// Portable PrintMaker connection and cleanup state.
///
/// - Since: 1.0.0
///
internal enum PrintMakerSessionStateModel: Equatable, Sendable {
    /// No native connection is owned.
    ///
    /// - Since: 1.0.0
    ///
    case disconnected;

    /// Interface configuration is pending.
    ///
    /// - Since: 1.0.0
    ///
    case configuringInterface;

    /// Connection setup is pending.
    ///
    /// - Since: 1.0.0
    ///
    case configuringConnection;

    /// The session can issue operations.
    ///
    /// - Since: 1.0.0
    ///
    case ready;

    /// Print allocation is pending and may already own a device job.
    ///
    /// - Since: 1.0.0
    ///
    case allocatingJob;

    /// A known job requires transfer or explicit cleanup.
    ///
    /// - Since: 1.0.0
    ///
    case jobAllocated;

    /// JPEG bytes are being transferred.
    ///
    /// - Since: 1.0.0
    ///
    case transferring;

    /// Transfer completed while physical completion remains unproven.
    ///
    /// - Since: 1.0.0
    ///
    case awaitingPhysicalCompletion;

    /// Drop acknowledgement and post-drop status are pending.
    ///
    /// - Since: 1.0.0
    ///
    case droppingJob;

    /// Cleanup must succeed before a cartridge can be used safely.
    ///
    /// - Since: 1.0.0
    ///
    case recoveryRequired;
}

/// Events accepted by the portable PrintMaker lifecycle.
///
/// - Since: 1.0.0
///
internal enum PrintMakerSessionEventModel: Equatable, Sendable {
    /// Native connection began.
    ///
    /// - Since: 1.0.0
    ///
    case beginConnection;

    /// Interface configuration completed.
    ///
    /// - Since: 1.0.0
    ///
    case interfaceConfigured;

    /// Connection setup completed.
    ///
    /// - Since: 1.0.0
    ///
    case connectionConfigured;

    /// Print allocation began.
    ///
    /// - Since: 1.0.0
    ///
    case beginAllocation;

    /// Print allocation returned identifiers.
    ///
    /// - Since: 1.0.0
    ///
    case allocationSucceeded;

    /// JPEG transfer began.
    ///
    /// - Since: 1.0.0
    ///
    case beginTransfer;

    /// JPEG transfer completed.
    ///
    /// - Since: 1.0.0
    ///
    case transferSucceeded;

    /// Status proved that the physical job completed.
    ///
    /// - Since: 1.0.0
    ///
    case physicalCompletionVerified;

    /// Explicit cleanup began.
    ///
    /// - Since: 1.0.0
    ///
    case beginDrop;

    /// Cleanup and post-drop status completed.
    ///
    /// - Since: 1.0.0
    ///
    case dropVerified;

    /// The active operation failed.
    ///
    /// - Since: 1.0.0
    ///
    case operationFailed;

    /// Native transport disconnected.
    ///
    /// - Since: 1.0.0
    ///
    case disconnected;
}

/// Portable stateful BLE-envelope decoder boundary.
///
/// - Since: 1.0.0
///
internal protocol PrintMakerEnvelopeAssembling: Sendable {
    /// Consumes one notification packet.
    ///
    /// - Since: 1.0.0
    ///
    func consume(_ packet: Data) throws -> PrintMakerEnvelopeEventModel;

    /// Clears an incomplete response after failure or disconnect.
    ///
    /// - Since: 1.0.0
    ///
    func reset() throws;
}

/// Device protocol boundary consumed by native transport and adapter code.
///
/// - Since: 1.0.0
///
internal protocol PrintMakerProtocolEngine: Sendable {
    /// Qualified GATT coordinates and family discriminator.
    ///
    /// - Since: 1.0.0
    ///
    var gattProfile: PrintMakerGATTProfileModel { get };

    /// Parses advertisement service data.
    ///
    /// - Since: 1.0.0
    ///
    func parseAdvertisement(_ serviceData: Data) throws -> PrintMakerAdvertisementModel;

    /// Creates the initial interface request.
    ///
    /// - Since: 1.0.0
    ///
    func interfaceConfigurationRequest() -> Data;

    /// Parses interface configuration.
    ///
    /// - Since: 1.0.0
    ///
    func parseInterfaceConfiguration(
        _ response: Data
    ) throws -> PrintMakerInterfaceConfigurationModel;

    /// Creates HPLPP connection setup.
    ///
    /// - Since: 1.0.0
    ///
    func connectionSetupRequest(maximumHostMessageSize: UInt16) throws -> Data;

    /// Parses HPLPP connection setup.
    ///
    /// - Since: 1.0.0
    ///
    func parseConnectionSetup(
        _ response: Data
    ) throws -> PrintMakerConnectionConfigurationModel;

    /// Creates the redacted identity request.
    ///
    /// - Since: 1.0.0
    ///
    func identityRequest() -> Data;

    /// Parses redacted identity values.
    ///
    /// - Since: 1.0.0
    ///
    func parseIdentity(_ response: Data) throws -> PrintMakerIdentityModel;

    /// Creates the qualified status request.
    ///
    /// - Since: 1.0.0
    ///
    func statusRequest() -> Data;

    /// Parses fixed-width status values.
    ///
    /// - Since: 1.0.0
    ///
    func parseStatus(_ response: Data) throws -> PrintMakerStatusModel;

    /// Creates a non-empty Print Start request.
    ///
    /// - Since: 1.0.0
    ///
    func printStartRequest(jpegLength: UInt32) throws -> Data;

    /// Parses Print Start allocation identifiers.
    ///
    /// - Since: 1.0.0
    ///
    func parsePrintAllocation(_ response: Data) throws -> PrintMakerAllocationModel;

    /// Creates cleanup for one known job.
    ///
    /// - Since: 1.0.0
    ///
    func dropJobRequest(jobIdentifier: UInt16) -> Data;

    /// Validates the drop acknowledgement.
    ///
    /// - Since: 1.0.0
    ///
    func parseDropJobResponse(_ response: Data) throws;

    /// Returns the paired response command for a request.
    ///
    /// - Since: 1.0.0
    ///
    func expectedResponseCommand(for request: Data) throws -> UInt8;

    /// Classifies a complete response, error, or target event.
    ///
    /// - Since: 1.0.0
    ///
    func classifyIncomingMessage(
        _ message: Data,
        expectedResponseCommand: UInt8
    ) throws -> PrintMakerIncomingMessageKindModel;

    /// Parses a printer-originated error response.
    ///
    /// - Since: 1.0.0
    ///
    func parseDeviceError(_ message: Data) throws -> PrintMakerDeviceErrorModel;

    /// Parses an unsolicited target event.
    ///
    /// - Since: 1.0.0
    ///
    func parseTargetEvent(_ message: Data) throws -> PrintMakerTargetEventModel;

    /// Fragments one complete message for native BLE writes.
    ///
    /// - Since: 1.0.0
    ///
    func fragment(
        _ message: Data,
        negotiatedPacketSize: Int,
        nativeWriteLimit: Int
    ) throws -> [Data];

    /// Creates a stateful response-envelope decoder.
    ///
    /// - Since: 1.0.0
    ///
    func makeEnvelopeAssembler(
        maximumMessageSize: Int,
        upstreamAcknowledgementPeriod: UInt8
    ) throws -> any PrintMakerEnvelopeAssembling;

    /// Advances the portable cleanup lifecycle.
    ///
    /// - Since: 1.0.0
    ///
    func transition(
        from state: PrintMakerSessionStateModel,
        event: PrintMakerSessionEventModel
    ) throws -> PrintMakerSessionStateModel;
}

#if canImport(IvratoEngine)
/// Rust-backed response-envelope decoder used by qualification clients.
///
/// - Since: 1.0.0
///
internal final class RustPrintMakerEnvelopeAssembler: PrintMakerEnvelopeAssembling, @unchecked Sendable {
    /// Generated UniFFI object that owns the portable decoder state.
    ///
    /// - Since: 1.0.0
    ///
    private let assembler: IvratoEngine.PrintMakerEnvelopeAssembler;

    /// Creates the generated decoder with negotiated bounds.
    ///
    /// - Since: 1.0.0
    ///
    internal init(maximumMessageSize: UInt32, upstreamAcknowledgementPeriod: UInt8) throws {
        self.assembler = try IvratoEngine.PrintMakerEnvelopeAssembler(
            maximumMessageSize: maximumMessageSize,
            upstreamAcknowledgementPeriod: upstreamAcknowledgementPeriod
        );
    }

    /// Converts a generated decoder event into an IvratoCore model.
    ///
    /// - Since: 1.0.0
    ///
    internal func consume(_ packet: Data) throws -> PrintMakerEnvelopeEventModel {
        let event = try assembler.consume(packet: packet);
        switch event.kind {
            case .acknowledgement: do {
                return .acknowledgement;
            }

            case .fragmentAccepted: do {
                return .fragmentAccepted(
                    acknowledgementRequired: event.acknowledgementRequired
                );
            }

            case .message: do {
                guard let message = event.message else {
                    throw EngineError.InvalidPrintMakerProtocol;
                }

                return .message(message);
            }
        }
    }

    /// Clears the generated decoder after failure or disconnect.
    ///
    /// - Since: 1.0.0
    ///
    internal func reset() throws {
        try assembler.reset();
    }
}

/// Rust-backed implementation of all portable PrintMaker protocol rules.
///
/// - Since: 1.0.0
///
internal struct RustPrintMakerProtocolEngine: PrintMakerProtocolEngine {
    /// Qualified GATT coordinates sourced from Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal var gattProfile: PrintMakerGATTProfileModel {
        let profile = IvratoEngine.printmakerGattProfile();
        return PrintMakerGATTProfileModel(
            serviceIdentifier: profile.serviceIdentifier,
            transmitIdentifier: profile.transmitIdentifier,
            receiveIdentifier: profile.receiveIdentifier,
            pairingIdentifier: profile.pairingIdentifier,
            superModel: profile.superModel
        );
    }

    /// Creates the stateless generated-engine translator.
    ///
    /// - Since: 1.0.0
    ///
    internal init() {}

    /// Parses advertisement service data through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseAdvertisement(
        _ serviceData: Data
    ) throws -> PrintMakerAdvertisementModel {
        let advertisement = try IvratoEngine.parsePrintmakerAdvertisement(
            serviceData: serviceData
        );
        return PrintMakerAdvertisementModel(
            superModel: advertisement.superModel,
            flags: advertisement.flags,
            subModel: advertisement.subModel
        );
    }

    /// Creates the initial interface request through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func interfaceConfigurationRequest() -> Data {
        return IvratoEngine.encodePrintmakerInterfaceConfigurationRequest();
    }

    /// Parses interface negotiation through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseInterfaceConfiguration(
        _ response: Data
    ) throws -> PrintMakerInterfaceConfigurationModel {
        let configuration = try IvratoEngine.parsePrintmakerInterfaceConfigurationResponse(
            message: response
        );
        return PrintMakerInterfaceConfigurationModel(
            packetSize: configuration.packetSize,
            upstreamAcknowledgementPeriod: configuration.upstreamAcknowledgementPeriod
        );
    }

    /// Creates connection setup through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func connectionSetupRequest(
        maximumHostMessageSize: UInt16
    ) throws -> Data {
        return try IvratoEngine.encodePrintmakerConnectionSetupRequest(
            maximumHostMessageSize: maximumHostMessageSize
        );
    }

    /// Parses connection negotiation through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseConnectionSetup(
        _ response: Data
    ) throws -> PrintMakerConnectionConfigurationModel {
        let configuration = try IvratoEngine.parsePrintmakerConnectionSetupResponse(
            message: response
        );
        return PrintMakerConnectionConfigurationModel(
            maximumTargetMessageSize: configuration.maximumTargetMessageSize,
            securityLevel: configuration.securityLevel
        );
    }

    /// Creates the redacted identity request through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func identityRequest() -> Data {
        return IvratoEngine.encodePrintmakerIdentityRequest();
    }

    /// Parses redacted identity values through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseIdentity(_ response: Data) throws -> PrintMakerIdentityModel {
        let identity = try IvratoEngine.parsePrintmakerIdentityResponse(message: response);
        return PrintMakerIdentityModel(
            softwareVersion: identity.softwareVersion,
            protocolVersion: identity.protocolVersion,
            immutableName: identity.immutableName,
            customNamePresent: identity.customNamePresent,
            securityMode: identity.securityMode,
            featureSetVersion: identity.featureSetVersion,
            superModel: identity.superModel,
            subModel: identity.subModel,
            hardwareVersion: identity.hardwareVersion,
            setupState: identity.setupState,
            bornOnDatePresent: identity.bornOnDatePresent
        );
    }

    /// Creates the qualified status request through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func statusRequest() -> Data {
        return IvratoEngine.encodePrintmakerStatusRequest();
    }

    /// Parses qualified status through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseStatus(_ response: Data) throws -> PrintMakerStatusModel {
        let status = try IvratoEngine.parsePrintmakerStatusResponse(message: response);
        return PrintMakerStatusModel(
            systemFlags: status.systemFlags,
            printStatus: status.printStatus,
            batteryLevel: status.batteryLevel,
            printProgress: status.printProgress,
            currentJob: status.currentJob,
            batteryStatus: status.batteryStatus,
            supplyType: status.supplyType,
            supplyLevel: status.supplyLevel
        );
    }

    /// Creates a Print Start allocation request through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func printStartRequest(jpegLength: UInt32) throws -> Data {
        return try IvratoEngine.encodePrintmakerPrintStartRequest(jpegLength: jpegLength);
    }

    /// Parses Print Start allocation through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parsePrintAllocation(_ response: Data) throws -> PrintMakerAllocationModel {
        let allocation = try IvratoEngine.parsePrintmakerPrintStartResponse(message: response);
        return PrintMakerAllocationModel(
            fileHandle: allocation.fileHandle,
            jobIdentifier: allocation.jobIdentifier
        );
    }

    /// Creates exact-job cleanup through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func dropJobRequest(jobIdentifier: UInt16) -> Data {
        return IvratoEngine.encodePrintmakerDropJobRequest(jobIdentifier: jobIdentifier);
    }

    /// Validates a drop acknowledgement through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseDropJobResponse(_ response: Data) throws {
        try IvratoEngine.parsePrintmakerDropJobResponse(message: response);
    }

    /// Resolves a supported request's paired response command through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func expectedResponseCommand(for request: Data) throws -> UInt8 {
        return try IvratoEngine.expectedPrintmakerResponseCommand(request: request);
    }

    /// Classifies a complete incoming message through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func classifyIncomingMessage(
        _ message: Data,
        expectedResponseCommand: UInt8
    ) throws -> PrintMakerIncomingMessageKindModel {
        let kind = try IvratoEngine.classifyPrintmakerIncomingMessage(
            message: message,
            expectedResponseCommand: expectedResponseCommand
        );
        switch kind {
            case .expectedResponse: do {
                return .expectedResponse;
            }

            case .deviceError: do {
                return .deviceError;
            }

            case .targetEvent: do {
                return .targetEvent;
            }
        }
    }

    /// Parses a device error through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseDeviceError(_ message: Data) throws -> PrintMakerDeviceErrorModel {
        let error = try IvratoEngine.parsePrintmakerError(message: message);
        return PrintMakerDeviceErrorModel(
            command: error.command,
            errorCode: error.errorCode
        );
    }

    /// Parses a target event through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func parseTargetEvent(_ message: Data) throws -> PrintMakerTargetEventModel {
        let event = try IvratoEngine.parsePrintmakerTargetEvent(message: message);
        return PrintMakerTargetEventModel(
            identifier: event.identifier,
            payload: event.payload
        );
    }

    /// Fragments a complete message through Rust.
    ///
    /// - Since: 1.0.0
    ///
    internal func fragment(
        _ message: Data,
        negotiatedPacketSize: Int,
        nativeWriteLimit: Int
    ) throws -> [Data] {
        guard let packetSize = UInt32(exactly: negotiatedPacketSize),
              let writeLimit = UInt32(exactly: nativeWriteLimit) else {
            throw EngineError.InvalidPrintMakerProtocol;
        }

        return try IvratoEngine.fragmentPrintmakerMessage(
            message: message,
            negotiatedPacketSize: packetSize,
            nativeWriteLimit: writeLimit
        );
    }

    /// Creates a Rust-owned stateful envelope decoder.
    ///
    /// - Since: 1.0.0
    ///
    internal func makeEnvelopeAssembler(
        maximumMessageSize: Int,
        upstreamAcknowledgementPeriod: UInt8
    ) throws -> any PrintMakerEnvelopeAssembling {
        guard let messageSize = UInt32(exactly: maximumMessageSize) else {
            throw EngineError.InvalidPrintMakerProtocol;
        }

        return try RustPrintMakerEnvelopeAssembler(
            maximumMessageSize: messageSize,
            upstreamAcknowledgementPeriod: upstreamAcknowledgementPeriod
        );
    }

    /// Advances the Rust-owned cleanup lifecycle.
    ///
    /// - Since: 1.0.0
    ///
    internal func transition(
        from state: PrintMakerSessionStateModel,
        event: PrintMakerSessionEventModel
    ) throws -> PrintMakerSessionStateModel {
        let result = try IvratoEngine.transitionPrintmakerSession(
            state: state.generatedValue,
            event: event.generatedValue
        );
        return result.coreValue;
    }
}

/// Generated lifecycle conversion kept beside the Rust-backed implementation.
///
/// - Since: 1.0.0
///
private extension PrintMakerSessionStateModel {
    /// Generated UniFFI value.
    ///
    /// - Since: 1.0.0
    ///
    var generatedValue: IvratoEngine.PrintMakerSessionState {
        switch self {
            case .disconnected: return .disconnected;
            case .configuringInterface: return .configuringInterface;
            case .configuringConnection: return .configuringConnection;
            case .ready: return .ready;
            case .allocatingJob: return .allocatingJob;
            case .jobAllocated: return .jobAllocated;
            case .transferring: return .transferring;
            case .awaitingPhysicalCompletion: return .awaitingPhysicalCompletion;
            case .droppingJob: return .droppingJob;
            case .recoveryRequired: return .recoveryRequired;
        }
    }
}

/// Generated event conversion kept beside the Rust-backed implementation.
///
/// - Since: 1.0.0
///
private extension PrintMakerSessionEventModel {
    /// Generated UniFFI value.
    ///
    /// - Since: 1.0.0
    ///
    var generatedValue: IvratoEngine.PrintMakerSessionEvent {
        switch self {
            case .beginConnection: return .beginConnection;
            case .interfaceConfigured: return .interfaceConfigured;
            case .connectionConfigured: return .connectionConfigured;
            case .beginAllocation: return .beginAllocation;
            case .allocationSucceeded: return .allocationSucceeded;
            case .beginTransfer: return .beginTransfer;
            case .transferSucceeded: return .transferSucceeded;
            case .physicalCompletionVerified: return .physicalCompletionVerified;
            case .beginDrop: return .beginDrop;
            case .dropVerified: return .dropVerified;
            case .operationFailed: return .operationFailed;
            case .disconnected: return .disconnected;
        }
    }
}

/// Core-model conversion for generated lifecycle values.
///
/// - Since: 1.0.0
///
private extension IvratoEngine.PrintMakerSessionState {
    /// IvratoCore value.
    ///
    /// - Since: 1.0.0
    ///
    var coreValue: PrintMakerSessionStateModel {
        switch self {
            case .disconnected: return .disconnected;
            case .configuringInterface: return .configuringInterface;
            case .configuringConnection: return .configuringConnection;
            case .ready: return .ready;
            case .allocatingJob: return .allocatingJob;
            case .jobAllocated: return .jobAllocated;
            case .transferring: return .transferring;
            case .awaitingPhysicalCompletion: return .awaitingPhysicalCompletion;
            case .droppingJob: return .droppingJob;
            case .recoveryRequired: return .recoveryRequired;
        }
    }
}
#endif
