import Foundation;

#if os(macOS)
import IOKit;
import IOUSBHost;
import IvratoUSBCompatibility;
#endif

///
/// Plustek ePhoto Z300 USB Device.
///
/// Identifies one known Z300-family interface without treating every observed
/// revision as supported. The adapter decides whether a variant has completed
/// qualification before exposing scan actions.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300USBDevice: Equatable, Sendable {
    internal enum Variant: String, Sendable {
        case m11u;
        case m21u;
    }

    internal let identifier: String;
    internal let name: String;
    internal let variant: Variant;
    internal let vendorIdentifier: UInt16;
    internal let productIdentifier: UInt16;
    internal let locationIdentifier: UInt32;
    internal let serialNumber: String?;
}

///
/// Plustek ePhoto Z300 USB Control Transfer.
///
/// Describes a vendor control request without embedding captured device data.
/// The Z300 adapter constructs requests from protocol rules and validates all
/// lengths before the native transport receives them.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300USBControlTransfer: Equatable, Sendable {
    internal enum Direction: Sendable {
        case deviceToHost;
        case hostToDevice;
    }

    internal let direction: Direction;
    internal let request: UInt8;
    internal let value: UInt16;
    internal let index: UInt16;
    internal let payload: Data;
    internal let expectedResponseLength: Int;
    internal let timeoutSeconds: TimeInterval;

    ///
    /// Plustek ePhoto Z300 USB Control Transfer - Constructor.
    ///
    /// Keeps outgoing payloads and incoming lengths mutually exclusive so a
    /// malformed protocol command cannot reach IOUSBHost.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        direction: Direction,
        request: UInt8,
        value: UInt16,
        index: UInt16,
        payload: Data = Data(),
        expectedResponseLength: Int = 0,
        timeoutSeconds: TimeInterval = 2
    ) throws {
        guard timeoutSeconds > 0 else {
            throw PlustekEPhotoZ300USBTransportError.invalidTimeout;
        }

        switch direction {
            case .deviceToHost: do {
                guard payload.isEmpty,
                      expectedResponseLength >= 0,
                      expectedResponseLength <= Int(UInt16.max) else {
                    throw PlustekEPhotoZ300USBTransportError.invalidControlTransfer;
                }
            }

            case .hostToDevice: do {
                guard expectedResponseLength == 0,
                      payload.count <= Int(UInt16.max) else {
                    throw PlustekEPhotoZ300USBTransportError.invalidControlTransfer;
                }
            }
        }

        self.direction = direction;
        self.request = request;
        self.value = value;
        self.index = index;
        self.payload = payload;
        self.expectedResponseLength = expectedResponseLength;
        self.timeoutSeconds = timeoutSeconds;
    }
}

///
/// Plustek ePhoto Z300 USB Connection.
///
/// Serializes access to one claimed scanner interface. Device commands remain
/// in the adapter and can be tested with a fake implementation of this boundary.
///
/// - Since: 1.0.0
///
internal protocol PlustekEPhotoZ300USBConnection: Sendable {
    func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data;
    func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data;
    func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws;
    func close() async;
}

///
/// Plustek ePhoto Z300 USB Transport.
///
/// Separates platform USB access from scanner lifecycle and image processing.
///
/// - Since: 1.0.0
///
internal protocol PlustekEPhotoZ300USBTransport: Sendable {
    func discover() async throws -> [PlustekEPhotoZ300USBDevice];
    func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection;
}

