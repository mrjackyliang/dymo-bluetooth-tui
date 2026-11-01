import CoreBluetooth;
import Foundation;
import OSLog;

///
/// Bluetooth GATT Advertisement.
///
/// Carries transport facts without exposing Core Bluetooth objects to device
/// adapters. An adapter decides whether the advertisement belongs to it.
///
/// - Since: 1.0.0
///
internal struct BluetoothGATTAdvertisement: Equatable, Sendable {
    internal let identifier: UUID;
    internal let localName: String;
    internal let serviceIdentifiers: [String];
    internal let serviceData: [String: Data];

    ///
    /// Bluetooth GATT Advertisement - Constructor.
    ///
    /// Stores the stable Core Bluetooth identifier and advertised metadata.
    /// Device adapters use these values for identification and presentation.
    ///
    /// - Parameters:
    ///   - identifier: Core Bluetooth peripheral identifier.
    ///   - localName: Advertised or peripheral-provided local name.
    ///   - serviceIdentifiers: Advertised GATT service identifiers.
    ///   - serviceData: Service identifiers mapped to their advertised bytes.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        identifier: UUID,
        localName: String,
        serviceIdentifiers: [String],
        serviceData: [String: Data] = [:]
    ) {
        self.identifier = identifier;
        self.localName = localName;
        self.serviceIdentifiers = serviceIdentifiers;
        self.serviceData = serviceData;
    }
}

///
/// Bluetooth GATT Notification Event.
///
/// Describes a notification without assigning device-specific meaning to its
/// bytes. Protocol adapters use the write progress and relative timing to
/// interpret multi-message replies deterministically.
///
/// - Since: 1.0.0
///
internal struct BluetoothGATTNotificationEvent: Equatable, Sendable {
    internal let data: Data;
    internal let elapsedMilliseconds: UInt64;
    internal let acknowledgedWriteCount: Int;
    internal let totalWriteCount: Int;

    ///
    /// Bluetooth GATT Notification Event - Constructor.
    ///
    /// Captures one raw value beside transport-owned timing and write progress.
    /// Device protocol code receives no Core Bluetooth objects through it.
    ///
    /// - Parameters:
    ///   - data: Raw characteristic value.
    ///   - elapsedMilliseconds: Time since this exchange began.
    ///   - acknowledgedWriteCount: Writes acknowledged before arrival.
    ///   - totalWriteCount: Complete number of writes in the exchange.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        data: Data,
        elapsedMilliseconds: UInt64,
        acknowledgedWriteCount: Int,
        totalWriteCount: Int
    ) {
        self.data = data;
        self.elapsedMilliseconds = elapsedMilliseconds;
        self.acknowledgedWriteCount = acknowledgedWriteCount;
        self.totalWriteCount = totalWriteCount;
    }

    ///
    /// Bluetooth GATT Notification Event - Transmission Completed.
    ///
    /// Reports whether every acknowledged write finished before this value
    /// arrived. Device protocols can log this fact without owning callbacks.
    ///
    /// - Since: 1.0.0
    ///
    internal var transmissionCompleted: Bool {
        return acknowledgedWriteCount >= totalWriteCount;
    }
}

///
/// Bluetooth GATT Notification Disposition.
///
/// Lets a device protocol decide when its notification sequence is complete.
/// The transport still owns write ordering, timeout, and native cleanup.
///
/// - Since: 1.0.0
///
internal enum BluetoothGATTNotificationDisposition: Equatable, Sendable {
    ///
    /// Bluetooth GATT Notification Disposition - Ignore.
    ///
    /// Ignores a value that does not belong to the requested protocol.
    /// The exchange remains active for a later notification.
    ///
    /// - Since: 1.0.0
    ///
    case ignore;

    ///
    /// Bluetooth GATT Notification Disposition - Wait For More.
    ///
    /// Records a recognized intermediate reply and waits for its successor.
    /// Device-specific state determines which values are intermediate.
    ///
    /// - Since: 1.0.0
    ///
    case waitForMore;

