#if os(macOS)
import AppKit;
import CoreBluetooth;
import Foundation;
import IvratoCore;
import SwiftUI;

///
/// PrintMaker Qualification Probe View.
///
/// Runs an explicitly enabled, passive PrintMaker discovery from the normal
/// signed Ivrato application without loading ordinary app device sessions.
///
/// - Since: 1.0.0
///
internal struct PrintMakerQualificationProbeView: View {
    ///
    /// PrintMaker Qualification Probe View - Mode.
    ///
    /// Selects the explicitly requested passive or endpoint qualification gate.
    ///
    /// - Since: 1.0.0
    ///
    internal let mode: String;

    ///
    /// PrintMaker Qualification Probe View - Status.
    ///
    /// Presents the bounded probe phase while the signed app is visible.
    ///
    /// - Since: 1.0.0
    ///
    @State private var status: String = "Looking for the PrintMaker…";

    /// Prevents a second allocation/drop request while one is active.
    ///
    /// - Since: 1.0.0
    ///
    @State private var isAllocationDropRunning: Bool = false;

    /// Keeps the manual qualification gate one-shot after any terminal result.
    ///
    /// - Since: 1.0.0
    ///
    @State private var hasAllocationDropCompleted: Bool = false;

    ///
    /// PrintMaker Qualification Probe View - Constructor.
    ///
    /// Stores the explicit qualification mode supplied by the invoking process.
    ///
    /// - Parameter mode: Mode.
    ///
    /// - Since: 1.0.0
    ///
    internal init(mode: String) {
        self.mode = mode;
        if mode == "allocation-drop" {
            self._status = State(
                initialValue: "Disconnect the ink cartridge before continuing."
            );
        }
    }

    ///
    /// PrintMaker Qualification Probe View - Body.
    ///
    /// Keeps qualification visibly separate from Ivrato's ordinary UI. Manual
    /// allocation/drop results remain visible and become one-shot; passive
    /// probes terminate after writing one redacted result.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(spacing: 12) {
            if mode == "allocation-drop" {
                Image(systemName: "printer.dotmatrix")
                    .font(.system(size: 34))
                    .foregroundStyle(.orange);
            } else {
                ProgressView()
            }

            Text("PrintMaker qualification")
                .font(.headline);

            Text(status)
                .foregroundStyle(.secondary);

