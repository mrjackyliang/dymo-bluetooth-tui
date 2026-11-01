#if os(macOS)
import CoreBluetooth;
import Foundation;

///
/// PrintMaker Session Probe Result.
///
/// Carries the outcome of one explicitly enabled, non-printing HPLPP
/// qualification session.
///
/// - Since: 1.0.0
///
internal enum PrintMakerSessionProbeResult {
    ///
    /// PrintMaker Session Probe Result - Success.
    ///
    /// Carries redacted evidence for the requested qualification stop point.
    ///
    /// - Since: 1.0.0
    ///
    case success(String);

    ///
    /// PrintMaker Session Probe Result - Failure.
    ///
    /// Carries a bounded native or protocol failure description.
    ///
    /// - Since: 1.0.0
    ///
    case failure(String);
}

///
/// PrintMaker Session Probe Stop Point.
///
/// Selects the last read-only HPLPP response consumed before the qualification
/// probe disconnects. Staged probes isolate physical device behavior without
/// ever reaching a print command.
///
/// - Since: 1.0.0
///
internal enum PrintMakerSessionProbeStopPoint {
    /// Stop after BLE interface configuration response `0B`.
    ///
    /// - Since: 1.0.0
    ///
    case interfaceConfiguration;

    /// Stop after HPLPP connection setup response `25`.
    ///
    /// - Since: 1.0.0
    ///
    case connectionSetup;

    /// Stop after read-only identity response `05`.
    ///
    /// - Since: 1.0.0
    ///
    case identity;

    /// Stop after read-only status response `09`.
    ///
    /// - Since: 1.0.0
    ///
    case status;

    /// Stop after read-only job-list response `2D`.
    ///
    /// - Since: 1.0.0
    ///
    case jobs;

    /// Stop after read-only feature-table discovery and file transfer.
    ///
    /// - Since: 1.0.0
    ///
    case features;
}

///
/// PrintMaker Session Observation.
///
/// Stores non-content protocol evidence without Bluetooth addresses, serials,
/// device UUIDs, or free-form user values.
///
/// - Since: 1.0.0
///
internal struct PrintMakerSessionObservation {
    ///
    /// PrintMaker Session Observation - Packet Size.
    ///
    /// Contains the HPLPP BLE packet size selected by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let packetSize: UInt16;

    ///
    /// PrintMaker Session Observation - Upstream Acknowledgement Period.
    ///
    /// Contains the printer-requested response-fragment acknowledgement period.
    ///
    /// - Since: 1.0.0
    ///
    internal let upstreamAcknowledgementPeriod: UInt8;

    ///
    /// PrintMaker Session Observation - Maximum Target Message Size.
    ///
    /// Contains the negotiated maximum complete HPLPP message size.
    ///
    /// - Since: 1.0.0
    ///
    internal let maximumTargetMessageSize: UInt16;

    ///
    /// PrintMaker Session Observation - Security Level.
    ///
    /// Contains the HPLPP connection security level reported by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let securityLevel: UInt8;

    ///
    /// PrintMaker Session Observation - Identity.
    ///
    /// Contains the requested non-secret system attributes.
    ///
    /// - Since: 1.0.0
    ///
    internal let identity: PrintMakerIdentityObservation;

    ///
    /// PrintMaker Session Observation - Status.
    ///
    /// Contains fixed-width printer, battery, queue, and supply fields.
    ///
    /// - Since: 1.0.0
    ///
    internal let status: PrintMakerStatusObservation;

    ///
    /// PrintMaker Session Observation - Target Event Count.
    ///
    /// Counts unsolicited events without retaining unknown event payloads.
    ///
    /// - Since: 1.0.0
    ///
    internal let targetEventCount: Int;

    ///
    /// PrintMaker Session Observation - HPLPP Command Count.
    ///
    /// Counts every read-only negotiation or query command sent by the probe.
    ///
    /// - Since: 1.0.0
    ///
    internal let hplppCommandCount: Int;

    ///
    /// PrintMaker Session Observation - Redacted Description.
    ///
    /// Produces one deterministic evidence line without persistent identifiers.
    ///
    /// - Since: 1.0.0
    ///
    internal var redactedDescription: String {
        return "PRINTMAKER_SESSION_PROBE "
            + "packetSize=\(packetSize) "
            + "upstreamAck=\(upstreamAcknowledgementPeriod) "
            + "maxTargetMessage=\(maximumTargetMessageSize) "
            + "securityLevel=\(securityLevel) "
            + identity.redactedDescription + " "
            + status.redactedDescription + " "
            + "targetEvents=\(targetEventCount) "
            + "hplppCommandsSent=\(hplppCommandCount) printCommandsSent=0";
    }
}

///
/// PrintMaker Feature Observation.
///
/// Summarizes only protocol capability identifiers from the printer-owned
/// discovery table. It never retains or emits the raw table contents.
///
/// - Since: 1.0.0
///
internal struct PrintMakerFeatureObservation {
    /// Discovery table format reported by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let format: UInt8;

    /// Complete table byte count read from the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let byteCount: Int;

    /// Request command identifiers declared by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let requests: [UInt8];

    /// Status field identifiers declared by the printer.
    ///
    /// - Since: 1.0.0
    ///
    internal let statusFields: [UInt8];

    /// Redacted deterministic capability evidence.
    ///
    /// - Since: 1.0.0
    ///
    internal var redactedDescription: String {
        return "PRINTMAKER_FEATURE_PROBE "
            + "format=\(format) byteCount=\(byteCount) "
            + "requestCount=\(requests.count) "
            + "statusFieldCount=\(statusFields.count) "
            + "readStatus=\(requests.contains(0x08)) "
            + "printStart=\(requests.contains(0x0C)) "
            + "fileWrite=\(requests.contains(0x0E)) "
            + "listJobs=\(requests.contains(0x2C)) "
            + "writeJobProperty=\(requests.contains(0x30)) "
            + "dropJob=\(requests.contains(0x32))";
    }
}

///
/// PrintMaker Identity Observation.
///
/// Contains only non-secret device-family and version attributes requested by
/// the qualification probe.
///
/// - Since: 1.0.0
///
internal struct PrintMakerIdentityObservation {
    ///
    /// PrintMaker Identity Observation - Software Version.
    ///
    /// Contains the device firmware version string.
    ///
    /// - Since: 1.0.0
    ///
    internal var softwareVersion: String?;

