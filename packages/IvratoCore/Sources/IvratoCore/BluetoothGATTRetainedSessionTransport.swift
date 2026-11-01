import CoreBluetooth;
import Foundation;

/// Native coordinates required to retain one GATT device session.
///
/// - Since: 1.0.0
///
internal struct BluetoothGATTRetainedSessionRequest: Sendable {
    /// Stable Core Bluetooth peripheral identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let deviceIdentifier: UUID;

    /// Required primary service identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let serviceIdentifier: String;

    /// Acknowledged-write characteristic identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let writeCharacteristicIdentifier: String;

    /// Notification characteristic identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal let notificationCharacteristicIdentifier: String;

    /// Additional characteristic identifiers that must exist.
    ///
    /// - Since: 1.0.0
    ///
    internal let requiredCharacteristicIdentifiers: [String];

    /// Maximum duration for native connection and endpoint setup.
    ///
    /// - Since: 1.0.0
    ///
    internal let timeoutSeconds: Double;
}

/// Device-owned decision for one notification inside an active exchange.
///
/// - Since: 1.0.0
///
internal enum BluetoothGATTRetainedNotificationDisposition: Equatable, Sendable {
    /// Ignores a notification unrelated to the active response.
    ///
    /// - Since: 1.0.0
    ///
    case ignore;

    /// Retains decoded progress and waits for another notification.
    ///
    /// - Since: 1.0.0
    ///
    case waitForMore;

    /// Sends a device-provided transport acknowledgement, then keeps waiting.
    ///
    /// - Since: 1.0.0
    ///
    case acknowledge(Data);

    /// Completes the active exchange with a reassembled response.
    ///
    /// - Since: 1.0.0
    ///
    case complete(Data);
}

/// One serialized message exchange over an already retained GATT session.
///
/// - Since: 1.0.0
///
internal struct BluetoothGATTRetainedExchangeRequest: Sendable {
    /// Pre-fragmented writes supplied by the device protocol engine.
    ///
    /// - Since: 1.0.0
    ///
    internal let writes: [Data];

    /// Maximum complete exchange duration.
    ///
    /// - Since: 1.0.0
    ///
    internal let timeoutSeconds: Double;

    /// Device-owned notification interpreter.
    ///
    /// - Since: 1.0.0
    ///
    internal let handleNotification: @Sendable (
        Data
    ) throws -> BluetoothGATTRetainedNotificationDisposition;
}

/// Native retained-session boundary used by persistent device adapters.
///
/// - Since: 1.0.0
///
internal protocol BluetoothGATTRetainedSessionTransporting: Sendable {
    /// Connects, resolves endpoints, subscribes, and retains the peripheral.
    ///
    /// - Since: 1.0.0
    ///
    func connect(_ request: BluetoothGATTRetainedSessionRequest) async throws -> Int;

    /// Runs one serialized protocol exchange without disconnecting afterward.
    ///
    /// - Since: 1.0.0
    ///
    func exchange(_ request: BluetoothGATTRetainedExchangeRequest) async throws -> Data;

    /// Releases the retained peripheral and clears all native state.
    ///
    /// - Since: 1.0.0
    ///
    func disconnect() async;
}