///
/// Plustek ePhoto Z300 USB Transport Error.
///
/// Keeps IOUSBHost details inside the macOS transport while preserving useful
/// diagnostics for the device adapter and qualification bundle.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300USBTransportError: LocalizedError, Equatable, Sendable {
    case unavailableOnPlatform;
    case deviceUnavailable;
    case connectionClosed;
    case invalidControlTransfer;
    case invalidBulkTransfer;
    case invalidTimeout;
    case incompleteTransfer(expected: Int, actual: Int);
    case inputOutputFailure(String);

    ///
    /// Plustek ePhoto Z300 USB Transport Error - Error Description.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .unavailableOnPlatform: do {
                return String(localized: "Direct Plustek ePhoto Z300 USB access is available only on Mac.", bundle: .module);
            }

            case .deviceUnavailable: do {
                return String(localized: "The selected Plustek ePhoto Z300 is no longer connected.", bundle: .module);
            }

            case .connectionClosed: do {
                return String(localized: "The Plustek ePhoto Z300 USB connection is closed.", bundle: .module);
            }

            case .invalidControlTransfer: do {
                return String(localized: "The Plustek ePhoto Z300 control request is invalid.", bundle: .module);
            }

            case .invalidBulkTransfer: do {
                return String(localized: "The Plustek ePhoto Z300 bulk request is invalid.", bundle: .module);
            }

            case .invalidTimeout: do {
                return String(localized: "The Plustek ePhoto Z300 USB timeout must be greater than zero.", bundle: .module);
            }

            case let .incompleteTransfer(expected, actual): do {
                return String(
                    localized: "The Plustek ePhoto Z300 transferred \(actual) of \(expected) expected bytes.",
                    bundle: .module,
                    comment: "The placeholders are the transferred and expected byte counts."
                );
            }

            case let .inputOutputFailure(message): do {
                return String(
                    localized: "The Plustek ePhoto Z300 USB operation failed: \(message)",
                    bundle: .module,
                    comment: "The placeholder is a technical USB diagnostic that stays in English."
                );
            }
        }
    }
}

#if os(macOS)
///
/// IOUSBHost Plustek ePhoto Z300 Transport.
///
/// Discovers only the two Z300 identities observed in Plustek's installed
/// driver. Opening a device claims interface zero for an adapter-owned session.
///
/// - Since: 1.0.0
///
internal struct IOUSBHostPlustekEPhotoZ300Transport: PlustekEPhotoZ300USBTransport {
    private static let vendorIdentifier: UInt16 = 0x07b3;
    private static let m11ProductIdentifier: UInt16 = 0x131c;
    private static let m21ProductIdentifier: UInt16 = 0x143d;
    private static let interfacePublicationAttemptCount: Int = 100;
    private static let interfacePublicationDelayNanoseconds: UInt64 = 50_000_000;

    ///
    /// IOUSBHost Plustek ePhoto Z300 Transport - Discover.
    ///
    /// Reads registry identity without claiming the scanner interface.
    ///
    /// - Since: 1.0.0
    ///
    internal func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        var devices: [PlustekEPhotoZ300USBDevice] = [];
        for productIdentifier in Self.knownProductIdentifiers {
            let services = try matchingDeviceServices(
                productIdentifier: productIdentifier
            );
            defer {
                IOObjectRelease(services);
            }

            var service = IOIteratorNext(services);
            while service != 0 {
                if let device = Self.device(from: service) {
                    devices.append(device);
                }

                IOObjectRelease(service);
                service = IOIteratorNext(services);
            }
        }