    ///
    /// PrintMaker Identity Observation - Protocol Version.
    ///
    /// Contains the HPLPP protocol version.
    ///
    /// - Since: 1.0.0
    ///
    internal var protocolVersion: UInt16?;

    ///
    /// PrintMaker Identity Observation - Immutable Name.
    ///
    /// Contains the firmware-owned device-family name.
    ///
    /// - Since: 1.0.0
    ///
    internal var immutableName: String?;

    ///
    /// PrintMaker Identity Observation - Custom Name Present.
    ///
    /// Reports whether a user-editable name exists without retaining its value.
    ///
    /// - Since: 1.0.0
    ///
    internal var customNamePresent: Bool = false;

    ///
    /// PrintMaker Identity Observation - Security Mode.
    ///
    /// Contains the device security-mode value.
    ///
    /// - Since: 1.0.0
    ///
    internal var securityMode: UInt8?;

    ///
    /// PrintMaker Identity Observation - Feature Set Version.
    ///
    /// Contains the device feature-table version.
    ///
    /// - Since: 1.0.0
    ///
    internal var featureSetVersion: UInt16?;

    ///
    /// PrintMaker Identity Observation - Super Model.
    ///
    /// Contains the device-family identifier reported after connection.
    ///
    /// - Since: 1.0.0
    ///
    internal var superModel: UInt16?;

    ///
    /// PrintMaker Identity Observation - Sub Model.
    ///
    /// Contains the hardware sub-model identifier reported after connection.
    ///
    /// - Since: 1.0.0
    ///
    internal var subModel: UInt16?;

    ///
    /// PrintMaker Identity Observation - Hardware Version.
    ///
    /// Contains the firmware-reported hardware revision string.
    ///
    /// - Since: 1.0.0
    ///
    internal var hardwareVersion: String?;

    ///
    /// PrintMaker Identity Observation - Setup State.
    ///
    /// Contains the current device setup-state byte.
    ///
    /// - Since: 1.0.0
    ///
    internal var setupState: UInt8?;

    ///
    /// PrintMaker Identity Observation - Born-On Date Present.
    ///
    /// Confirms the manufacturing-time field without retaining its value.
    ///
    /// - Since: 1.0.0
    ///
    internal var bornOnDatePresent: Bool = false;

    ///
    /// PrintMaker Identity Observation - Redacted Description.
    ///
    /// Formats only release-relevant identity fields.
    ///
    /// - Since: 1.0.0
    ///
    internal var redactedDescription: String {
        let software = softwareVersion ?? "absent";
        let protocolValue = protocolVersion.map { protocolVersion in
            String(protocolVersion)
        } ?? "absent";
        let immutable = immutableName ?? "absent";
        let security = securityMode.map { securityMode in
            String(securityMode)
        } ?? "absent";
        let featureSet = featureSetVersion.map { featureSetVersion in
            String(featureSetVersion)
        } ?? "absent";
        let superModelValue = superModel.map { superModel in
            String(superModel)
        } ?? "absent";
        let subModelValue = subModel.map { subModel in
            String(subModel)
        } ?? "absent";
        let hardware = hardwareVersion ?? "absent";
        let setup = setupState.map { setupState in
            String(setupState)
        } ?? "absent";

        return "software=\(software) protocol=\(protocolValue) "
            + "immutableName=\(immutable) customNamePresent=\(customNamePresent) "
            + "identitySecurity=\(security) featureSet=\(featureSet) "
            + "superModel=\(superModelValue) subModel=\(subModelValue) "
            + "hardware=\(hardware) setup=\(setup) "
            + "bornOnDatePresent=\(bornOnDatePresent)";
    }
}

///
/// PrintMaker Status Observation.
///
/// Contains fixed-width fields selected to characterize the disconnected-ink
/// control state without requesting a free-form supply string.
///
/// - Since: 1.0.0
///
internal struct PrintMakerStatusObservation {
    ///
    /// PrintMaker Status Observation - System Flags.
    ///
    /// Contains the raw documented system-flag mask.
    ///
    /// - Since: 1.0.0
    ///
    internal var systemFlags: UInt32?;

    ///
    /// PrintMaker Status Observation - Print Status.
    ///
    /// Contains the raw print-state enumeration value.
    ///
    /// - Since: 1.0.0
    ///
    internal var printStatus: UInt8?;

    ///
    /// PrintMaker Status Observation - Battery Level.
    ///
    /// Contains the reported battery percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal var batteryLevel: UInt8?;

    ///
    /// PrintMaker Status Observation - Print Progress.
    ///
    /// Contains the reported current-job progress percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal var printProgress: UInt8?;

    ///
    /// PrintMaker Status Observation - Current Job.
    ///
    /// Contains the current HPLPP job identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal var currentJob: UInt16?;

    ///
    /// PrintMaker Status Observation - Battery Status.
    ///
    /// Contains the raw battery-state enumeration value.
    ///
    /// - Since: 1.0.0
    ///
    internal var batteryStatus: UInt8?;

    ///
    /// PrintMaker Status Observation - Queue Status.
    ///
    /// Contains the raw print-queue enumeration value.
    ///
    /// - Since: 1.0.0
    ///
    internal var queueStatus: UInt8?;

    ///
    /// PrintMaker Status Observation - Copy Progress.
    ///
    /// Contains the current-copy progress percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal var copyProgress: UInt8?;

    ///
    /// PrintMaker Status Observation - Host Count.
    ///
    /// Contains the number of hosts currently known to the device.
    ///
    /// - Since: 1.0.0
    ///
    internal var hostCount: UInt8?;

    ///
    /// PrintMaker Status Observation - Supply Type.
    ///
    /// Contains the raw supply-family enumeration value.
    ///
    /// - Since: 1.0.0
    ///
    internal var supplyType: UInt8?;

    ///
    /// PrintMaker Status Observation - Supply Level.
    ///
    /// Contains the reported supply percentage.
    ///
    /// - Since: 1.0.0
    ///
    internal var supplyLevel: UInt8?;

    ///
    /// PrintMaker Status Observation - Supply Version.
    ///
    /// Contains the supply protocol version.
    ///
    /// - Since: 1.0.0
    ///
    internal var supplyVersion: UInt16?;

    ///
    /// PrintMaker Status Observation - Cap Status.
    ///
    /// Contains the raw capped or uncapped state.
    ///
    /// - Since: 1.0.0
    ///
    internal var capStatus: UInt8?;