            if mode == "allocation-drop" {
                Text(
                    "This sends no image bytes. It allocates one job, drops the exact returned identifier, and requires current job zero."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420);

                Button("Run allocation and drop") {
                    Task {
                        await runAllocationDropQualification();
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    isAllocationDropRunning || hasAllocationDropCompleted
                );
            }
        }
        .padding(32)
        .frame(minWidth: 460, minHeight: 240)
        .task {
            guard mode != "allocation-drop" else {
                return;
            }

            await runProbe();
        };
    }

    /// Runs the portable-engine allocation/drop gate after explicit UI action.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    private func runAllocationDropQualification() async {
        guard !isAllocationDropRunning else {
            return;
        }

        isAllocationDropRunning = true;
        status = "Discovering and validating the disconnected PrintMaker…";

        do {
            let result = try await PrintMakerAllocationDropQualifier().run();
            status = "Allocation job \(result.jobIdentifier) was dropped; "
                + "current job is \(result.finalCurrentJob).";
            writeOutput(
                "PRINTMAKER_ALLOCATION_DROP_OK "
                    + "job=\(result.jobIdentifier) "
                    + "finalCurrentJob=\(result.finalCurrentJob) rasterBytes=0"
            );
        } catch {
            status = error.localizedDescription;
            writeOutput(
                "PRINTMAKER_ALLOCATION_DROP_ERROR \(error.localizedDescription)"
            );
        }

        isAllocationDropRunning = false;
        hasAllocationDropCompleted = true;
    }

    ///
    /// PrintMaker Qualification Probe View - Run Probe.
    ///
    /// Performs one passive scan, emits only protocol-relevant metadata, and
    /// exits without connecting to or writing to the printer.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    private func runProbe() async {
        if mode == "session"
            || mode == "session-visible"
            || mode == "session-interface"
            || mode == "session-connection"
            || mode == "session-identity"
            || mode == "session-jobs"
            || mode == "session-features" {
            await runSessionProbe();
            return;
        }

        if mode == "endpoints" {
            await runEndpointProbe();
            return;
        }

        let probe = PrintMakerPassiveProbe();
        let result = await probe.run(durationSeconds: 10);

        switch result {
            case .success(let observation): do {
                status = "PrintMaker advertisement verified.";
                writeOutput(observation.redactedDescription);
            }

            case .failure(let message): do {
                status = message;
                writeOutput("PRINTMAKER_PASSIVE_PROBE_ERROR \(message)");
            }
        }

        try? await Task.sleep(for: .milliseconds(750));
        NSApplication.shared.terminate(nil);
    }

    ///
    /// PrintMaker Qualification Probe View - Run Session Probe.
    ///
    /// Negotiates the non-printing HPLPP session and reads redacted identity
    /// plus fixed-width status fields without starting or transferring a job.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    private func runSessionProbe() async {
        let stopPoint: PrintMakerSessionProbeStopPoint;

        switch mode {
            case "session-interface": do {
                stopPoint = .interfaceConfiguration;
                status = "Checking PrintMaker interface configuration…";
            }

            case "session-connection": do {
                stopPoint = .connectionSetup;
                status = "Checking PrintMaker connection setup…";
            }

            case "session-identity": do {
                stopPoint = .identity;
                status = "Reading PrintMaker identity…";
            }

            case "session-jobs": do {
                stopPoint = .jobs;
                status = "Reading the PrintMaker job list…";
            }

            case "session-features": do {
                stopPoint = .features;
                status = "Reading PrintMaker capabilities…";
            }

            default: do {
                stopPoint = .status;
                status = "Reading PrintMaker identity and status…";
            }
        }

        let probe = PrintMakerSessionProbe();
        let result = await probe.run(durationSeconds: 25, stopPoint: stopPoint);

        switch result {
            case .success(let output): do {
                status = mode == "session-visible"
                    ? output
                    : "PrintMaker read-only stage verified.";
                writeOutput(output);
            }

            case .failure(let message): do {
                status = message;
                writeOutput("PRINTMAKER_SESSION_PROBE_ERROR \(message)");
            }
        }

        guard mode != "session-visible" else {
            return;
        }

        try? await Task.sleep(for: .milliseconds(750));
        NSApplication.shared.terminate(nil);
    }

    ///
    /// PrintMaker Qualification Probe View - Run Endpoint Probe.
    ///
    /// Connects only far enough to verify the expected GATT service,
    /// characteristics, notification subscription, and native write limit.
    /// It sends no HPLPP command or characteristic payload.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    private func runEndpointProbe() async {
        status = "Verifying PrintMaker Bluetooth endpoints…";

        let probe = PrintMakerEndpointProbe();
        let result = await probe.run(durationSeconds: 15);

        switch result {
            case .success(let observation): do {
                status = "PrintMaker Bluetooth endpoints verified.";
                writeOutput(observation.redactedDescription);
            }

            case .failure(let message): do {
                status = message;
                writeOutput("PRINTMAKER_ENDPOINT_PROBE_ERROR \(message)");
            }
        }

        try? await Task.sleep(for: .milliseconds(750));
        NSApplication.shared.terminate(nil);
    }

    ///
    /// PrintMaker Qualification Probe View - Write Output.
    ///
    /// Writes one complete result line so the invoking terminal can preserve
    /// qualification evidence without collecting unrelated Bluetooth data.
    ///
    /// - Parameter output: Output.
    ///
    /// - Since: 1.0.0
    ///
    private func writeOutput(_ output: String) {
        let outputData = Data("\(output)\n".utf8);

        if let resultPath = ProcessInfo.processInfo.environment[
            "IVRATO_PRINTMAKER_QUALIFICATION_RESULT_PATH"
        ], !resultPath.isEmpty {
            do {
                try outputData.write(
                    to: URL(fileURLWithPath: resultPath),
                    options: .atomic
                );
            } catch {
                let failureData = Data(
                    "Unable to persist the qualification result: \(error.localizedDescription)\n".utf8
                );
                try? FileHandle.standardError.write(contentsOf: failureData);
            }
        }

        do {
            try FileHandle.standardOutput.write(contentsOf: outputData);
        } catch {
            assertionFailure("Unable to write the qualification result.");
        }
    }
}