    ///
    /// Bluetooth GATT Notification Disposition - Complete.
    ///
    /// Marks the recognized value as the terminal reply for this exchange.
    /// The transport delays completion until all writes are acknowledged.
    ///
    /// - Since: 1.0.0
    ///
    case complete;
}

///
/// Bluetooth GATT Exchange Request.
///
/// Describes one acknowledged write transaction while leaving packet creation
/// and notification recognition with the requesting device adapter.
///
/// - Since: 1.0.0
///
internal struct BluetoothGATTExchangeRequest: Sendable {
    internal let deviceIdentifier: UUID;
    internal let serviceIdentifier: String;
    internal let writeCharacteristicIdentifier: String;
    internal let notificationCharacteristicIdentifier: String;
    internal let timeoutSeconds: Double;
    internal let makeWrites: @Sendable (Int) throws -> [Data];
    internal let handleNotification: @Sendable (
        BluetoothGATTNotificationEvent
    ) -> BluetoothGATTNotificationDisposition;

    ///
    /// Bluetooth GATT Exchange Request - Constructor.
    ///
    /// Keeps native connection coordinates beside device-owned packet and
    /// reply closures for a single serialized GATT transaction.
    ///
    /// - Parameters:
    ///   - deviceIdentifier: Core Bluetooth peripheral identifier.
    ///   - serviceIdentifier: Required GATT service identifier.
    ///   - writeCharacteristicIdentifier: Acknowledged-write characteristic.
    ///   - notificationCharacteristicIdentifier: Reply characteristic.
    ///   - timeoutSeconds: Maximum complete transaction duration.
    ///   - makeWrites: Packet builder using the negotiated write limit.
    ///   - handleNotification: Device-protocol reply-sequence interpreter.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        deviceIdentifier: UUID,
        serviceIdentifier: String,
        writeCharacteristicIdentifier: String,
        notificationCharacteristicIdentifier: String,
        timeoutSeconds: Double,
        makeWrites: @escaping @Sendable (Int) throws -> [Data],
        handleNotification: @escaping @Sendable (
            BluetoothGATTNotificationEvent
        ) -> BluetoothGATTNotificationDisposition
    ) {
        self.deviceIdentifier = deviceIdentifier;
        self.serviceIdentifier = serviceIdentifier;
        self.writeCharacteristicIdentifier = writeCharacteristicIdentifier;
        self.notificationCharacteristicIdentifier = notificationCharacteristicIdentifier;
        self.timeoutSeconds = timeoutSeconds;
        self.makeWrites = makeWrites;
        self.handleNotification = handleNotification;
    }
}

///
/// Bluetooth GATT Transport Error.
///
/// Reports platform I/O failures without assigning printer or scanner meaning.
/// A device adapter maps these cases into its public operation error model.
///
/// - Since: 1.0.0
///
internal enum BluetoothGATTTransportError: Error, Equatable, Sendable {
    case unavailable;
    case unauthorized;
    case operationBusy;
    case deviceUnavailable;
    case connectionFailed;
    case serviceUnavailable;
    case characteristicUnavailable;
    case notificationFailed;
    case writeFailed;
    case timedOut;
}

///
/// Bluetooth GATT Transporting.
///
/// Defines native discovery and byte exchange without naming a device family.
/// Device adapters depend on this boundary instead of Core Bluetooth classes.
///
/// - Since: 1.0.0
///
internal protocol BluetoothGATTTransporting: Sendable {
    ///
    /// Bluetooth GATT Transporting - Discover.
    ///
    /// Scans for advertisements and retains only candidates accepted by the
    /// device adapter's model-specific identification predicate.
    ///
    /// - Parameters:
    ///   - durationSeconds: Complete startup and scan duration.
    ///   - matching: Device-owned advertisement predicate.
    /// - Returns: Matching transport advertisements.
    /// - Throws: A Bluetooth availability, permission, or concurrency error.
    ///
    /// - Since: 1.0.0
    ///
    func discover(
        durationSeconds: Double,
        matching: @escaping @Sendable (BluetoothGATTAdvertisement) -> Bool
    ) async throws -> [BluetoothGATTAdvertisement];