    ///
    /// PrintMaker Status Observation - Redacted Description.
    ///
    /// Formats every requested fixed-width status field.
    ///
    /// - Since: 1.0.0
    ///
    internal var redactedDescription: String {
        let flags = systemFlags.map { systemFlags in
            String(format: "0x%08X", systemFlags)
        } ?? "absent";

        return "systemFlags=\(flags) "
            + "printStatus=\(describe(printStatus)) "
            + "batteryLevel=\(describe(batteryLevel)) "
            + "printProgress=\(describe(printProgress)) "
            + "currentJob=\(describe(currentJob)) "
            + "batteryStatus=\(describe(batteryStatus)) "
            + "queueStatus=\(describe(queueStatus)) "
            + "copyProgress=\(describe(copyProgress)) "
            + "hostCount=\(describe(hostCount)) "
            + "supplyType=\(describe(supplyType)) "
            + "supplyLevel=\(describe(supplyLevel)) "
            + "supplyVersion=\(describe(supplyVersion)) "
            + "capStatus=\(describe(capStatus))";
    }

    ///
    /// PrintMaker Status Observation - Describe Value.
    ///
    /// Formats one optional integer without inventing a default.
    ///
    /// - Parameter value: Value.
    /// - Returns: Decimal value or an absent marker.
    ///
    /// - Since: 1.0.0
    ///
    private func describe<T: BinaryInteger>(_ value: T?) -> String {
        guard let value = value else {
            return "absent";
        }

        return String(value);
    }
}