///
/// PrintMaker Passive Probe Result.
///
/// Resolves a bounded native scan without exposing Core Bluetooth objects to
/// the qualification view.
///
/// - Since: 1.0.0
///
private enum PrintMakerPassiveProbeResult {
    ///
    /// PrintMaker Passive Probe Result - Success.
    ///
    /// Carries one advertisement verified by protocol metadata.
    ///
    /// - Since: 1.0.0
    ///
    case success(PrintMakerPassiveObservation);

    ///
    /// PrintMaker Passive Probe Result - Failure.
    ///
    /// Carries a bounded permission, availability, or discovery failure.
    ///
    /// - Since: 1.0.0
    ///
    case failure(String);
}

///
/// PrintMaker Passive Observation.
///
/// Stores non-content advertisement facts without retaining the persistent
/// Core Bluetooth peripheral identifier or unrelated nearby-device metadata.
///
/// - Since: 1.0.0
///
private struct PrintMakerPassiveObservation {
    ///
    /// PrintMaker Passive Observation - Local Name.
    ///
    /// Contains the optional human-readable advertisement name.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let localName: String;

    ///
    /// PrintMaker Passive Observation - Service Data.
    ///
    /// Contains only the PrintMaker HPLPP service-data value.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let serviceData: Data;

    ///
    /// PrintMaker Passive Observation - Super Model.
    ///
    /// Identifies the HPLPP device family using its little-endian service-data
    /// field.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let superModel: UInt16;

    ///
    /// PrintMaker Passive Observation - Flags.
    ///
    /// Carries the owned, public, and accepting-connection advertisement bits.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let flags: UInt16;

    ///
    /// PrintMaker Passive Observation - Sub Model.
    ///
    /// Identifies the optional hardware sub-model advertised by this unit.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let subModel: UInt16?;

    ///
    /// PrintMaker Passive Observation - Signal Strength.
    ///
    /// Records approximate received signal strength for test diagnostics.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let signalStrength: Int;

    ///
    /// PrintMaker Passive Observation - Redacted Description.
    ///
    /// Formats only protocol-relevant fields and deliberately omits the Core
    /// Bluetooth identifier and every unrelated nearby device.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var redactedDescription: String {
        let serviceDataHex = serviceData.map { serviceDataByte in
            String(format: "%02X", serviceDataByte)
        }.joined(separator: " ");
        let subModelDescription = subModel.map { subModel in
            String(subModel)
        } ?? "absent";
        let displayName = (localName.isEmpty) ? "unnamed" : localName;

        return "PRINTMAKER_PASSIVE_PROBE name=\(displayName) "
            + "serviceData=\(serviceDataHex) superModel=\(superModel) "
            + "flags=0x\(String(format: "%04X", flags)) "
            + "subModel=\(subModelDescription) rssi=\(signalStrength)";
    }
}