    ///
    /// Bluetooth GATT Transporting - Exchange.
    ///
    /// Connects, resolves requested endpoints, sends acknowledged writes in
    /// order, and returns the first accepted notification after transmission.
    ///
    /// - Parameter request: Device-owned transaction description.
    /// - Returns: Accepted raw notification bytes.
    /// - Throws: A Bluetooth lifecycle, endpoint, write, or timeout error.
    ///
    /// - Since: 1.0.0
    ///
    func exchange(_ request: BluetoothGATTExchangeRequest) async throws -> Data;
}

///
/// Core Bluetooth GATT Transport.
///
/// Owns Apple Bluetooth lifecycle and callback state for one serialized
/// discovery or byte exchange while remaining independent of device protocols.
///
/// - Since: 1.0.0
///
internal final class CoreBluetoothGATTTransport: NSObject, BluetoothGATTTransporting, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    private static let logger = Logger(
        subsystem: "io.cbnventures.ivrato",
        category: "BluetoothGATTTransport"
    );

    private let bluetoothQueue = DispatchQueue(
        label: "io.cbnventures.ivrato.bluetooth-gatt"
    );
    private var centralManager: CBCentralManager?;
    private var discoveredPeripherals: [UUID: CBPeripheral] = [:];
    private var discoveredAdvertisements: [UUID: BluetoothGATTAdvertisement] = [:];
    private var discoveryMatcher: (@Sendable (BluetoothGATTAdvertisement) -> Bool)?;
    private var discoveryContinuation: CheckedContinuation<[BluetoothGATTAdvertisement], Error>?;
    private var discoveryTimeout: DispatchWorkItem?;
    private var discoveryAdvertisementCount: Int = 0;
    private var exchangeContinuation: CheckedContinuation<Data, Error>?;
    private var exchangeTimeout: DispatchWorkItem?;
    private var pendingExchangeRequest: BluetoothGATTExchangeRequest?;
    private var activePeripheral: CBPeripheral?;
    private var writeCharacteristic: CBCharacteristic?;
    private var notificationCharacteristic: CBCharacteristic?;
    private var pendingWrites: [Data] = [];
    private var nextWriteIndex: Int = 0;
    private var isWaitingForNotification: Bool = false;
    private var pendingCompletionNotification: Data?;
    private var exchangeStartedUptimeNanoseconds: UInt64 = 0;
    private var isScanning: Bool = false;

    ///
    /// Core Bluetooth GATT Transport - Constructor.
    ///
    /// Defers manager creation until an adapter explicitly requests discovery
    /// or I/O, which avoids permission prompts during ordinary app startup.
    ///
    /// - Since: 1.0.0
    ///
    internal override init() {
        super.init();
    }

    ///
    /// Core Bluetooth GATT Transport - Discover.
    ///
    /// Runs candidate-filtered discovery on the transport's serial queue.
    /// Simulator builds return no physical advertisements.
    ///
    /// - Parameters:
    ///   - durationSeconds: Complete startup and scan duration.
    ///   - matching: Device-owned advertisement predicate.
    /// - Returns: Matching transport advertisements.
    /// - Throws: A Bluetooth availability, permission, or concurrency error.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover(
        durationSeconds: Double,
        matching: @escaping @Sendable (BluetoothGATTAdvertisement) -> Bool
    ) async throws -> [BluetoothGATTAdvertisement] {
        #if targetEnvironment(simulator)
        return [];
        #else
        return try await withCheckedThrowingContinuation { continuation in
            bluetoothQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: BluetoothGATTTransportError.unavailable);
                    return;
                }

                self.beginDiscovery(
                    durationSeconds: durationSeconds,
                    matching: matching,
                    continuation: continuation
                );
            }
        };
        #endif
    }

    ///
    /// Core Bluetooth GATT Transport - Exchange.
    ///
    /// Runs one connection and acknowledged-write transaction on the serial
    /// queue, returning only a device-accepted raw notification.
    ///
    /// - Parameter request: Device-owned transaction description.
    /// - Returns: Accepted raw notification bytes.
    /// - Throws: A Bluetooth lifecycle, endpoint, write, or timeout error.
    ///
    /// - Since: 1.0.0
    ///
    internal func exchange(_ request: BluetoothGATTExchangeRequest) async throws -> Data {
        #if targetEnvironment(simulator)
        throw BluetoothGATTTransportError.unavailable;
        #else
        return try await withCheckedThrowingContinuation { continuation in
            bluetoothQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: BluetoothGATTTransportError.unavailable);
                    return;
                }

                self.beginExchange(request, continuation: continuation);
            }
        };
        #endif
    }

    ///
    /// Core Bluetooth GATT Transport - Central Manager Did Update State.
    ///
    /// Starts pending work when Bluetooth becomes ready and resolves terminal
    /// manager states through transport-level errors.
    ///
    /// - Parameter central: Core Bluetooth central manager.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Self.logger.debug(
            "Bluetooth state changed to \(central.state.rawValue, privacy: .public)."
        );

        switch central.state {
            case .unknown, .resetting: do {
                return;
            }

            case .poweredOn: do {
                if discoveryContinuation != nil && !isScanning {
                    startDiscovery(using: central);
                }

                if exchangeContinuation != nil && activePeripheral == nil {
                    startExchangeConnection(using: central);
                }
            }

            case .unauthorized: do {
                finishDiscovery(result: .failure(BluetoothGATTTransportError.unauthorized));
                finishExchange(result: .failure(BluetoothGATTTransportError.unauthorized));
            }

            case .unsupported, .poweredOff: do {
                finishDiscovery(result: .failure(BluetoothGATTTransportError.unavailable));
                finishExchange(result: .failure(BluetoothGATTTransportError.unavailable));
            }

            @unknown default: do {
                finishDiscovery(result: .failure(BluetoothGATTTransportError.unavailable));
                finishExchange(result: .failure(BluetoothGATTTransportError.unavailable));
            }
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Did Discover Peripheral.
    ///
    /// Converts an advertisement into a value object and retains candidates
    /// accepted by the active device-adapter predicate.
    ///
    /// - Parameters:
    ///   - central: Core Bluetooth central manager.
    ///   - peripheral: Newly discovered peripheral.
    ///   - advertisementData: Peripheral advertisement values.
    ///   - RSSI: Received signal strength indicator.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        discoveryAdvertisementCount += 1;

        let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
            ?? peripheral.name
            ?? "";
        let advertisedServices = advertisementData[CBAdvertisementDataServiceUUIDsKey]
            as? [CBUUID] ?? [];
        let serviceIdentifiers = advertisedServices.map { service in
            service.uuidString
        };
        let advertisedServiceData = advertisementData[
            CBAdvertisementDataServiceDataKey
        ] as? [CBUUID: Data] ?? [:];
        let serviceData = Dictionary(uniqueKeysWithValues: advertisedServiceData.map {
            serviceIdentifier, data in
            (serviceIdentifier.uuidString, data)
        });
        let advertisement = BluetoothGATTAdvertisement(
            identifier: peripheral.identifier,
            localName: localName,
            serviceIdentifiers: serviceIdentifiers,
            serviceData: serviceData
        );

        guard let discoveryMatcher = discoveryMatcher,
              discoveryMatcher(advertisement) else {
            return;
        }

        let isNewMatch = discoveredPeripherals[peripheral.identifier] == nil;
        discoveredPeripherals[peripheral.identifier] = peripheral;
        discoveredAdvertisements[peripheral.identifier] = advertisement;

        if isNewMatch {
            Self.logger.debug("Matched a device-adapter Bluetooth advertisement.");
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Did Connect Peripheral.
    ///
    /// Begins requested service discovery after the selected peripheral has
    /// established its native Bluetooth connection.
    ///
    /// - Parameters:
    ///   - central: Core Bluetooth central manager.
    ///   - peripheral: Connected peripheral.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard let request = pendingExchangeRequest,
              peripheral.identifier == request.deviceIdentifier else {
            central.cancelPeripheralConnection(peripheral);
            return;
        }

        peripheral.delegate = self;
        let serviceIdentifier = CBUUID(string: request.serviceIdentifier);
        peripheral.discoverServices([serviceIdentifier]);
    }

    ///
    /// Core Bluetooth GATT Transport - Did Fail To Connect.
    ///
    /// Resolves a failed selected-device connection as a transport failure.
    /// Unrelated connection callbacks are ignored.
    ///
    /// - Parameters:
    ///   - central: Core Bluetooth central manager.
    ///   - peripheral: Peripheral that failed to connect.
    ///   - error: Core Bluetooth connection error.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        guard let request = pendingExchangeRequest,
              peripheral.identifier == request.deviceIdentifier else {
            return;
        }

        finishExchange(result: .failure(BluetoothGATTTransportError.connectionFailed));
    }

    ///
    /// Core Bluetooth GATT Transport - Did Disconnect Peripheral.
    ///
    /// Treats disconnects during a pending transaction as failures. Cleanup
    /// disconnects occur after the continuation and request state are cleared.
    ///
    /// - Parameters:
    ///   - central: Core Bluetooth central manager.
    ///   - peripheral: Disconnected peripheral.
    ///   - error: Core Bluetooth disconnect error.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        guard exchangeContinuation != nil,
              let request = pendingExchangeRequest,
              peripheral.identifier == request.deviceIdentifier else {
            return;
        }

        finishExchange(result: .failure(BluetoothGATTTransportError.connectionFailed));
    }

    ///
    /// Core Bluetooth GATT Transport - Did Discover Services.
    ///
    /// Resolves the one service requested by the device adapter before looking
    /// up the transaction's write and notification characteristics.
    ///
    /// - Parameters:
    ///   - peripheral: Connected peripheral.
    ///   - error: Core Bluetooth service discovery error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let request = pendingExchangeRequest else {
            return;
        }

        let serviceIdentifier = CBUUID(string: request.serviceIdentifier);
        guard error == nil,
              let services = peripheral.services,
              let service = services.first(where: { service in
                  service.uuid == serviceIdentifier
              }) else {
            finishExchange(result: .failure(BluetoothGATTTransportError.serviceUnavailable));
            return;
        }

        let writeIdentifier = CBUUID(string: request.writeCharacteristicIdentifier);
        let notificationIdentifier = CBUUID(
            string: request.notificationCharacteristicIdentifier
        );
        peripheral.discoverCharacteristics(
            [writeIdentifier, notificationIdentifier],
            for: service
        );
    }

    ///
    /// Core Bluetooth GATT Transport - Did Discover Characteristics.
    ///
    /// Finds the requested write and notification endpoints, then subscribes
    /// before constructing or transmitting any device packets.
    ///
    /// - Parameters:
    ///   - peripheral: Connected peripheral.
    ///   - service: Requested GATT service.
    ///   - error: Core Bluetooth characteristic discovery error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let request = pendingExchangeRequest else {
            return;
        }

        let writeIdentifier = CBUUID(string: request.writeCharacteristicIdentifier);
        let notificationIdentifier = CBUUID(
            string: request.notificationCharacteristicIdentifier
        );
        guard error == nil,
              let characteristics = service.characteristics,
              let writeCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == writeIdentifier
              }),
              let notificationCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == notificationIdentifier
              }) else {
            finishExchange(
                result: .failure(BluetoothGATTTransportError.characteristicUnavailable)
            );
            return;
        }

        self.writeCharacteristic = writeCharacteristic;
        self.notificationCharacteristic = notificationCharacteristic;
        peripheral.setNotifyValue(true, for: notificationCharacteristic);
    }

    ///
    /// Core Bluetooth GATT Transport - Did Update Notification State.
    ///
    /// Uses the negotiated acknowledged-write limit to ask the device protocol
    /// for packets, then begins serial transmission after subscription succeeds.
    ///
    /// - Parameters:
    ///   - peripheral: Connected peripheral.
    ///   - characteristic: Notification characteristic.
    ///   - error: Core Bluetooth subscription error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard let request = pendingExchangeRequest else {
            return;
        }

        let notificationIdentifier = CBUUID(
            string: request.notificationCharacteristicIdentifier
        );
        guard error == nil,
              characteristic.uuid == notificationIdentifier,
              characteristic.isNotifying else {
            finishExchange(result: .failure(BluetoothGATTTransportError.notificationFailed));
            return;
        }

        do {
            let maximumWriteLength = peripheral.maximumWriteValueLength(for: .withResponse);
            pendingWrites = try request.makeWrites(maximumWriteLength);
            nextWriteIndex = 0;
            sendNextWrite(to: peripheral);
        } catch {
            finishExchange(result: .failure(error));
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Did Write Value.
    ///
    /// Advances only after Core Bluetooth acknowledges the previous write.
    /// This preserves packet ordering for every device adapter using the path.
    ///
    /// - Parameters:
    ///   - peripheral: Connected peripheral.
    ///   - characteristic: Acknowledged write characteristic.
    ///   - error: Core Bluetooth write error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil else {
            finishExchange(result: .failure(BluetoothGATTTransportError.writeFailed));
            return;
        }

        nextWriteIndex += 1;
        sendNextWrite(to: peripheral);
    }

    ///
    /// Core Bluetooth GATT Transport - Did Update Value.
    ///
    /// Sends every expected notification to the device protocol with timing
    /// and write progress, then completes on its terminal disposition.
    ///
    /// - Parameters:
    ///   - peripheral: Connected peripheral.
    ///   - characteristic: Updated notification characteristic.
    ///   - error: Core Bluetooth notification error.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil else {
            finishExchange(result: .failure(BluetoothGATTTransportError.notificationFailed));
            return;
        }

        guard let request = pendingExchangeRequest,
              let value = characteristic.value else {
            return;
        }

        guard pendingCompletionNotification == nil else {
            return;
        }

        let notificationIdentifier = CBUUID(
            string: request.notificationCharacteristicIdentifier
        );
        guard characteristic.uuid == notificationIdentifier else {
            return;
        }

        let currentUptimeNanoseconds = DispatchTime.now().uptimeNanoseconds;
        let elapsedNanoseconds = currentUptimeNanoseconds >= exchangeStartedUptimeNanoseconds
            ? currentUptimeNanoseconds - exchangeStartedUptimeNanoseconds
            : 0;
        let notification = BluetoothGATTNotificationEvent(
            data: value,
            elapsedMilliseconds: elapsedNanoseconds / 1_000_000,
            acknowledgedWriteCount: nextWriteIndex,
            totalWriteCount: pendingWrites.count
        );

        switch request.handleNotification(notification) {
            case .ignore, .waitForMore: do {
                return;
            }

            case .complete: do {
                guard isWaitingForNotification else {
                    pendingCompletionNotification = value;
                    return;
                }

                finishExchange(result: .success(value));
            }
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Begin Discovery.
    ///
    /// Serializes discovery against exchanges and initializes fresh candidate
    /// state before creating or reusing the native central manager.
    ///
    /// - Parameters:
    ///   - durationSeconds: Complete startup and scan duration.
    ///   - matching: Device-owned advertisement predicate.
    ///   - continuation: Awaiting discovery continuation.
    ///
    /// - Since: 1.0.0
    ///
    private func beginDiscovery(
        durationSeconds: Double,
        matching: @escaping @Sendable (BluetoothGATTAdvertisement) -> Bool,
        continuation: CheckedContinuation<[BluetoothGATTAdvertisement], Error>
    ) {
        guard discoveryContinuation == nil, exchangeContinuation == nil else {
            continuation.resume(throwing: BluetoothGATTTransportError.operationBusy);
            return;
        }

        discoveredPeripherals.removeAll();
        discoveredAdvertisements.removeAll();
        discoveryAdvertisementCount = 0;
        discoveryMatcher = matching;
        discoveryContinuation = continuation;
        scheduleDiscoveryTimeout(durationSeconds: durationSeconds);
        prepareCentralManager();

        Self.logger.debug(
            "Beginning discovery; authorization=\(CBCentralManager.authorization.rawValue, privacy: .public), state=\(self.centralManager?.state.rawValue ?? -1, privacy: .public)."
        );

        if let centralManager = centralManager,
           centralManager.state == .poweredOn {
            startDiscovery(using: centralManager);
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Start Discovery.
    ///
    /// Scans broadly so a device adapter can recognize hardware whose firmware
    /// omits custom service identifiers from some advertisements.
    ///
    /// - Parameter central: Powered-on Core Bluetooth manager.
    ///
    /// - Since: 1.0.0
    ///
    private func startDiscovery(using central: CBCentralManager) {
        guard discoveryContinuation != nil, !isScanning else {
            return;
        }

        isScanning = true;
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        );
    }

    ///
    /// Core Bluetooth GATT Transport - Schedule Discovery Timeout.
    ///
    /// Bounds manager startup and scanning so another adapter is never blocked
    /// indefinitely by a missing permission service or powered-off radio.
    ///
    /// - Parameter durationSeconds: Complete discovery duration.
    ///
    /// - Since: 1.0.0
    ///
    private func scheduleDiscoveryTimeout(durationSeconds: Double) {
        let timeout = DispatchWorkItem { [weak self] in
            guard let self = self else {
                return;
            }

            let advertisements = self.discoveredAdvertisements.values
                .sorted { leftAdvertisement, rightAdvertisement in
                    leftAdvertisement.identifier.uuidString
                        < rightAdvertisement.identifier.uuidString
                };
            self.finishDiscovery(result: .success(advertisements));
        };
        discoveryTimeout = timeout;
        bluetoothQueue.asyncAfter(
            deadline: .now() + max(0, durationSeconds),
            execute: timeout
        );
    }

    ///
    /// Core Bluetooth GATT Transport - Finish Discovery.
    ///
    /// Stops scanning, clears operation state, and resumes the caller exactly
    /// once with matching advertisements or a transport error.
    ///
    /// - Parameter result: Discovery completion result.
    ///
    /// - Since: 1.0.0
    ///
    private func finishDiscovery(
        result: Result<[BluetoothGATTAdvertisement], Error>
    ) {
        guard let continuation = discoveryContinuation else {
            return;
        }

        let shouldResetCentralManager: Bool;
        switch result {
            case .success(let advertisements): do {
                shouldResetCentralManager = advertisements.isEmpty;
            }

            case .failure: do {
                shouldResetCentralManager = true;
            }
        }

        discoveryTimeout?.cancel();
        discoveryTimeout = nil;
        centralManager?.stopScan();
        isScanning = false;
        discoveryMatcher = nil;
        discoveryContinuation = nil;
        Self.logger.debug(
            "Finished discovery after \(self.discoveryAdvertisementCount, privacy: .public) advertisements with \(self.discoveredAdvertisements.count, privacy: .public) matches."
        );

        if shouldResetCentralManager {
            centralManager?.delegate = nil;
            centralManager = nil;
        }

        continuation.resume(with: result);
    }

    ///
    /// Core Bluetooth GATT Transport - Begin Exchange.
    ///
    /// Stores one device-owned transaction and schedules its complete timeout
    /// before creating or reusing the native central manager.
    ///
    /// - Parameters:
    ///   - request: Device-owned transaction description.
    ///   - continuation: Awaiting exchange continuation.
    ///
    /// - Since: 1.0.0
    ///
    private func beginExchange(
        _ request: BluetoothGATTExchangeRequest,
        continuation: CheckedContinuation<Data, Error>
    ) {
        guard exchangeContinuation == nil, discoveryContinuation == nil else {
            continuation.resume(throwing: BluetoothGATTTransportError.operationBusy);
            return;
        }

        exchangeContinuation = continuation;
        pendingExchangeRequest = request;
        pendingCompletionNotification = nil;
        exchangeStartedUptimeNanoseconds = DispatchTime.now().uptimeNanoseconds;
        prepareCentralManager();

        let timeout = DispatchWorkItem { [weak self] in
            self?.finishExchange(result: .failure(BluetoothGATTTransportError.timedOut));
        };
        exchangeTimeout = timeout;
        bluetoothQueue.asyncAfter(
            deadline: .now() + max(0, request.timeoutSeconds),
            execute: timeout
        );

        if let centralManager = centralManager,
           centralManager.state == .poweredOn {
            startExchangeConnection(using: centralManager);
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Start Exchange Connection.
    ///
    /// Resolves the selected peripheral from the discovery cache or operating
    /// system, then connects or resumes endpoint discovery.
    ///
    /// - Parameter central: Powered-on Core Bluetooth manager.
    ///
    /// - Since: 1.0.0
    ///
    private func startExchangeConnection(using central: CBCentralManager) {
        guard let request = pendingExchangeRequest else {
            finishExchange(result: .failure(BluetoothGATTTransportError.deviceUnavailable));
            return;
        }

        let cachedPeripheral = discoveredPeripherals[request.deviceIdentifier];
        let retrievedPeripheral = central.retrievePeripherals(
            withIdentifiers: [request.deviceIdentifier]
        ).first;

        guard let peripheral = cachedPeripheral ?? retrievedPeripheral else {
            finishExchange(result: .failure(BluetoothGATTTransportError.deviceUnavailable));
            return;
        }

        activePeripheral = peripheral;
        peripheral.delegate = self;

        if peripheral.state == .connected {
            let serviceIdentifier = CBUUID(string: request.serviceIdentifier);
            peripheral.discoverServices([serviceIdentifier]);
        } else {
            central.connect(peripheral);
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Send Next Write.
    ///
    /// Sends one packet and waits for its native acknowledgment. Exhausting
    /// the packet list transitions the transaction into reply handling.
    ///
    /// - Parameter peripheral: Connected peripheral.
    ///
    /// - Since: 1.0.0
    ///
    private func sendNextWrite(to peripheral: CBPeripheral) {
        guard let writeCharacteristic = writeCharacteristic else {
            finishExchange(
                result: .failure(BluetoothGATTTransportError.characteristicUnavailable)
            );
            return;
        }

        guard nextWriteIndex < pendingWrites.count else {
            isWaitingForNotification = true;

            if let pendingCompletionNotification = pendingCompletionNotification {
                finishExchange(result: .success(pendingCompletionNotification));
            }

            return;
        }

        let writeData = pendingWrites[nextWriteIndex];
        peripheral.writeValue(writeData, for: writeCharacteristic, type: .withResponse);
    }

    ///
    /// Core Bluetooth GATT Transport - Finish Exchange.
    ///
    /// Clears per-transaction state before disconnecting so cleanup callbacks
    /// cannot resume a completed continuation a second time.
    ///
    /// - Parameter result: Raw notification or transport failure.
    ///
    /// - Since: 1.0.0
    ///
    private func finishExchange(result: Result<Data, Error>) {
        guard let continuation = exchangeContinuation else {
            return;
        }

        let peripheral = activePeripheral;
        exchangeTimeout?.cancel();
        exchangeTimeout = nil;
        exchangeContinuation = nil;
        pendingExchangeRequest = nil;
        activePeripheral = nil;
        writeCharacteristic = nil;
        notificationCharacteristic = nil;
        pendingWrites = [];
        nextWriteIndex = 0;
        isWaitingForNotification = false;
        pendingCompletionNotification = nil;
        exchangeStartedUptimeNanoseconds = 0;

        continuation.resume(with: result);

        if let peripheral = peripheral {
            centralManager?.cancelPeripheralConnection(peripheral);
        }
    }

    ///
    /// Core Bluetooth GATT Transport - Prepare Central Manager.
    ///
    /// Lazily creates the manager on the transport queue. A retained manager
    /// keeps Core Bluetooth's peripheral cache available between operations.
    ///
    /// - Since: 1.0.0
    ///
    private func prepareCentralManager() {
        guard centralManager == nil else {
            return;
        }

        centralManager = CBCentralManager(
            delegate: self,
            queue: bluetoothQueue,
            options: [CBCentralManagerOptionShowPowerAlertKey: false]
        );
    }
}