///
/// PrintMaker Session Probe.
///
/// Owns a bounded Core Bluetooth connection, HPLPP negotiation, and read-only
/// identity/status sequence for qualification of the user's physical unit.
///
/// - Since: 1.0.0
///
internal final class PrintMakerSessionProbe: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    ///
    /// PrintMaker Session Probe - Service Identifier.
    ///
    /// Identifies the HPLPP primary service.
    ///
    /// - Since: 1.0.0
    ///
    private static let serviceIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-189221946209"
    );

    ///
    /// PrintMaker Session Probe - Transmit Identifier.
    ///
    /// Identifies the host-to-printer write characteristic.
    ///
    /// - Since: 1.0.0
    ///
    private static let transmitIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-DE55B3F9051E"
    );

    ///
    /// PrintMaker Session Probe - Receive Identifier.
    ///
    /// Identifies the printer-to-host notification characteristic.
    ///
    /// - Since: 1.0.0
    ///
    private static let receiveIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-772FA9983658"
    );

    ///
    /// PrintMaker Session Probe - Pairing Identifier.
    ///
    /// Identifies pairing control without reading it during this first session.
    ///
    /// - Since: 1.0.0
    ///
    private static let pairingIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-3DD5ACDD2EEE"
    );

    ///
    /// PrintMaker Session Probe - Central Manager.
    ///
    /// Owns the native central lifecycle for this bounded operation.
    ///
    /// - Since: 1.0.0
    ///
    private var centralManager: CBCentralManager?;

    ///
    /// PrintMaker Session Probe - Peripheral.
    ///
    /// Retains the verified physical unit for the session lifecycle.
    ///
    /// - Since: 1.0.0
    ///
    private var peripheral: CBPeripheral?;

    ///
    /// PrintMaker Session Probe - Transmit Characteristic.
    ///
    /// Carries serialized, acknowledged HPLPP envelopes to the printer.
    ///
    /// - Since: 1.0.0
    ///
    private var transmitCharacteristic: CBCharacteristic?;

    ///
    /// PrintMaker Session Probe - Receive Characteristic.
    ///
    /// Delivers HPLPP response fragments and target events.
    ///
    /// - Since: 1.0.0
    ///
    private var receiveCharacteristic: CBCharacteristic?;

    ///
    /// PrintMaker Session Probe - Timeout Work Item.
    ///
    /// Bounds the full scan, connection, negotiation, and read sequence.
    ///
    /// - Since: 1.0.0
    ///
    private var timeoutWorkItem: DispatchWorkItem?;

    ///
    /// PrintMaker Session Probe - Continuation.
    ///
    /// Resolves the complete asynchronous operation exactly once.
    ///
    /// - Since: 1.0.0
    ///
    private var continuation: CheckedContinuation<PrintMakerSessionProbeResult, Never>?;

    ///
    /// PrintMaker Session Probe - Expected Response Command.
    ///
    /// Routes responses while allowing unsolicited target events to interleave.
    ///
    /// - Since: 1.0.0
    ///
    private var expectedResponseCommand: UInt8?;

    ///
    /// PrintMaker Session Probe - Response Buffer.
    ///
    /// Reassembles one fragmented HPLPP response.
    ///
    /// - Since: 1.0.0
    ///
    private var responseBuffer: Data = Data();

    ///
    /// PrintMaker Session Probe - Expected Fragment Sequence.
    ///
    /// Validates the low seven bits of each BLE envelope header.
    ///
    /// - Since: 1.0.0
    ///
    private var expectedFragmentSequence: UInt8 = 1;

    ///
    /// PrintMaker Session Probe - Upstream Acknowledgement Period.
    ///
    /// Controls acknowledgement of non-final response fragments when requested.
    ///
    /// - Since: 1.0.0
    ///
    private var upstreamAcknowledgementPeriod: UInt8 = 0;

    ///
    /// PrintMaker Session Probe - Packet Size.
    ///
    /// Stores the negotiated HPLPP BLE packet size.
    ///
    /// - Since: 1.0.0
    ///
    private var packetSize: UInt16 = 20;

    ///
    /// PrintMaker Session Probe - Maximum Target Message Size.
    ///
    /// Stores the negotiated complete-message limit.
    ///
    /// - Since: 1.0.0
    ///
    private var maximumTargetMessageSize: UInt16 = 128;

    ///
    /// PrintMaker Session Probe - Security Level.
    ///
    /// Stores the negotiated HPLPP connection security level.
    ///
    /// - Since: 1.0.0
    ///
    private var securityLevel: UInt8 = 0;

    ///
    /// PrintMaker Session Probe - Identity.
    ///
    /// Stores parsed non-secret system attributes.
    ///
    /// - Since: 1.0.0
    ///
    private var identity: PrintMakerIdentityObservation?;

    ///
    /// PrintMaker Session Probe - Stop Point.
    ///
    /// Identifies the final read-only response for the current staged probe.
    ///
    /// - Since: 1.0.0
    ///
    private var stopPoint: PrintMakerSessionProbeStopPoint = .status;

    ///
    /// PrintMaker Session Probe - HPLPP Command Count.
    ///
    /// Counts all negotiation and query commands written during this session.
    ///
    /// - Since: 1.0.0
    ///
    private var hplppCommandCount: Int = 0;

    ///
    /// PrintMaker Session Probe - Feature File Handle.
    ///
    /// Retains the ephemeral read-only feature-table handle for chunk reads.
    ///
    /// - Since: 1.0.0
    ///
    private var featureFileHandle: UInt8?;

    ///
    /// PrintMaker Session Probe - Feature Format.
    ///
    /// Stores the JSON or binary format discriminator from feature discovery.
    ///
    /// - Since: 1.0.0
    ///
    private var featureFormat: UInt8?;

    ///
    /// PrintMaker Session Probe - Feature Data.
    ///
    /// Accumulates the bounded read-only table only for in-memory parsing.
    ///
    /// - Since: 1.0.0
    ///
    private var featureData: Data = Data();

    ///
    /// PrintMaker Session Probe - Target Event Count.
    ///
    /// Counts interleaved unsolicited events without retaining their payloads.
    ///
    /// - Since: 1.0.0
    ///
    private var targetEventCount: Int = 0;

    ///
    /// PrintMaker Session Probe - Run.
    ///
    /// Starts the opt-in, non-printing session from the signed app process.
    ///
    /// - Parameters:
    ///   - durationSeconds: Duration Seconds.
    ///   - stopPoint: Stop Point.
    /// - Returns: Redacted session evidence or a bounded failure.
    ///
    /// - Since: 1.0.0
    ///
    internal func run(
        durationSeconds: Double,
        stopPoint: PrintMakerSessionProbeStopPoint = .status
    ) async -> PrintMakerSessionProbeResult {
        guard continuation == nil else {
            return .failure("A PrintMaker session probe is already running.");
        }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation;
            self.stopPoint = stopPoint;
            centralManager = CBCentralManager(delegate: self, queue: nil);

            let timeoutWorkItem = DispatchWorkItem { [weak self] in
                guard let self = self else {
                    return;
                }

                self.finish(
                    result: .failure(
                        "The PrintMaker session probe did not finish within 25 seconds."
                    )
                );
            };
            self.timeoutWorkItem = timeoutWorkItem;

            DispatchQueue.main.asyncAfter(
                deadline: .now() + durationSeconds,
                execute: timeoutWorkItem
            );
        };
    }

    ///
    /// PrintMaker Session Probe - Central Manager Did Update State.
    ///
    /// Begins discovery when the native Bluetooth manager is ready.
    ///
    /// - Parameter central: Central.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
            case .unknown, .resetting: do {
                return;
            }

            case .poweredOn: do {
                central.scanForPeripherals(
                    withServices: nil,
                    options: [
                        CBCentralManagerScanOptionAllowDuplicatesKey: false,
                    ]
                );
            }

            case .unauthorized: do {
                finish(
                    result: .failure(
                        "Bluetooth access is not authorized for the signed Ivrato app."
                    )
                );
            }

            case .poweredOff: do {
                finish(result: .failure("Bluetooth is powered off on this Mac."));
            }

            case .unsupported: do {
                finish(result: .failure("Core Bluetooth is unavailable on this Mac."));
            }

            @unknown default: do {
                finish(result: .failure("Core Bluetooth returned an unknown state."));
            }
        }
    }

    ///
    /// PrintMaker Session Probe - Did Discover Peripheral.
    ///
    /// Selects only the physically verified HPLPP super-model before connecting.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - advertisementData: Advertisement Data.
    ///   - RSSI: RSSI.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let serviceDataRecords = advertisementData[
            CBAdvertisementDataServiceDataKey
        ] as? [CBUUID: Data] ?? [:];

        guard let serviceData = serviceDataRecords[Self.serviceIdentifier],
              serviceData.count >= 2 else {
            return;
        }

        let superModel = UInt16(serviceData[0])
            | (UInt16(serviceData[1]) << 8);

        guard superModel == 19_944,
              self.peripheral == nil else {
            return;
        }

        central.stopScan();
        self.peripheral = peripheral;
        peripheral.delegate = self;

        central.connect(peripheral);
    }

    ///
    /// PrintMaker Session Probe - Did Connect Peripheral.
    ///
    /// Requests the expected HPLPP primary service.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        peripheral.discoverServices([Self.serviceIdentifier]);
    }

    ///
    /// PrintMaker Session Probe - Did Fail To Connect.
    ///
    /// Resolves a native connection failure without retrying.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        finish(result: .failure("Core Bluetooth could not connect to the PrintMaker."));
    }

    ///
    /// PrintMaker Session Probe - Did Disconnect Peripheral.
    ///
    /// Reports a disconnect only while the session still has a pending result.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        guard continuation != nil else {
            return;
        }

        finish(
            result: .failure(
                "The PrintMaker disconnected before the session probe completed."
            )
        );
    }

    ///
    /// PrintMaker Session Probe - Did Discover Services.
    ///
    /// Resolves the expected primary service and requests required endpoints.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: Error?
    ) {
        guard error == nil,
              let services = peripheral.services,
              let service = services.first(where: { service in
                  service.uuid == Self.serviceIdentifier
              }) else {
            finish(result: .failure("The PrintMaker HPLPP service was unavailable."));
            return;
        }

        peripheral.discoverCharacteristics(
            [
                Self.transmitIdentifier,
                Self.receiveIdentifier,
                Self.pairingIdentifier,
            ],
            for: service
        );
    }

    ///
    /// PrintMaker Session Probe - Did Discover Characteristics.
    ///
    /// Retains TX and RX and subscribes before sending any HPLPP message.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - service: Service.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil,
              let characteristics = service.characteristics,
              let transmitCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == Self.transmitIdentifier
              }),
              let receiveCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == Self.receiveIdentifier
              }),
              characteristics.contains(where: { characteristic in
                  characteristic.uuid == Self.pairingIdentifier
              }) else {
            finish(
                result: .failure(
                    "The PrintMaker did not expose every expected HPLPP characteristic."
                )
            );
            return;
        }

        self.transmitCharacteristic = transmitCharacteristic;
        self.receiveCharacteristic = receiveCharacteristic;

        peripheral.setNotifyValue(true, for: receiveCharacteristic);
    }

    ///
    /// PrintMaker Session Probe - Did Update Notification State.
    ///
    /// Begins HPLPP interface configuration after RX subscription succeeds.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - characteristic: Characteristic.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == Self.receiveIdentifier,
              error == nil,
              characteristic.isNotifying else {
            finish(
                result: .failure(
                    "Core Bluetooth could not subscribe to PrintMaker responses."
                )
            );
            return;
        }

        sendMessage(
            Data([
                0x0A,
                0x01,
                0x00,
            ]),
            expecting: 0x0B
        );
    }

    ///
    /// PrintMaker Session Probe - Did Write Value.
    ///
    /// Fails on an acknowledged-write error; successful responses arrive on RX.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - characteristic: Characteristic.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil else {
            finish(result: .failure("A PrintMaker HPLPP write was not acknowledged."));
            return;
        }
    }

    ///
    /// PrintMaker Session Probe - Did Update Value.
    ///
    /// Reassembles HPLPP response fragments and ignores no-content ACK packets.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - characteristic: Characteristic.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == Self.receiveIdentifier,
              error == nil,
              let packet = characteristic.value else {
            finish(result: .failure("The PrintMaker returned an invalid notification."));
            return;
        }

        receive(packet: packet);
    }

    ///
    /// PrintMaker Session Probe - Receive Packet.
    ///
    /// Validates one BLE envelope fragment and routes a complete HPLPP message.
    ///
    /// - Parameter packet: Packet.
    ///
    /// - Since: 1.0.0
    ///
    private func receive(packet: Data) {
        guard !packet.isEmpty else {
            finish(result: .failure("The PrintMaker sent an empty BLE packet."));
            return;
        }

        if packet.count == 1 && packet[0] == 0 {
            return;
        }

        let header = packet[0];
        let sequence = header & 0x7F;
        let isFinal = (header & 0x80) != 0;

        guard sequence == expectedFragmentSequence else {
            finish(
                result: .failure(
                    "The PrintMaker returned an out-of-sequence HPLPP fragment."
                )
            );
            return;
        }

        responseBuffer.append(packet.dropFirst());

        if !isFinal {
            acknowledgeIfNeeded(sequence: sequence);
            expectedFragmentSequence += 1;
            return;
        }

        let message = responseBuffer;
        responseBuffer = Data();
        expectedFragmentSequence = 1;

        handle(message: message);
    }

    ///
    /// PrintMaker Session Probe - Acknowledge If Needed.
    ///
    /// Sends the one-byte transport acknowledgement only when requested by the
    /// negotiated upstream period.
    ///
    /// - Parameter sequence: Sequence.
    ///
    /// - Since: 1.0.0
    ///
    private func acknowledgeIfNeeded(sequence: UInt8) {
        guard upstreamAcknowledgementPeriod != 0,
              sequence % upstreamAcknowledgementPeriod == 0,
              let peripheral = peripheral,
              let transmitCharacteristic = transmitCharacteristic else {
            return;
        }

        peripheral.writeValue(
            Data([0x00]),
            for: transmitCharacteristic,
            type: .withResponse
        );
    }

    ///
    /// PrintMaker Session Probe - Handle Message.
    ///
    /// Advances the negotiation, identity, and status sequence while counting
    /// interleaved target events separately.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handle(message: Data) {
        guard let command = message.first else {
            finish(result: .failure("The PrintMaker returned an empty HPLPP message."));
            return;
        }

        if command == 0x03 {
            targetEventCount += 1;
            return;
        }

        if command == 0x01 {
            let commandHex = (message.count > 1)
                ? String(format: "%02X", message[1])
                : "absent";
            let errorHex = (message.count > 2)
                ? String(format: "%02X", message[2])
                : "absent";

            finish(
                result: .failure(
                    "The PrintMaker returned HPLPP error \(errorHex) for command \(commandHex)."
                )
            );
            return;
        }

        guard command == expectedResponseCommand else {
            finish(
                result: .failure(
                    "The PrintMaker returned an unexpected HPLPP response command."
                )
            );
            return;
        }

        switch command {
            case 0x0B: do {
                handleInterfaceConfiguration(message);
            }

            case 0x25: do {
                handleConnectionSetup(message);
            }

            case 0x05: do {
                handleIdentity(message);
            }

            case 0x09: do {
                handleStatus(message);
            }

            case 0x2D: do {
                handleJobs(message);
            }

            case 0x2B: do {
                handleFeatureDiscovery(message);
            }

            case 0x29: do {
                handleFeatureData(message);
            }

            default: do {
                finish(
                    result: .failure(
                        "The PrintMaker returned an unsupported qualification response."
                    )
                );
            }
        }
    }

    ///
    /// PrintMaker Session Probe - Handle Interface Configuration.
    ///
    /// Records BLE transport parameters and requests connection setup.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleInterfaceConfiguration(_ message: Data) {
        guard message.count >= 5,
              message[1] == 0x01 else {
            finish(
                result: .failure(
                    "The PrintMaker returned a malformed BLE interface response."
                )
            );
            return;
        }

        packetSize = UInt16(message[2]) | (UInt16(message[3]) << 8);
        upstreamAcknowledgementPeriod = message[4];

        if stopPoint == .interfaceConfiguration {
            finish(
                result: .success(
                    "PRINTMAKER_INTERFACE_PROBE "
                        + "packetSize=\(packetSize) "
                        + "upstreamAck=\(upstreamAcknowledgementPeriod) "
                        + "targetEvents=\(targetEventCount) "
                        + "hplppCommandsSent=\(hplppCommandCount) "
                        + "printCommandsSent=0"
                )
            );
            return;
        }

        sendMessage(
            Data([
                0x24,
                0x00,
                0x10,
            ]),
            expecting: 0x25
        );
    }

    ///
    /// PrintMaker Session Probe - Handle Connection Setup.
    ///
    /// Records negotiated message and security limits, then requests only
    /// non-secret identity attributes.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleConnectionSetup(_ message: Data) {
        guard message.count >= 4 else {
            finish(
                result: .failure(
                    "The PrintMaker returned a malformed connection-setup response."
                )
            );
            return;
        }

        maximumTargetMessageSize = UInt16(message[1])
            | (UInt16(message[2]) << 8);
        securityLevel = message[3];

        if stopPoint == .connectionSetup {
            finish(
                result: .success(
                    "PRINTMAKER_CONNECTION_PROBE "
                        + "packetSize=\(packetSize) "
                        + "upstreamAck=\(upstreamAcknowledgementPeriod) "
                        + "maxTargetMessage=\(maximumTargetMessageSize) "
                        + "securityLevel=\(securityLevel) "
                        + "targetEvents=\(targetEventCount) "
                        + "hplppCommandsSent=\(hplppCommandCount) "
                        + "printCommandsSent=0"
                )
            );
            return;
        }

        if stopPoint == .jobs {
            sendMessage(Data([0x2C]), expecting: 0x2D);
            return;
        }

        if stopPoint == .features {
            sendMessage(Data([0x2A]), expecting: 0x2B);
            return;
        }

        sendMessage(
            Data([
                0x04,
                0x01,
                0x02,
                0x03,
                0x04,
                0x07,
                0x08,
                0x09,
                0x0A,
                0x0C,
                0x0D,
                0x0E,
            ]),
            expecting: 0x05
        );
    }

    ///
    /// PrintMaker Session Probe - Handle Identity.
    ///
    /// Parses the selected attributes and requests fixed-width status fields.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleIdentity(_ message: Data) {
        guard let identity = parseIdentity(message.dropFirst()) else {
            finish(
                result: .failure(
                    "The PrintMaker returned malformed identity attributes."
                )
            );
            return;
        }

        self.identity = identity;

        if stopPoint == .identity {
            finish(
                result: .success(
                    "PRINTMAKER_IDENTITY_PROBE "
                        + "packetSize=\(packetSize) "
                        + "upstreamAck=\(upstreamAcknowledgementPeriod) "
                        + "maxTargetMessage=\(maximumTargetMessageSize) "
                        + "securityLevel=\(securityLevel) "
                        + identity.redactedDescription + " "
                        + "targetEvents=\(targetEventCount) "
                        + "hplppCommandsSent=\(hplppCommandCount) "
                        + "printCommandsSent=0"
                )
            );
            return;
        }

        sendMessage(
            Data([
                0x08,
                0x01,
                0x02,
                0x03,
                0x04,
                0x05,
                0x06,
                0x0A,
                0x0B,
            ]),
            expecting: 0x09
        );
    }

    ///
    /// PrintMaker Session Probe - Handle Status.
    ///
    /// Completes the non-printing probe after parsing the controlled red state.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleStatus(_ message: Data) {
        guard let identity = identity,
              let status = parseStatus(message.dropFirst()) else {
            finish(
                result: .failure(
                    "The PrintMaker returned malformed fixed-width status fields."
                )
            );
            return;
        }

        let observation = PrintMakerSessionObservation(
            packetSize: packetSize,
            upstreamAcknowledgementPeriod: upstreamAcknowledgementPeriod,
            maximumTargetMessageSize: maximumTargetMessageSize,
            securityLevel: securityLevel,
            identity: identity,
            status: status,
            targetEventCount: targetEventCount,
            hplppCommandCount: hplppCommandCount
        );

        finish(result: .success(observation.redactedDescription));
    }

    ///
    /// PrintMaker Session Probe - Handle Jobs.
    ///
    /// Counts the dedicated read-only job-list response without retaining job
    /// identifiers or modifying any printer-owned queue entry.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleJobs(_ message: Data) {
        let payloadLength = message.count - 1;

        guard payloadLength >= 0,
              payloadLength % 2 == 0 else {
            finish(
                result: .failure(
                    "The PrintMaker returned a malformed job-list response."
                )
            );
            return;
        }

        finish(
            result: .success(
                "PRINTMAKER_JOBS_PROBE "
                    + "jobCount=\(payloadLength / 2) "
                    + "targetEvents=\(targetEventCount) "
                    + "hplppCommandsSent=\(hplppCommandCount) "
                    + "printCommandsSent=0 jobsModified=0"
            )
        );
    }

    ///
    /// PrintMaker Session Probe - Handle Feature Discovery.
    ///
    /// Captures the ephemeral feature-table handle and starts read-only file
    /// transfer without exposing the table outside this process.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleFeatureDiscovery(_ message: Data) {
        guard message.count == 3,
              message[2] == 0x01 || message[2] == 0x02 else {
            finish(
                result: .failure(
                    "The PrintMaker returned malformed feature discovery metadata."
                )
            );
            return;
        }

        featureFileHandle = message[1];
        featureFormat = message[2];
        requestNextFeatureChunk();
    }

    ///
    /// PrintMaker Session Probe - Handle Feature Data.
    ///
    /// Validates and accumulates one bounded file-read chunk, then either asks
    /// for the next chunk or emits a redacted capability summary.
    ///
    /// - Parameter message: Message.
    ///
    /// - Since: 1.0.0
    ///
    private func handleFeatureData(_ message: Data) {
        guard let featureFileHandle = featureFileHandle,
              let featureFormat = featureFormat,
              message.count >= 6,
              message[1] == featureFileHandle else {
            finish(
                result: .failure(
                    "The PrintMaker returned malformed feature table data."
                )
            );
            return;
        }

        let remainingLength = UInt32(message[2])
            | (UInt32(message[3]) << 8)
            | (UInt32(message[4]) << 16)
            | (UInt32(message[5]) << 24);
        featureData.append(message.dropFirst(6));

        guard featureData.count <= 65_536,
              remainingLength <= 65_536 else {
            finish(result: .failure("The PrintMaker feature table exceeded 64 KiB."));
            return;
        }

        if remainingLength != 0 {
            requestNextFeatureChunk();
            return;
        }

        guard let observation = parseFeatureObservation(
            data: featureData,
            format: featureFormat
        ) else {
            finish(result: .failure("The PrintMaker feature table was malformed."));
            return;
        }

        finish(
            result: .success(
                observation.redactedDescription
                    + " targetEvents=\(targetEventCount) "
                    + "hplppCommandsSent=\(hplppCommandCount) "
                    + "printCommandsSent=0 jobsModified=0"
            )
        );
    }

    ///
    /// PrintMaker Session Probe - Request Next Feature Chunk.
    ///
    /// Sends a read-only file request for the discovered feature-table handle.
    ///
    /// - Since: 1.0.0
    ///
    private func requestNextFeatureChunk() {
        guard let featureFileHandle = featureFileHandle else {
            finish(result: .failure("The PrintMaker feature handle is unavailable."));
            return;
        }

        sendMessage(
            Data([
                0x28,
                featureFileHandle,
                0x01,
            ]),
            expecting: 0x29
        );
    }

    ///
    /// PrintMaker Session Probe - Parse Feature Observation.
    ///
    /// Extracts only request and status identifiers from JSON or binary feature
    /// data and discards every other vendor-defined field.
    ///
    /// - Parameters:
    ///   - data: Data.
    ///   - format: Format.
    /// - Returns: Redacted capability summary, or nil for malformed input.
    ///
    /// - Since: 1.0.0
    ///
    private func parseFeatureObservation(
        data: Data,
        format: UInt8
    ) -> PrintMakerFeatureObservation? {
        let identifiers: (requests: [UInt8], statusFields: [UInt8])?;

        switch format {
            case 0x01: do {
                identifiers = parseJSONFeatureIdentifiers(data: data);
            }

            case 0x02: do {
                identifiers = parseBinaryFeatureIdentifiers(data: data);
            }

            default: do {
                identifiers = nil;
            }
        }

        guard let identifiers = identifiers else {
            return nil;
        }

        return PrintMakerFeatureObservation(
            format: format,
            byteCount: data.count,
            requests: identifiers.requests,
            statusFields: identifiers.statusFields
        );
    }

    ///
    /// PrintMaker Session Probe - Parse JSON Feature Identifiers.
    ///
    /// Reads only the `requests` and `status` byte arrays from JSON discovery.
    ///
    /// - Parameter data: Data.
    /// - Returns: Extracted identifiers, or nil for malformed JSON.
    ///
    /// - Since: 1.0.0
    ///
    private func parseJSONFeatureIdentifiers(
        data: Data
    ) -> (requests: [UInt8], statusFields: [UInt8])? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let table = object as? [String: Any],
              let requestNumbers = table["requests"] as? [NSNumber],
              let statusNumbers = table["status"] as? [NSNumber] else {
            return nil;
        }

        let requests = requestNumbers.map(\.uint8Value);
        let statusFields = statusNumbers.map(\.uint8Value);

        return (requests, statusFields);
    }

    ///
    /// PrintMaker Session Probe - Parse Binary Feature Identifiers.
    ///
    /// Walks the feature table's bounded TLV envelope and reads only binary byte
    /// arrays with field codes `03` (requests) and `0D` (status).
    ///
    /// - Parameter data: Data.
    /// - Returns: Extracted identifiers, or nil for a malformed TLV.
    ///
    /// - Since: 1.0.0
    ///
    private func parseBinaryFeatureIdentifiers(
        data: Data
    ) -> (requests: [UInt8], statusFields: [UInt8])? {
        var index = 0;
        var requests: [UInt8]?;
        var statusFields: [UInt8]?;

        while index < data.count {
            guard index + 3 <= data.count else {
                return nil;
            }

            let field = data[index];
            let length = Int(data[index + 1]) | (Int(data[index + 2]) << 8);
            let payloadStart = index + 3;
            let payloadEnd = payloadStart + length;

            guard payloadEnd <= data.count else {
                return nil;
            }

            if field == 0x03 || field == 0x0D {
                guard let values = parseFeatureByteArray(
                    data: Data(data[payloadStart..<payloadEnd])
                ) else {
                    return nil;
                }

                if field == 0x03 {
                    requests = values;
                } else {
                    statusFields = values;
                }
            }

            index = payloadEnd;
        }

        guard let requests = requests,
              let statusFields = statusFields else {
            return nil;
        }

        return (requests, statusFields);
    }

    ///
    /// PrintMaker Session Probe - Parse Feature Byte Array.
    ///
    /// Decodes one variable-count array and rejects trailing or truncated data.
    ///
    /// - Parameter data: Data.
    /// - Returns: Byte array, or nil for malformed input.
    ///
    /// - Since: 1.0.0
    ///
    private func parseFeatureByteArray(data: Data) -> [UInt8]? {
        var cursor = PrintMakerByteCursor(data: data);

        guard let count = cursor.readVariableLength(),
              count >= 0 else {
            return nil;
        }

        var values: [UInt8] = [];
        values.reserveCapacity(count);

        for _ in 0..<count {
            guard let value = cursor.readByte() else {
                return nil;
            }

            values.append(value);
        }

        guard !cursor.hasRemaining else {
            return nil;
        }

        return values;
    }

    ///
    /// PrintMaker Session Probe - Send Message.
    ///
    /// Wraps one small qualification request in a final BLE envelope and sends
    /// it with acknowledgement. No request in this probe starts a print job.
    ///
    /// - Parameters:
    ///   - message: Message.
    ///   - responseCommand: Response Command.
    ///
    /// - Since: 1.0.0
    ///
    private func sendMessage(_ message: Data, expecting responseCommand: UInt8) {
        guard let peripheral = peripheral,
              let transmitCharacteristic = transmitCharacteristic else {
            finish(result: .failure("The PrintMaker TX endpoint is unavailable."));
            return;
        }

        let maximumWriteLength = peripheral.maximumWriteValueLength(
            for: .withResponse
        );
        let activePacketSize = Int(packetSize);
        var packet = Data([0x81]);
        packet.append(message);

        guard packet.count <= maximumWriteLength,
              packet.count <= activePacketSize else {
            finish(
                result: .failure(
                    "A qualification request exceeded the negotiated BLE packet size."
                )
            );
            return;
        }

        expectedResponseCommand = responseCommand;
        hplppCommandCount += 1;

        peripheral.writeValue(
            packet,
            for: transmitCharacteristic,
            type: .withResponse
        );
    }

    ///
    /// PrintMaker Session Probe - Parse Identity.
    ///
    /// Decodes the requested HPLPP identity fields and redacts the custom name.
    ///
    /// - Parameter bytes: Bytes.
    /// - Returns: Parsed identity fields, or nil for malformed data.
    ///
    /// - Since: 1.0.0
    ///
    private func parseIdentity(_ bytes: Data.SubSequence) -> PrintMakerIdentityObservation? {
        var cursor = PrintMakerByteCursor(data: Data(bytes));
        var identity = PrintMakerIdentityObservation();

        while cursor.hasRemaining {
            guard let field = cursor.readByte() else {
                return nil;
            }

            switch field {
                case 0x01: do {
                    guard let value = cursor.readString() else {
                        return nil;
                    }

                    identity.softwareVersion = value;
                }

                case 0x02: do {
                    identity.protocolVersion = cursor.readUInt16LittleEndian();
                }

                case 0x03: do {
                    identity.immutableName = cursor.readString();
                }

                case 0x04: do {
                    guard let value = cursor.readString() else {
                        return nil;
                    }

                    identity.customNamePresent = !value.isEmpty;
                }

                case 0x07: do {
                    identity.securityMode = cursor.readByte();
                }

                case 0x08: do {
                    identity.featureSetVersion = cursor.readUInt16LittleEndian();
                }

                case 0x09: do {
                    identity.superModel = cursor.readUInt16LittleEndian();
                }

                case 0x0A: do {
                    identity.subModel = cursor.readUInt16LittleEndian();
                }

                case 0x0C: do {
                    identity.hardwareVersion = cursor.readString();
                }

                case 0x0D: do {
                    identity.setupState = cursor.readByte();
                }

                case 0x0E: do {
                    guard cursor.readUInt32LittleEndian() != nil else {
                        return nil;
                    }

                    identity.bornOnDatePresent = true;
                }

                default: do {
                    return nil;
                }
            }
        }

        return identity;
    }

    ///
    /// PrintMaker Session Probe - Parse Status.
    ///
    /// Decodes the requested fixed-width status fields without free-form data.
    ///
    /// - Parameter bytes: Bytes.
    /// - Returns: Parsed status fields, or nil for malformed data.
    ///
    /// - Since: 1.0.0
    ///
    private func parseStatus(_ bytes: Data.SubSequence) -> PrintMakerStatusObservation? {
        var cursor = PrintMakerByteCursor(data: Data(bytes));
        var status = PrintMakerStatusObservation();

        while cursor.hasRemaining {
            guard let field = cursor.readByte() else {
                return nil;
            }

            switch field {
                case 0x01: do {
                    status.systemFlags = cursor.readUInt32LittleEndian();
                }

                case 0x02: do {
                    status.printStatus = cursor.readByte();
                }

                case 0x03: do {
                    status.batteryLevel = cursor.readByte();
                }

                case 0x04: do {
                    status.printProgress = cursor.readByte();
                }

                case 0x05: do {
                    status.currentJob = cursor.readUInt16LittleEndian();
                }

                case 0x06: do {
                    status.batteryStatus = cursor.readByte();
                }

                case 0x07: do {
                    status.queueStatus = cursor.readByte();
                }

                case 0x08: do {
                    status.copyProgress = cursor.readByte();
                }

                case 0x09: do {
                    status.hostCount = cursor.readByte();
                }

                case 0x0A: do {
                    status.supplyType = cursor.readByte();
                }

                case 0x0B: do {
                    status.supplyLevel = cursor.readByte();
                }

                case 0x0C: do {
                    status.supplyVersion = cursor.readUInt16LittleEndian();
                }

                case 0x0E: do {
                    status.capStatus = cursor.readByte();
                }

                default: do {
                    return nil;
                }
            }
        }

        return status;
    }

    ///
    /// PrintMaker Session Probe - Finish.
    ///
    /// Resolves once, stops scanning, and disconnects without leaving a session.
    ///
    /// - Parameter result: Result.
    ///
    /// - Since: 1.0.0
    ///
    private func finish(result: PrintMakerSessionProbeResult) {
        guard let continuation = continuation else {
            return;
        }

        self.continuation = nil;

        if let timeoutWorkItem = timeoutWorkItem {
            timeoutWorkItem.cancel();
        }

        timeoutWorkItem = nil;

        if let centralManager = centralManager {
            centralManager.stopScan();

            if let peripheral = peripheral {
                centralManager.cancelPeripheralConnection(peripheral);
            }
        }

        continuation.resume(returning: result);
    }
}