///
/// PrintMaker Passive Probe.
///
/// Owns one bounded Core Bluetooth scan and returns only an advertisement whose
/// service metadata identifies the PrintMaker HPLPP device family.
///
/// - Since: 1.0.0
///
private final class PrintMakerPassiveProbe: NSObject, CBCentralManagerDelegate {
    ///
    /// PrintMaker Passive Probe - HPLPP Service Identifier.
    ///
    /// Identifies the service advertised by compatible PrintMaker hardware.
    ///
    /// - Since: 1.0.0
    ///
    private static let serviceIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-189221946209"
    );

    ///
    /// PrintMaker Passive Probe - Central Manager.
    ///
    /// Owns the native scan for the complete qualification operation.
    ///
    /// - Since: 1.0.0
    ///
    private var centralManager: CBCentralManager?;

    ///
    /// PrintMaker Passive Probe - Timeout Work Item.
    ///
    /// Bounds discovery when no matching advertisement is available.
    ///
    /// - Since: 1.0.0
    ///
    private var timeoutWorkItem: DispatchWorkItem?;

    ///
    /// PrintMaker Passive Probe - Continuation.
    ///
    /// Resolves the asynchronous qualification operation exactly once.
    ///
    /// - Since: 1.0.0
    ///
    private var continuation: CheckedContinuation<PrintMakerPassiveProbeResult, Never>?;

    ///
    /// PrintMaker Passive Probe - Run.
    ///
    /// Creates Core Bluetooth after explicit qualification opt-in and waits for
    /// either one verified advertisement or the requested deadline.
    ///
    /// - Parameter durationSeconds: Duration Seconds.
    /// - Returns: Redacted discovery success or bounded failure.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func run(durationSeconds: Double) async -> PrintMakerPassiveProbeResult {
        guard continuation == nil else {
            return .failure("A PrintMaker qualification probe is already running.");
        }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation;
            centralManager = CBCentralManager(delegate: self, queue: nil);
            let timeoutWorkItem = DispatchWorkItem { [weak self] in
                guard let self = self else {
                    return;
                }

                self.finish(
                    result: .failure(
                        "No PrintMaker HPLPP advertisement appeared within 10 seconds."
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
    /// PrintMaker Passive Probe - Central Manager Did Update State.
    ///
    /// Begins an unfiltered native scan only after Bluetooth becomes ready. The
    /// discovery callback discards every non-HPLPP advertisement immediately.
    ///
    /// - Parameter central: Central.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManagerDidUpdateState(_ central: CBCentralManager) {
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
    /// PrintMaker Passive Probe - Did Discover Peripheral.
    ///
    /// Selects only advertisements carrying the expected HPLPP service and
    /// decodes the service-data model record without retaining an identifier.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - advertisementData: Advertisement Data.
    ///   - RSSI: RSSI.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let serviceIdentifiers = advertisementData[
            CBAdvertisementDataServiceUUIDsKey
        ] as? [CBUUID] ?? [];
        let overflowServiceIdentifiers = advertisementData[
            CBAdvertisementDataOverflowServiceUUIDsKey
        ] as? [CBUUID] ?? [];
        let serviceDataRecords = advertisementData[
            CBAdvertisementDataServiceDataKey
        ] as? [CBUUID: Data] ?? [:];
        let serviceData = serviceDataRecords[Self.serviceIdentifier];
        let hasHPLPPService = serviceIdentifiers.contains(Self.serviceIdentifier)
            || overflowServiceIdentifiers.contains(Self.serviceIdentifier)
            || serviceData != nil;

        guard hasHPLPPService,
              let serviceData = serviceData,
              let decodedRecord = decodeServiceData(serviceData) else {
            return;
        }

        let localName = advertisementData[
            CBAdvertisementDataLocalNameKey
        ] as? String ?? peripheral.name ?? "";
        let observation = PrintMakerPassiveObservation(
            localName: localName,
            serviceData: serviceData,
            superModel: decodedRecord.superModel,
            flags: decodedRecord.flags,
            subModel: decodedRecord.subModel,
            signalStrength: RSSI.intValue
        );

        guard observation.superModel == 19_944 else {
            return;
        }

        finish(result: .success(observation));
    }

    ///
    /// PrintMaker Passive Probe - Decode Service Data.
    ///
    /// Parses the little-endian super-model, flags, and optional sub-model from
    /// the bounded HPLPP advertisement record.
    ///
    /// - Parameter serviceData: Service Data.
    /// - Returns: Decoded protocol fields, or nil for a short record.
    ///
    /// - Since: 1.0.0
    ///
    private func decodeServiceData(
        _ serviceData: Data
    ) -> (superModel: UInt16, flags: UInt16, subModel: UInt16?)? {
        guard serviceData.count >= 4 else {
            return nil;
        }

        let superModel = UInt16(serviceData[0])
            | (UInt16(serviceData[1]) << 8);
        let flags = UInt16(serviceData[2])
            | (UInt16(serviceData[3]) << 8);
        let subModel: UInt16?;

        if serviceData.count >= 6 {
            subModel = UInt16(serviceData[4])
                | (UInt16(serviceData[5]) << 8);
        } else if serviceData.count == 5 {
            subModel = UInt16(serviceData[4]);
        } else {
            subModel = nil;
        }

        return (superModel, flags, subModel);
    }

    ///
    /// PrintMaker Passive Probe - Finish.
    ///
    /// Resolves the bounded scan exactly once and stops all Bluetooth activity.
    ///
    /// - Parameter result: Result.
    ///
    /// - Since: 1.0.0
    ///
    private func finish(result: PrintMakerPassiveProbeResult) {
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
        }

        continuation.resume(returning: result);
    }
}