        return devices.sorted { left, right in
            left.identifier < right.identifier
        };
    }

    ///
    /// IOUSBHost Plustek ePhoto Z300 Transport - Open.
    ///
    /// Claims the exact location and USB identity returned by discovery.
    ///
    /// - Since: 1.0.0
    ///
    internal func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        var initialOpenError: PlustekEPhotoZ300USBTransportError?;
        do {
            if let connection = try openPublishedInterface(for: device) {
                return connection;
            }
        } catch let error as PlustekEPhotoZ300USBTransportError {
            initialOpenError = error;
        }

        if initialOpenError == nil {
            try configureDevice(for: device);
        }

        return try await waitForPublishedInterface(
            for: device,
            initialError: initialOpenError
        );
    }

    private func waitForPublishedInterface(
        for device: PlustekEPhotoZ300USBDevice,
        initialError: PlustekEPhotoZ300USBTransportError?
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        var lastOpenError = initialError;
        for attempt in 0..<Self.interfacePublicationAttemptCount {
            do {
                if let connection = try openPublishedInterface(for: device) {
                    return connection;
                }
            } catch let error as PlustekEPhotoZ300USBTransportError {
                lastOpenError = error;
            }

            if attempt < Self.interfacePublicationAttemptCount - 1 {
                try await Task.sleep(
                    nanoseconds: Self.interfacePublicationDelayNanoseconds
                );
            }
        }

        if let lastOpenError {
            throw lastOpenError;
        }

        throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
            "Interface zero did not appear after selecting the USB configuration."
        );
    }

    private static var knownProductIdentifiers: [UInt16] {
        return [
            Self.m11ProductIdentifier,
            Self.m21ProductIdentifier,
        ];
    }

    private func matchingDeviceServices(
        productIdentifier: UInt16
    ) throws -> io_iterator_t {
        guard let matchingDictionary = IOServiceMatching(
            "IOUSBHostDevice"
        ) as NSMutableDictionary? else {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                "IOUSBHostDevice matching is unavailable."
            );
        }
        matchingDictionary[kIOPropertyMatchKey] = [
            "idVendor": NSNumber(value: Self.vendorIdentifier),
            "idProduct": NSNumber(value: productIdentifier),
        ];
        return try matchingServices(using: matchingDictionary);
    }

    private func matchingInterfaceServices(
        productIdentifier: UInt16
    ) throws -> io_iterator_t {
        guard let matchingDictionary = IOServiceMatching(
            "IOUSBHostInterface"
        ) as NSMutableDictionary? else {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                "IOUSBHostInterface matching is unavailable."
            );
        }
        matchingDictionary[kIOPropertyMatchKey] = [
            "idVendor": NSNumber(value: Self.vendorIdentifier),
            "idProduct": NSNumber(value: productIdentifier),
            "bInterfaceNumber": NSNumber(value: 0),
        ];
        return try matchingServices(using: matchingDictionary);
    }

    private func matchingServices(
        using matchingDictionary: NSMutableDictionary
    ) throws -> io_iterator_t {
        var services: io_iterator_t = 0;
        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            matchingDictionary,
            &services
        );
        guard result == KERN_SUCCESS else {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                String(cString: mach_error_string(result))
            );
        }

        return services;
    }

    private func configureDevice(
        for device: PlustekEPhotoZ300USBDevice
    ) throws {
        let services = try matchingDeviceServices(
            productIdentifier: device.productIdentifier
        );
        defer {
            IOObjectRelease(services);
        }

        var service = IOIteratorNext(services);
        while service != 0 {
            if let candidate = Self.device(from: service),
               candidate.identifier == device.identifier {
                let compatibilityResult = ivrato_z300_legacy_configure_device(
                    service
                );
                if compatibilityResult == kIOReturnSuccess {
                    IOObjectRelease(service);
                    return;
                }

                do {
                    let hostDevice = try IOUSBHostDevice(
                        __ioService: service,
                        options: [],
                        queue: nil,
                        interestHandler: nil
                    );
                    defer {
                        hostDevice.destroy();
                    }

                    let descriptor = try hostDevice.configurationDescriptor(with: 0);
                    let configurationValue = Int(
                        descriptor.pointee.bConfigurationValue
                    );
                    guard configurationValue > 0 else {
                        throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                            "The scanner reported an invalid USB configuration value."
                        );
                    }

                    try hostDevice.__configure(
                        withValue: configurationValue,
                        matchInterfaces: true
                    );
                    IOObjectRelease(service);
                    return;
                } catch let error as PlustekEPhotoZ300USBTransportError {
                    IOObjectRelease(service);
                    throw error;
                } catch {
                    IOObjectRelease(service);
                    throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                        "The compatibility device configuration failed with "
                            + Self.ioReturnDescription(compatibilityResult)
                            + "; IOUSBHost failed with "
                            + error.localizedDescription
                    );
                }
            }

            IOObjectRelease(service);
            service = IOIteratorNext(services);
        }

        throw PlustekEPhotoZ300USBTransportError.deviceUnavailable;
    }

    private func openPublishedInterface(
        for device: PlustekEPhotoZ300USBDevice
    ) throws -> (any PlustekEPhotoZ300USBConnection)? {
        let services = try matchingInterfaceServices(
            productIdentifier: device.productIdentifier
        );
        defer {
            IOObjectRelease(services);
        }

        var service = IOIteratorNext(services);
        while service != 0 {
            if let candidate = Self.device(from: service),
               candidate.identifier == device.identifier {
                var compatibilityConnection: IvratoZ300LegacyConnection?;
                let compatibilityResult = ivrato_z300_legacy_open(
                    service,
                    &compatibilityConnection
                );
                if compatibilityResult == kIOReturnSuccess,
                   let compatibilityConnection {
                    let packetSize = Int(
                        ivrato_z300_legacy_bulk_input_packet_size(
                            compatibilityConnection
                        )
                    );
                    guard packetSize > 0 else {
                        ivrato_z300_legacy_close(compatibilityConnection);
                        IOObjectRelease(service);
                        throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
                    }

                    IOObjectRelease(service);
                    return IOUSBLibPlustekEPhotoZ300Connection(
                        connection: compatibilityConnection,
                        bulkInputPacketSize: packetSize
                    );
                }

                do {
                    let interface = try IOUSBHostInterface(
                        __ioService: service,
                        options: [],
                        queue: nil,
                        interestHandler: nil
                    );
                    IOObjectRelease(service);
                    return IOUSBHostPlustekEPhotoZ300Connection(
                        interface: interface
                    );
                } catch {
                    IOObjectRelease(service);
                    throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                        "The compatibility interface failed with "
                            + Self.ioReturnDescription(compatibilityResult)
                            + "; IOUSBHost failed with "
                            + error.localizedDescription
                    );
                }
            }

            IOObjectRelease(service);
            service = IOIteratorNext(services);
        }

        return nil;
    }

    private static func ioReturnDescription(_ result: IOReturn) -> String {
        let message = String(cString: mach_error_string(result));
        let hexadecimal = String(
            format: "0x%08X",
            UInt32(bitPattern: result)
        );
        return "\(message) (\(hexadecimal))";
    }

    private static func device(
        from service: io_service_t
    ) -> PlustekEPhotoZ300USBDevice? {
        guard let vendorNumber = registryNumber("idVendor", service: service),
              let productNumber = registryNumber("idProduct", service: service),
              let locationNumber = registryNumber("locationID", service: service) else {
            return nil;
        }

        let vendorIdentifier = vendorNumber.uint16Value;
        let productIdentifier = productNumber.uint16Value;
        let variant: PlustekEPhotoZ300USBDevice.Variant;
        switch productIdentifier {
            case Self.m11ProductIdentifier: do {
                variant = .m11u;
            }

            case Self.m21ProductIdentifier: do {
                variant = .m21u;
            }

            default: do {
                return nil;
            }
        }

        let locationIdentifier = locationNumber.uint32Value;
        let productName = registryString("USB Product Name", service: service)
            ?? "Plustek ePhoto Z300";
        let serialNumber = registryString("USB Serial Number", service: service);
        let identifier = String(
            format: "%04X:%04X:%08X",
            vendorIdentifier,
            productIdentifier,
            locationIdentifier
        );

        return PlustekEPhotoZ300USBDevice(
            identifier: identifier,
            name: productName,
            variant: variant,
            vendorIdentifier: vendorIdentifier,
            productIdentifier: productIdentifier,
            locationIdentifier: locationIdentifier,
            serialNumber: serialNumber
        );
    }

    private static func registryNumber(
        _ key: String,
        service: io_service_t
    ) -> NSNumber? {
        return IORegistryEntryCreateCFProperty(
            service,
            key as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? NSNumber;
    }

    private static func registryString(
        _ key: String,
        service: io_service_t
    ) -> String? {
        return IORegistryEntryCreateCFProperty(
            service,
            key as CFString,
            kCFAllocatorDefault,
            0
        )?.takeRetainedValue() as? String;
    }
}