/// Core Bluetooth implementation of a generic retained GATT session.
///
/// - Since: 1.0.0
///
internal final class CoreBluetoothGATTRetainedSessionTransport: NSObject, BluetoothGATTRetainedSessionTransporting, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    /// Serial queue that owns every Core Bluetooth callback and mutable field.
    ///
    /// - Since: 1.0.0
    ///
    private let bluetoothQueue = DispatchQueue(
        label: "io.cbnventures.ivrato.bluetooth-retained-session"
    );

    /// Lazily created native central manager.
    ///
    /// - Since: 1.0.0
    ///
    private var centralManager: CBCentralManager?;

    /// Active device coordinates while connecting or retained.
    ///
    /// - Since: 1.0.0
    ///
    private var sessionRequest: BluetoothGATTRetainedSessionRequest?;

    /// Peripheral retained until explicit disconnect or native failure.
    ///
    /// - Since: 1.0.0
    ///
    private var activePeripheral: CBPeripheral?;

    /// Resolved acknowledged-write endpoint.
    ///
    /// - Since: 1.0.0
    ///
    private var writeCharacteristic: CBCharacteristic?;

    /// Resolved notification endpoint.
    ///
    /// - Since: 1.0.0
    ///
    private var notificationCharacteristic: CBCharacteristic?;

    /// Continuation awaiting retained-session readiness.
    ///
    /// - Since: 1.0.0
    ///
    private var connectionContinuation: CheckedContinuation<Int, Error>?;

    /// Work item bounding connection and endpoint setup.
    ///
    /// - Since: 1.0.0
    ///
    private var connectionTimeout: DispatchWorkItem?;

    /// Callers waiting for Core Bluetooth to confirm native disconnection.
    ///
    /// - Since: 1.0.0
    ///
    private var disconnectionContinuations: [CheckedContinuation<Void, Never>] = [];

    /// Work item preventing a missing callback from hanging deactivation.
    ///
    /// - Since: 1.0.0
    ///
    private var disconnectionTimeout: DispatchWorkItem?;

    /// Peripheral whose cancellation is awaiting native confirmation.
    ///
    /// - Since: 1.0.0
    ///
    private var disconnectingPeripheralIdentifier: UUID?;

    /// Continuation awaiting one protocol response.
    ///
    /// - Since: 1.0.0
    ///
    private var exchangeContinuation: CheckedContinuation<Data, Error>?;

    /// Work item bounding one serialized exchange.
    ///
    /// - Since: 1.0.0
    ///
    private var exchangeTimeout: DispatchWorkItem?;

    /// Notification interpreter for the active device protocol request.
    ///
    /// - Since: 1.0.0
    ///
    private var notificationHandler: (@Sendable (
        Data
    ) throws -> BluetoothGATTRetainedNotificationDisposition)?;

    /// Device-provided request fragments still awaiting native transmission.
    ///
    /// - Since: 1.0.0
    ///
    private var pendingRequestWrites: [Data] = [];

    /// Transport acknowledgements queued by notification decoding.
    ///
    /// - Since: 1.0.0
    ///
    private var pendingAcknowledgementWrites: [Data] = [];

    /// Whether Core Bluetooth is awaiting one write callback.
    ///
    /// - Since: 1.0.0
    ///
    private var isWriteInFlight: Bool = false;

    /// Completed response retained until every queued write is acknowledged.
    ///
    /// - Since: 1.0.0
    ///
    private var pendingCompletion: Data?;

    /// Negotiated native acknowledged-write limit for the retained peripheral.
    ///
    /// - Since: 1.0.0
    ///
    private var maximumWriteLength: Int = 0;

    /// Creates an idle transport without prompting for Bluetooth permission.
    ///
    /// - Since: 1.0.0
    ///
    internal override init() {
        super.init();
    }

    /// Connects and retains one device until explicit deactivation.
    ///
    /// - Since: 1.0.0
    ///
    internal func connect(
        _ request: BluetoothGATTRetainedSessionRequest
    ) async throws -> Int {
        #if targetEnvironment(simulator)
        throw BluetoothGATTTransportError.unavailable;
        #else
        return try await withCheckedThrowingContinuation { continuation in
            bluetoothQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume(throwing: BluetoothGATTTransportError.unavailable);
                    return;
                }

                self.beginConnection(request, continuation: continuation);
            }
        };
        #endif
    }

    /// Exchanges serialized writes while preserving the retained connection.
    ///
    /// - Since: 1.0.0
    ///
    internal func exchange(
        _ request: BluetoothGATTRetainedExchangeRequest
    ) async throws -> Data {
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

    /// Cancels the retained connection and waits for native confirmation.
    ///
    /// - Since: 1.0.0
    ///
    internal func disconnect() async {
        await withCheckedContinuation { continuation in
            bluetoothQueue.async { [weak self] in
                guard let self = self else {
                    continuation.resume();
                    return;
                }

                self.disconnectionContinuations.append(continuation);
                guard self.disconnectionContinuations.count == 1 else {
                    return;
                }

                let peripheral = self.activePeripheral;
                self.finishExchange(
                    result: .failure(BluetoothGATTTransportError.connectionFailed)
                );
                self.finishConnection(
                    result: .failure(BluetoothGATTTransportError.connectionFailed),
                    cancelPeripheral: false
                );

                guard let peripheral = peripheral,
                      peripheral.state != .disconnected,
                      let centralManager = self.centralManager else {
                    self.finishDisconnection();
                    return;
                }

                self.disconnectingPeripheralIdentifier = peripheral.identifier;
                let timeout = DispatchWorkItem { [weak self] in
                    self?.finishDisconnection();
                };
                self.disconnectionTimeout = timeout;
                self.bluetoothQueue.asyncAfter(
                    deadline: .now() + 5,
                    execute: timeout
                );
                centralManager.cancelPeripheralConnection(peripheral);
            }
        };
    }

    /// Starts pending connection work when Bluetooth reaches a usable state.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
            case .unknown, .resetting: do {
                return;
            }

            case .poweredOn: do {
                if connectionContinuation != nil,
                   activePeripheral == nil {
                    startConnection(using: central);
                }
            }

            case .unauthorized: do {
                failAllPendingOperations(with: .unauthorized);
            }

            case .unsupported, .poweredOff: do {
                failAllPendingOperations(with: .unavailable);
            }

            @unknown default: do {
                failAllPendingOperations(with: .unavailable);
            }
        }
    }

    /// Begins service discovery after the native connection succeeds.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        guard let request = sessionRequest else {
            failAllPendingOperations(with: .connectionFailed);
            return;
        }

        peripheral.discoverServices([CBUUID(string: request.serviceIdentifier)]);
    }

    /// Fails readiness when Core Bluetooth cannot connect.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        if peripheral.identifier == disconnectingPeripheralIdentifier {
            finishDisconnection();
            return;
        }

        finishConnection(result: .failure(BluetoothGATTTransportError.connectionFailed));
    }

    /// Invalidates the retained session after an unexpected disconnect.
    ///
    /// - Since: 1.0.0
    ///
    internal func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        guard peripheral.identifier == activePeripheral?.identifier
            || peripheral.identifier == disconnectingPeripheralIdentifier else {
            return;
        }

        finishExchange(result: .failure(BluetoothGATTTransportError.connectionFailed));
        finishConnection(
            result: .failure(BluetoothGATTTransportError.connectionFailed),
            cancelPeripheral: false
        );
        finishDisconnection();
    }

    /// Resolves the requested service and asks for every required endpoint.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: Error?
    ) {
        guard let request = sessionRequest,
              error == nil,
              let service = peripheral.services?.first(where: { service in
                  service.uuid == CBUUID(string: request.serviceIdentifier)
              }) else {
            finishConnection(result: .failure(BluetoothGATTTransportError.serviceUnavailable));
            return;
        }

        let identifiers = [
            request.writeCharacteristicIdentifier,
            request.notificationCharacteristicIdentifier,
        ] + request.requiredCharacteristicIdentifiers;
        peripheral.discoverCharacteristics(
            identifiers.map(CBUUID.init(string:)),
            for: service
        );
    }

    /// Verifies required endpoints and subscribes before reporting readiness.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let request = sessionRequest,
              error == nil,
              let characteristics = service.characteristics else {
            finishConnection(
                result: .failure(BluetoothGATTTransportError.characteristicUnavailable)
            );
            return;
        }

        let writeIdentifier = CBUUID(string: request.writeCharacteristicIdentifier);
        let notificationIdentifier = CBUUID(
            string: request.notificationCharacteristicIdentifier
        );
        let requiredIdentifiers = Set(
            request.requiredCharacteristicIdentifiers.map(CBUUID.init(string:))
        );
        let discoveredIdentifiers = Set(characteristics.map(\.uuid));

        guard let writeCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == writeIdentifier
              }),
              let notificationCharacteristic = characteristics.first(where: { characteristic in
                  characteristic.uuid == notificationIdentifier
              }),
              requiredIdentifiers.isSubset(of: discoveredIdentifiers) else {
            finishConnection(
                result: .failure(BluetoothGATTTransportError.characteristicUnavailable)
            );
            return;
        }

        self.writeCharacteristic = writeCharacteristic;
        self.notificationCharacteristic = notificationCharacteristic;
        peripheral.setNotifyValue(true, for: notificationCharacteristic);
    }

    /// Reports readiness only after notification subscription succeeds.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard let request = sessionRequest,
              characteristic.uuid == CBUUID(
                  string: request.notificationCharacteristicIdentifier
              ),
              error == nil,
              characteristic.isNotifying else {
            finishConnection(result: .failure(BluetoothGATTTransportError.notificationFailed));
            return;
        }

        maximumWriteLength = peripheral.maximumWriteValueLength(for: .withResponse);
        finishConnection(result: .success(maximumWriteLength));
    }

    /// Advances the serialized write queue after native acknowledgement.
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

        isWriteInFlight = false;
        sendNextWriteIfAvailable();
    }

    /// Routes notifications through the active device-protocol interpreter.
    ///
    /// - Since: 1.0.0
    ///
    internal func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil,
              characteristic.uuid == notificationCharacteristic?.uuid,
              let data = characteristic.value,
              let notificationHandler = notificationHandler else {
            finishExchange(result: .failure(BluetoothGATTTransportError.notificationFailed));
            return;
        }

        do {
            switch try notificationHandler(data) {
                case .ignore, .waitForMore: do {
                    return;
                }

                case .acknowledge(let acknowledgement): do {
                    pendingAcknowledgementWrites.append(acknowledgement);
                    sendNextWriteIfAvailable();
                }

                case .complete(let response): do {
                    pendingCompletion = response;
                    finishExchangeIfReady();
                }
            }
        } catch {
            finishExchange(result: .failure(error));
        }
    }

    /// Stores one connection operation and prepares the native manager.
    ///
    /// - Since: 1.0.0
    ///
    private func beginConnection(
        _ request: BluetoothGATTRetainedSessionRequest,
        continuation: CheckedContinuation<Int, Error>
    ) {
        guard connectionContinuation == nil,
              exchangeContinuation == nil else {
            continuation.resume(throwing: BluetoothGATTTransportError.operationBusy);
            return;
        }

        if let activePeripheral = activePeripheral,
           activePeripheral.identifier == request.deviceIdentifier,
           activePeripheral.state == .connected,
           maximumWriteLength > 0 {
            continuation.resume(returning: maximumWriteLength);
            return;
        }

        if activePeripheral != nil {
            continuation.resume(throwing: BluetoothGATTTransportError.operationBusy);
            return;
        }

        sessionRequest = request;
        connectionContinuation = continuation;
        prepareCentralManager();

        let timeout = DispatchWorkItem { [weak self] in
            self?.finishConnection(
                result: .failure(BluetoothGATTTransportError.timedOut)
            );
        };
        connectionTimeout = timeout;
        bluetoothQueue.asyncAfter(
            deadline: .now() + max(0, request.timeoutSeconds),
            execute: timeout
        );

        if let centralManager = centralManager,
           centralManager.state == .poweredOn {
            startConnection(using: centralManager);
        }
    }

    /// Retrieves and connects the requested Core Bluetooth peripheral.
    ///
    /// - Since: 1.0.0
    ///
    private func startConnection(using central: CBCentralManager) {
        guard let request = sessionRequest else {
            finishConnection(result: .failure(BluetoothGATTTransportError.deviceUnavailable));
            return;
        }

        guard let peripheral = central.retrievePeripherals(
            withIdentifiers: [request.deviceIdentifier]
        ).first else {
            finishConnection(result: .failure(BluetoothGATTTransportError.deviceUnavailable));
            return;
        }

        activePeripheral = peripheral;
        peripheral.delegate = self;

        if peripheral.state == .connected {
            peripheral.discoverServices([CBUUID(string: request.serviceIdentifier)]);
        } else {
            central.connect(peripheral);
        }
    }

    /// Stores one serialized exchange and starts its first write.
    ///
    /// - Since: 1.0.0
    ///
    private func beginExchange(
        _ request: BluetoothGATTRetainedExchangeRequest,
        continuation: CheckedContinuation<Data, Error>
    ) {
        guard exchangeContinuation == nil,
              connectionContinuation == nil else {
            continuation.resume(throwing: BluetoothGATTTransportError.operationBusy);
            return;
        }

        guard activePeripheral?.state == .connected,
              writeCharacteristic != nil,
              notificationCharacteristic?.isNotifying == true,
              !request.writes.isEmpty,
              request.writes.allSatisfy({ data in
                  !data.isEmpty && data.count <= maximumWriteLength
              }) else {
            continuation.resume(throwing: BluetoothGATTTransportError.deviceUnavailable);
            return;
        }

        exchangeContinuation = continuation;
        notificationHandler = request.handleNotification;
        pendingRequestWrites = request.writes;
        pendingAcknowledgementWrites = [];
        pendingCompletion = nil;
        isWriteInFlight = false;

        let timeout = DispatchWorkItem { [weak self] in
            self?.finishExchange(result: .failure(BluetoothGATTTransportError.timedOut));
        };
        exchangeTimeout = timeout;
        bluetoothQueue.asyncAfter(
            deadline: .now() + max(0, request.timeoutSeconds),
            execute: timeout
        );
        sendNextWriteIfAvailable();
    }

    /// Sends acknowledgements before remaining request fragments when queued.
    ///
    /// - Since: 1.0.0
    ///
    private func sendNextWriteIfAvailable() {
        guard exchangeContinuation != nil,
              !isWriteInFlight,
              let peripheral = activePeripheral,
              let writeCharacteristic = writeCharacteristic else {
            return;
        }

        let data: Data?;
        if !pendingAcknowledgementWrites.isEmpty {
            data = pendingAcknowledgementWrites.removeFirst();
        } else if !pendingRequestWrites.isEmpty {
            data = pendingRequestWrites.removeFirst();
        } else {
            data = nil;
        }

        guard let data = data else {
            finishExchangeIfReady();
            return;
        }

        isWriteInFlight = true;
        peripheral.writeValue(data, for: writeCharacteristic, type: .withResponse);
    }

    /// Completes only after response decoding and every queued write finish.
    ///
    /// - Since: 1.0.0
    ///
    private func finishExchangeIfReady() {
        guard !isWriteInFlight,
              pendingRequestWrites.isEmpty,
              pendingAcknowledgementWrites.isEmpty,
              let pendingCompletion = pendingCompletion else {
            return;
        }

        finishExchange(result: .success(pendingCompletion));
    }

    /// Resolves connection readiness once and optionally cancels on failure.
    ///
    /// - Since: 1.0.0
    ///
    private func finishConnection(
        result: Result<Int, Error>,
        cancelPeripheral: Bool = true
    ) {
        guard let continuation = connectionContinuation else {
            return;
        }

        connectionTimeout?.cancel();
        connectionTimeout = nil;
        connectionContinuation = nil;
        continuation.resume(with: result);

        if case .failure = result,
           cancelPeripheral,
           let activePeripheral = activePeripheral {
            centralManager?.cancelPeripheralConnection(activePeripheral);
            clearRetainedSession();
        }
    }

    /// Resolves an exchange once without releasing the retained connection.
    ///
    /// - Since: 1.0.0
    ///
    private func finishExchange(result: Result<Data, Error>) {
        guard let continuation = exchangeContinuation else {
            return;
        }

        exchangeTimeout?.cancel();
        exchangeTimeout = nil;
        exchangeContinuation = nil;
        notificationHandler = nil;
        pendingRequestWrites = [];
        pendingAcknowledgementWrites = [];
        pendingCompletion = nil;
        isWriteInFlight = false;
        continuation.resume(with: result);
    }

    /// Clears endpoint state without resolving already completed operations.
    ///
    /// - Since: 1.0.0
    ///
    private func clearRetainedSession() {
        sessionRequest = nil;
        activePeripheral?.delegate = nil;
        activePeripheral = nil;
        writeCharacteristic = nil;
        notificationCharacteristic = nil;
        maximumWriteLength = 0;
    }

    /// Clears native state and resumes every disconnection waiter exactly once.
    ///
    /// - Since: 1.0.0
    ///
    private func finishDisconnection() {
        disconnectionTimeout?.cancel();
        disconnectionTimeout = nil;
        disconnectingPeripheralIdentifier = nil;
        clearRetainedSession();

        let continuations = disconnectionContinuations;
        disconnectionContinuations = [];
        continuations.forEach { continuation in
            continuation.resume();
        };
    }

    /// Fails every pending operation for an unavailable Bluetooth manager.
    ///
    /// - Since: 1.0.0
    ///
    private func failAllPendingOperations(with error: BluetoothGATTTransportError) {
        finishExchange(result: .failure(error));
        finishConnection(result: .failure(error));

        if !disconnectionContinuations.isEmpty {
            finishDisconnection();
        }
    }

    /// Lazily creates the native central manager on its owning queue.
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