///
/// PrintMaker Endpoint Probe Result.
///
/// Resolves endpoint discovery without exposing Core Bluetooth objects to the
/// qualification view.
///
/// - Since: 1.0.0
///
private enum PrintMakerEndpointProbeResult {
    ///
    /// PrintMaker Endpoint Probe Result - Success.
    ///
    /// Carries the required endpoint properties and native write limit.
    ///
    /// - Since: 1.0.0
    ///
    case success(PrintMakerEndpointObservation);

    ///
    /// PrintMaker Endpoint Probe Result - Failure.
    ///
    /// Carries a bounded native discovery or connection failure.
    ///
    /// - Since: 1.0.0
    ///
    case failure(String);
}

///
/// PrintMaker Endpoint Observation.
///
/// Stores protocol-relevant GATT properties without retaining the peripheral
/// identifier or advertisement address suffix.
///
/// - Since: 1.0.0
///
private struct PrintMakerEndpointObservation {
    ///
    /// PrintMaker Endpoint Observation - TX Properties.
    ///
    /// Contains the host-to-printer characteristic property mask.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let transmitProperties: UInt;

    ///
    /// PrintMaker Endpoint Observation - RX Properties.
    ///
    /// Contains the printer-to-host characteristic property mask.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let receiveProperties: UInt;

    ///
    /// PrintMaker Endpoint Observation - Pairing Properties.
    ///
    /// Contains the pairing-control characteristic property mask.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let pairingProperties: UInt;

    ///
    /// PrintMaker Endpoint Observation - Maximum Write Length.
    ///
    /// Contains Core Bluetooth's acknowledged-write limit for this connection.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let maximumWriteLength: Int;

    ///
    /// PrintMaker Endpoint Observation - Notifications Enabled.
    ///
    /// Confirms that Core Bluetooth subscribed to the expected RX endpoint.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate let notificationsEnabled: Bool;

    ///
    /// PrintMaker Endpoint Observation - Redacted Description.
    ///
    /// Formats endpoint facts without identifiers or nearby-device metadata.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var redactedDescription: String {
        let transmitHex = String(transmitProperties, radix: 16, uppercase: true);
        let receiveHex = String(receiveProperties, radix: 16, uppercase: true);
        let pairingHex = String(pairingProperties, radix: 16, uppercase: true);