///
/// IOUSBLib Plustek ePhoto Z300 Connection.
///
/// Uses the public compatibility user client for a scanner interface when
/// IOUSBHost cannot construct its interface object in an App Sandbox process.
/// Scanner commands remain behind the same transport boundary as IOUSBHost.
///
/// - Since: 1.0.0
///
private actor IOUSBLibPlustekEPhotoZ300Connection: PlustekEPhotoZ300USBConnection {
    private static let bulkInputEndpoint: UInt8 = 0x81;
    private static let bulkOutputEndpoint: UInt8 = 0x02;

    private var connection: IvratoZ300LegacyConnection?;
    private let bulkInputPacketSize: Int;
    private var bulkInputRemainder: Data = Data();

    fileprivate init(
        connection: IvratoZ300LegacyConnection,
        bulkInputPacketSize: Int
    ) {
        self.connection = connection;
        self.bulkInputPacketSize = bulkInputPacketSize;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        guard let connection else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }

        let transferLength = (transfer.direction == .deviceToHost)
            ? transfer.expectedResponseLength
            : transfer.payload.count;
        let mutableData = (transfer.direction == .deviceToHost)
            ? NSMutableData(length: transferLength)
            : NSMutableData(data: transfer.payload);
        guard let mutableData else {
            throw PlustekEPhotoZ300USBTransportError.invalidControlTransfer;
        }

        var bytesTransferred: UInt32 = 0;
        let result = ivrato_z300_legacy_control_transfer(
            connection,
            (transfer.direction == .deviceToHost) ? 0xc0 : 0x40,
            transfer.request,
            transfer.value,
            transfer.index,
            mutableData.mutableBytes,
            UInt16(transferLength),
            try Self.timeoutMilliseconds(transfer.timeoutSeconds),
            &bytesTransferred
        );
        try Self.requireSuccess(result);

        guard Int(bytesTransferred) == transferLength else {
            throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                expected: transferLength,
                actual: Int(bytesTransferred)
            );
        }

        return Data(bytes: mutableData.bytes, count: Int(bytesTransferred));
    }

    fileprivate func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        guard let connection else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }
        guard endpointAddress == Self.bulkInputEndpoint,
              length > 0,
              timeoutSeconds > 0,
              timeoutSeconds.isFinite else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        var result = Data();
        if !bulkInputRemainder.isEmpty {
            let consumedLength = min(length, bulkInputRemainder.count);
            result.append(bulkInputRemainder.prefix(consumedLength));
            bulkInputRemainder.removeFirst(consumedLength);
        }

        let remainingLength = length - result.count;
        let alignedLength = remainingLength
            - (remainingLength % bulkInputPacketSize);
        if alignedLength > 0 {
            result.append(
                try Self.readFromPipe(
                    connection: connection,
                    length: alignedLength,
                    minimumLength: alignedLength,
                    timeoutSeconds: timeoutSeconds
                )
            );
        }

        let trailingLength = length - result.count;
        if trailingLength > 0 {
            let packet = try Self.readFromPipe(
                connection: connection,
                length: bulkInputPacketSize,
                minimumLength: trailingLength,
                timeoutSeconds: timeoutSeconds
            );
            result.append(packet.prefix(trailingLength));
            bulkInputRemainder = Data(packet.dropFirst(trailingLength));
        }

        guard result.count == length else {
            throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                expected: length,
                actual: result.count
            );
        }

        return result;
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        guard let connection else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }
        guard endpointAddress == Self.bulkOutputEndpoint,
              !data.isEmpty,
              data.count <= Int(UInt32.max),
              timeoutSeconds > 0,
              timeoutSeconds.isFinite else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        let mutableData = NSMutableData(data: data);
        let result = ivrato_z300_legacy_write_bulk(
            connection,
            endpointAddress,
            mutableData.mutableBytes,
            UInt32(data.count),
            try Self.timeoutMilliseconds(timeoutSeconds)
        );
        try Self.requireSuccess(result);
    }

    fileprivate func close() async {
        bulkInputRemainder.removeAll(keepingCapacity: false);
        if let connection {
            ivrato_z300_legacy_close(connection);
        }
        connection = nil;
    }

    private static func readFromPipe(
        connection: IvratoZ300LegacyConnection,
        length: Int,
        minimumLength: Int,
        timeoutSeconds: TimeInterval
    ) throws -> Data {
        guard length > 0,
              length <= Int(UInt32.max) else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        let mutableData = NSMutableData(length: length)!;
        var bytesTransferred = UInt32(length);
        let result = ivrato_z300_legacy_read_bulk(
            connection,
            Self.bulkInputEndpoint,
            mutableData.mutableBytes,
            &bytesTransferred,
            try Self.timeoutMilliseconds(timeoutSeconds)
        );
        try Self.requireSuccess(result);
        guard Int(bytesTransferred) >= minimumLength,
              Int(bytesTransferred) <= length else {
            throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                expected: minimumLength,
                actual: Int(bytesTransferred)
            );
        }

        return Data(bytes: mutableData.bytes, count: Int(bytesTransferred));
    }

    private static func timeoutMilliseconds(
        _ timeoutSeconds: TimeInterval
    ) throws -> UInt32 {
        guard timeoutSeconds > 0,
              timeoutSeconds.isFinite else {
            throw PlustekEPhotoZ300USBTransportError.invalidTimeout;
        }

        let milliseconds = max(1, (timeoutSeconds * 1_000).rounded(.up));
        return UInt32(min(milliseconds, Double(UInt32.max)));
    }

    private static func requireSuccess(_ result: IOReturn) throws {
        guard result == kIOReturnSuccess else {
            let message = String(cString: mach_error_string(result));
            let hexadecimal = String(
                format: "0x%08X",
                UInt32(bitPattern: result)
            );
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                "\(message) (\(hexadecimal))"
            );
        }
    }
}