///
/// PrintMaker Byte Cursor.
///
/// Provides bounded little-endian and variable-length reads for qualification
/// responses without sharing platform objects or accepting truncated fields.
///
/// - Since: 1.0.0
///
private struct PrintMakerByteCursor {
    ///
    /// PrintMaker Byte Cursor - Data.
    ///
    /// Contains one complete reassembled HPLPP response payload.
    ///
    /// - Since: 1.0.0
    ///
    private let data: Data;

    ///
    /// PrintMaker Byte Cursor - Index.
    ///
    /// Tracks the next unread byte.
    ///
    /// - Since: 1.0.0
    ///
    private var index: Int = 0;

    ///
    /// PrintMaker Byte Cursor - Constructor.
    ///
    /// Stores a complete response payload at its initial position.
    ///
    /// - Parameter data: Data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate init(data: Data) {
        self.data = data;
    }

    ///
    /// PrintMaker Byte Cursor - Has Remaining.
    ///
    /// Reports whether another field identifier is available.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var hasRemaining: Bool {
        return index < data.count;
    }

    ///
    /// PrintMaker Byte Cursor - Read Byte.
    ///
    /// Reads one unsigned byte when available.
    ///
    /// - Returns: Byte, or nil at the end of data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate mutating func readByte() -> UInt8? {
        guard index < data.count else {
            return nil;
        }

        let value = data[index];
        index += 1;

        return value;
    }

    ///
    /// PrintMaker Byte Cursor - Read UInt16 Little Endian.
    ///
    /// Reads one bounded little-endian 16-bit value.
    ///
    /// - Returns: Value, or nil for truncated data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate mutating func readUInt16LittleEndian() -> UInt16? {
        guard let lower = readByte(),
              let upper = readByte() else {
            return nil;
        }

        return UInt16(lower) | (UInt16(upper) << 8);
    }

    ///
    /// PrintMaker Byte Cursor - Read UInt32 Little Endian.
    ///
    /// Reads one bounded little-endian 32-bit value.
    ///
    /// - Returns: Value, or nil for truncated data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate mutating func readUInt32LittleEndian() -> UInt32? {
        guard let first = readByte(),
              let second = readByte(),
              let third = readByte(),
              let fourth = readByte() else {
            return nil;
        }

        return UInt32(first)
            | (UInt32(second) << 8)
            | (UInt32(third) << 16)
            | (UInt32(fourth) << 24);
    }

    ///
    /// PrintMaker Byte Cursor - Read Variable Length.
    ///
    /// Reads the HPLPP base-128 unsigned length prefix with a five-byte bound.
    ///
    /// - Returns: Decoded length, or nil for malformed data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate mutating func readVariableLength() -> Int? {
        var result: Int = 0;
        var shift: Int = 0;

        for _ in 0..<5 {
            guard let byte = readByte() else {
                return nil;
            }

            result |= Int(byte & 0x7F) << shift;

            if (byte & 0x80) == 0 {
                return result;
            }

            shift += 7;
        }

        return nil;
    }

    ///
    /// PrintMaker Byte Cursor - Read String.
    ///
    /// Reads a bounded variable-length UTF-8 value.
    ///
    /// - Returns: Decoded string, or nil for malformed data.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate mutating func readString() -> String? {
        guard let length = readVariableLength(),
              length >= 0,
              index + length <= data.count else {
            return nil;
        }

        let stringData = data[index..<(index + length)];
        index += length;

        return String(data: stringData, encoding: .utf8);
    }
}
#endif