        return "PRINTMAKER_ENDPOINT_PROBE service=verified "
            + "txProperties=0x\(transmitHex) rxProperties=0x\(receiveHex) "
            + "pairingProperties=0x\(pairingHex) "
            + "maxWriteWithResponse=\(maximumWriteLength) "
            + "notifications=\(notificationsEnabled) commandsSent=0";
    }
}

///
/// PrintMaker Endpoint Probe.
///
/// Discovers the verified PrintMaker advertisement, connects, resolves the
/// expected GATT endpoints, subscribes to RX, and disconnects without sending
/// an HPLPP command or reading pairing control.
///
/// - Since: 1.0.0
///
private final class PrintMakerEndpointProbe: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    ///
    /// PrintMaker Endpoint Probe - Service Identifier.
    ///
    /// Identifies the PrintMaker HPLPP primary service.
    ///
    /// - Since: 1.0.0
    ///
    private static let serviceIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-189221946209"
    );

    ///
    /// PrintMaker Endpoint Probe - Transmit Identifier.
    ///
    /// Identifies the host-to-printer write characteristic.
    ///
    /// - Since: 1.0.0
    ///
    private static let transmitIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-DE55B3F9051E"
    );

    ///
    /// PrintMaker Endpoint Probe - Receive Identifier.
    ///
    /// Identifies the printer-to-host notification characteristic.
    ///
    /// - Since: 1.0.0
    ///
    private static let receiveIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-772FA9983658"
    );

    ///
    /// PrintMaker Endpoint Probe - Pairing Identifier.
    ///
    /// Identifies the pairing-control read characteristic.
    ///
    /// - Since: 1.0.0
    ///
    private static let pairingIdentifier = CBUUID(
        string: "6822D239-7B61-4718-BDC1-3DD5ACDD2EEE"
    );

    ///
    /// PrintMaker Endpoint Probe - Central Manager.
    ///
    /// Owns the native central lifecycle for this bounded operation.
    ///
    /// - Since: 1.0.0
    ///
    private var centralManager: CBCentralManager?;

    ///
    /// PrintMaker Endpoint Probe - Peripheral.
    ///
    /// Retains only the verified PrintMaker during connection and discovery.
    ///
    /// - Since: 1.0.0
    ///
    private var peripheral: CBPeripheral?;

    ///
    /// PrintMaker Endpoint Probe - Receive Characteristic.
    ///
    /// Retains the verified notification endpoint until subscription completes.
    ///
    /// - Since: 1.0.0
    ///
    private var receiveCharacteristic: CBCharacteristic?;

    ///
    /// PrintMaker Endpoint Probe - Pending Observation.
    ///
    /// Retains endpoint properties while RX notification subscription completes.
    ///
    /// - Since: 1.0.0
    ///
    private var pendingObservation: PrintMakerEndpointObservation?;

    ///
    /// PrintMaker Endpoint Probe - Timeout Work Item.
    ///
    /// Bounds scanning, connection, discovery, and notification subscription.
    ///
    /// - Since: 1.0.0
    ///
    private var timeoutWorkItem: DispatchWorkItem?;

    ///
    /// PrintMaker Endpoint Probe - Continuation.
    ///
    /// Resolves the complete asynchronous operation exactly once.
    ///
    /// - Since: 1.0.0
    ///
    private var continuation: CheckedContinuation<PrintMakerEndpointProbeResult, Never>?;

    ///
    /// PrintMaker Endpoint Probe - Run.
    ///
    /// Starts a bounded endpoint-only connection from the signed app process.
    ///
    /// - Parameter durationSeconds: Duration Seconds.
    /// - Returns: Redacted endpoint evidence or a bounded failure.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func run(durationSeconds: Double) async -> PrintMakerEndpointProbeResult {
        guard continuation == nil else {
            return .failure("A PrintMaker endpoint probe is already running.");
        }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation;
            centralManager = CBCentralManager(delegate: self, queue: nil);

            let timeoutWorkItem = DispatchWorkItem { [weak self] in
                guard let self = self else {
                    return;
                }

                self.finish(
                    result: .failure(
                        "The PrintMaker endpoint probe did not finish within 15 seconds."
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
    /// PrintMaker Endpoint Probe - Central Manager Did Update State.
    ///
    /// Begins candidate discovery when Core Bluetooth becomes ready.
    ///
    /// - Parameter central: Central.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManagerDidUpdateState(_ central: CBCentralManager) {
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
    /// PrintMaker Endpoint Probe - Did Discover Peripheral.
    ///
    /// Connects only to an advertisement whose HPLPP model record identifies
    /// the verified PrintMaker super-model.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - advertisementData: Advertisement Data.
    ///   - RSSI: RSSI.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManager(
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
    /// PrintMaker Endpoint Probe - Did Connect Peripheral.
    ///
    /// Requests only the expected HPLPP primary service after connection.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        peripheral.discoverServices([Self.serviceIdentifier]);
    }

    ///
    /// PrintMaker Endpoint Probe - Did Fail To Connect.
    ///
    /// Resolves a native connection failure without retrying or changing state.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        finish(result: .failure("Core Bluetooth could not connect to the PrintMaker."));
    }

    ///
    /// PrintMaker Endpoint Probe - Did Disconnect Peripheral.
    ///
    /// Reports an unexpected disconnect while endpoint discovery remains active.
    ///
    /// - Parameters:
    ///   - central: Central.
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        guard continuation != nil else {
            return;
        }

        finish(
            result: .failure(
                "The PrintMaker disconnected before endpoint discovery completed."
            )
        );
    }

    ///
    /// PrintMaker Endpoint Probe - Did Discover Services.
    ///
    /// Resolves the expected primary service and requests its characteristics.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func peripheral(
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
    /// PrintMaker Endpoint Probe - Did Discover Characteristics.
    ///
    /// Verifies all required endpoints and subscribes to RX without sending a
    /// characteristic payload.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - service: Service.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func peripheral(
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
              let pairingCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == Self.pairingIdentifier
              }) else {
            finish(
                result: .failure(
                    "The PrintMaker did not expose every expected HPLPP characteristic."
                )
            );
            return;
        }

        self.receiveCharacteristic = receiveCharacteristic;
        pendingObservation = PrintMakerEndpointObservation(
            transmitProperties: transmitCharacteristic.properties.rawValue,
            receiveProperties: receiveCharacteristic.properties.rawValue,
            pairingProperties: pairingCharacteristic.properties.rawValue,
            maximumWriteLength: peripheral.maximumWriteValueLength(
                for: .withResponse
            ),
            notificationsEnabled: false
        );

        peripheral.setNotifyValue(true, for: receiveCharacteristic);
    }

    ///
    /// PrintMaker Endpoint Probe - Did Update Notification State.
    ///
    /// Completes after Core Bluetooth confirms RX notification subscription.
    ///
    /// - Parameters:
    ///   - peripheral: Peripheral.
    ///   - characteristic: Characteristic.
    ///   - error: Error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == Self.receiveIdentifier,
              error == nil,
              characteristic.isNotifying,
              let pendingObservation = pendingObservation else {
            finish(
                result: .failure(
                    "Core Bluetooth could not subscribe to PrintMaker responses."
                )
            );
            return;
        }

        let observation = PrintMakerEndpointObservation(
            transmitProperties: pendingObservation.transmitProperties,
            receiveProperties: pendingObservation.receiveProperties,
            pairingProperties: pendingObservation.pairingProperties,
            maximumWriteLength: pendingObservation.maximumWriteLength,
            notificationsEnabled: true
        );

        finish(result: .success(observation));
    }

    ///
    /// PrintMaker Endpoint Probe - Finish.
    ///
    /// Resolves once, stops scanning, and disconnects the verified peripheral.
    ///
    /// - Parameter result: Result.
    ///
    /// - Since: 1.0.0
    ///
    private func finish(result: PrintMakerEndpointProbeResult) {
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
#endif