///
/// IOUSBHost Plustek ePhoto Z300 Connection.
///
/// Owns exclusive interface zero access and serializes synchronous IOUSBHost
/// calls behind actor isolation.
///
/// - Since: 1.0.0
///
private actor IOUSBHostPlustekEPhotoZ300Connection: PlustekEPhotoZ300USBConnection {
    private static let bulkInputEndpoint: UInt8 = 0x81;
    private static let bulkOutputEndpoint: UInt8 = 0x02;

    private var interface: IOUSBHostInterface?;
    private var bulkInputPipe: IOUSBHostPipe?;
    private var bulkOutputPipe: IOUSBHostPipe?;
    private var bulkInputPacketSize: Int?;
    private var bulkInputRemainder: Data = Data();

    fileprivate init(interface: IOUSBHostInterface) {
        self.interface = interface;
    }

    fileprivate func sendControlTransfer(
        _ transfer: PlustekEPhotoZ300USBControlTransfer
    ) async throws -> Data {
        guard let interface else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }

        let transferLength = (transfer.direction == .deviceToHost)
            ? transfer.expectedResponseLength
            : transfer.payload.count;
        let mutableData = (transfer.direction == .deviceToHost)
            ? NSMutableData(length: transferLength)
            : NSMutableData(data: transfer.payload);
        guard let mutableData else {
            throw PlustekEPhotoZ300USBTransportError.invalidControlTransfer;
        }

        let requestType: UInt8 = (transfer.direction == .deviceToHost) ? 0xc0 : 0x40;
        let request = IOUSBDeviceRequest(
            bmRequestType: requestType,
            bRequest: transfer.request,
            wValue: transfer.value,
            wIndex: transfer.index,
            wLength: UInt16(transferLength)
        );
        var bytesTransferred = 0;

        do {
            try interface.__send(
                request,
                data: mutableData,
                bytesTransferred: &bytesTransferred,
                completionTimeout: transfer.timeoutSeconds
            );
        } catch {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                error.localizedDescription
            );
        }

        guard bytesTransferred == transferLength else {
            throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                expected: transferLength,
                actual: bytesTransferred
            );
        }

        return Data(bytes: mutableData.bytes, count: bytesTransferred);
    }

    fileprivate func readBulk(
        endpointAddress: UInt8,
        length: Int,
        timeoutSeconds: TimeInterval
    ) async throws -> Data {
        guard let interface else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }
        guard endpointAddress == Self.bulkInputEndpoint,
              length > 0,
              timeoutSeconds > 0 else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        do {
            let (bulkInputPipe, bulkInputPacketSize) = try inputChannel(
                interface: interface
            );
            var result = Data();
            if !bulkInputRemainder.isEmpty {
                let consumedLength = min(length, bulkInputRemainder.count);
                result.append(bulkInputRemainder.prefix(consumedLength));
                bulkInputRemainder.removeFirst(consumedLength);
            }

            let remainingLength = length - result.count;
            let alignedLength = remainingLength
                - (remainingLength % bulkInputPacketSize);
            if alignedLength > 0 {
                result.append(
                    try Self.readFromPipe(
                        from: bulkInputPipe,
                        interface: interface,
                        length: alignedLength,
                        minimumLength: alignedLength,
                        timeoutSeconds: timeoutSeconds
                    )
                );
            }

            let trailingLength = length - result.count;
            if trailingLength > 0 {
                let packet = try Self.readFromPipe(
                    from: bulkInputPipe,
                    interface: interface,
                    length: bulkInputPacketSize,
                    minimumLength: trailingLength,
                    timeoutSeconds: timeoutSeconds
                );
                result.append(packet.prefix(trailingLength));
                bulkInputRemainder = Data(packet.dropFirst(trailingLength));
            }

            guard result.count == length else {
                throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                    expected: length,
                    actual: result.count
                );
            }

            return result;
        } catch let error as PlustekEPhotoZ300USBTransportError {
            throw error;
        } catch {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                error.localizedDescription
            );
        }
    }

    fileprivate func writeBulk(
        endpointAddress: UInt8,
        data: Data,
        timeoutSeconds: TimeInterval
    ) async throws {
        guard let interface else {
            throw PlustekEPhotoZ300USBTransportError.connectionClosed;
        }
        guard endpointAddress == Self.bulkOutputEndpoint,
              !data.isEmpty,
              timeoutSeconds > 0 else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        do {
            let bulkOutputPipe = try outputPipe(interface: interface);
            let mutableData = try interface.ioData(withCapacity: data.count);
            data.copyBytes(
                to: mutableData.mutableBytes.assumingMemoryBound(to: UInt8.self),
                count: data.count
            );
            var bytesTransferred = 0;
            try bulkOutputPipe.__sendIORequest(
                with: mutableData,
                bytesTransferred: &bytesTransferred,
                completionTimeout: timeoutSeconds
            );
            guard bytesTransferred == data.count else {
                throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                    expected: data.count,
                    actual: bytesTransferred
                );
            }
        } catch let error as PlustekEPhotoZ300USBTransportError {
            throw error;
        } catch {
            throw PlustekEPhotoZ300USBTransportError.inputOutputFailure(
                error.localizedDescription
            );
        }
    }

    fileprivate func close() async {
        bulkInputRemainder.removeAll(keepingCapacity: false);
        bulkInputPipe = nil;
        bulkOutputPipe = nil;
        interface?.destroy();
        interface = nil;
    }

    private func inputChannel(
        interface: IOUSBHostInterface
    ) throws -> (pipe: IOUSBHostPipe, packetSize: Int) {
        if let bulkInputPipe,
           let bulkInputPacketSize {
            return (bulkInputPipe, bulkInputPacketSize);
        }

        let pipe = try interface.copyPipe(withAddress: Int(Self.bulkInputEndpoint));
        let rawPacketSize = UInt16(
            littleEndian: pipe.descriptors.pointee.descriptor.wMaxPacketSize
        );
        let packetSize = Int(rawPacketSize & 0x07ff);
        guard packetSize > 0 else {
            throw PlustekEPhotoZ300USBTransportError.invalidBulkTransfer;
        }

        bulkInputPipe = pipe;
        bulkInputPacketSize = packetSize;
        return (pipe, packetSize);
    }

    private func outputPipe(
        interface: IOUSBHostInterface
    ) throws -> IOUSBHostPipe {
        if let bulkOutputPipe {
            return bulkOutputPipe;
        }

        let pipe = try interface.copyPipe(withAddress: Int(Self.bulkOutputEndpoint));
        bulkOutputPipe = pipe;
        return pipe;
    }

    private static func readFromPipe(
        from pipe: IOUSBHostPipe,
        interface: IOUSBHostInterface,
        length: Int,
        minimumLength: Int,
        timeoutSeconds: TimeInterval
    ) throws -> Data {
        let mutableData = try interface.ioData(withCapacity: length);
        var bytesTransferred = 0;
        try pipe.__sendIORequest(
            with: mutableData,
            bytesTransferred: &bytesTransferred,
            completionTimeout: timeoutSeconds
        );
        guard bytesTransferred >= minimumLength,
              bytesTransferred <= length else {
            throw PlustekEPhotoZ300USBTransportError.incompleteTransfer(
                expected: minimumLength,
                actual: bytesTransferred
            );
        }

        return Data(bytes: mutableData.bytes, count: bytesTransferred);
    }
}
#endif
