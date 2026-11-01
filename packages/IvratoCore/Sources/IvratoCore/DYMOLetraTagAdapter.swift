import Foundation;

///
/// DYMO LetraTag Adapter.
///
/// Translates Ivrato discovery and print requests into the verified LT-200B
/// profile and protocol while delegating native I/O to a Bluetooth transport.
///
/// - Since: 1.0.0
///
public final class DYMOLetraTagAdapter: PrintingDeviceAdapter, @unchecked Sendable {
    public let identifier: String = DYMOLetraTagProfile.adapterIdentifier;
    public let discoveryRequiresUserAction: Bool = true;
    public let refreshesPairedDevicesPeriodically: Bool = true;
    public let periodicDiscoveryIntervalSeconds: Double = 8;

    private static let serviceIdentifier: String = "BE3DD650-2B3D-42F1-99C1-F0F749DD0678";
    private static let requestIdentifier: String = "BE3DD651-2B3D-42F1-99C1-F0F749DD0678";
    private static let replyIdentifier: String = "BE3DD652-2B3D-42F1-99C1-F0F749DD0678";
    private static let discoveryDurationSeconds: Double = 4;
    private static let printTimeoutSeconds: Double = 30;

    private let transport: any BluetoothGATTTransporting;

    ///
    /// DYMO LetraTag Adapter - Constructor.
    ///
    /// Uses the Apple Core Bluetooth transport while keeping native lifecycle
    /// details outside this device-family translator.
    ///
    /// - Since: 1.0.0
    ///
    public init() {
        self.transport = CoreBluetoothGATTTransport();
    }

    ///
    /// DYMO LetraTag Adapter - Transport Constructor.
    ///
    /// Accepts a transport boundary for deterministic adapter verification.
    /// Production callers use the public Core Bluetooth constructor.
    ///
    /// - Parameter transport: Bluetooth GATT transport implementation.
    ///
    /// - Since: 1.0.0
    ///
    internal init(transport: any BluetoothGATTTransporting) {
        self.transport = transport;
    }

    ///
    /// DYMO LetraTag Adapter - Discover.
    ///
    /// Identifies verified LetraTag candidates from transport advertisements
    /// and converts them into capability-driven Ivrato device descriptors.
    ///
    /// - Returns: Nearby supported LT-200B printer descriptors.
    /// - Throws: A mapped Bluetooth discovery error.
    ///
    /// - Since: 1.0.0
    ///
    public func discover() async throws -> [DeviceDescriptor] {
        do {
            let advertisements = try await transport.discover(
                durationSeconds: Self.discoveryDurationSeconds,
                matching: { advertisement in
                    Self.matchesAdvertisement(advertisement);
                }
            );

            return advertisements.map { advertisement in
                Self.makeDeviceDescriptor(
                    advertisement: advertisement,
                    adapterIdentifier: self.identifier
                );
            };
        } catch {
            throw Self.mapTransportError(error);
        }
    }

    ///
    /// DYMO LetraTag Adapter - Prepare Print.
    ///
    /// Applies the device-selected-width by 30 monochrome raster before confirmation so
    /// the preview and Library artifact match the device-bound pixels.
    ///
    /// - Parameters:
    ///   - request: Rendered label request.
    ///   - device: Destination LT-200B.
    /// - Returns: Exact monochrome preview PNG.
    /// - Throws: A device, dimension, content, or raster preparation error.
    ///
    /// - Since: 1.0.0
    ///
    public func preparePrint(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation {
        let preparedJob = try makePreparedJob(request, on: device);

        return PrintJobPreparation(
            imageData: preparedJob.previewImageData,
            fileExtension: "png"
        );
    }

    ///
    /// DYMO LetraTag Adapter - Print.
    ///
    /// Revalidates prepared pixels, supplies protocol packets to the native
    /// transport, and interprets the accepted raw printer reply.
    ///
    /// - Parameters:
    ///   - request: Prepared label image request.
    ///   - device: Destination LT-200B.
    /// - Throws: A preparation, Bluetooth, timeout, or printer-status error.
    ///
    /// - Since: 1.0.0
    ///
    public func print(_ request: PrintJobRequest, on device: DeviceDescriptor) async throws {
        let preparedJob = try makePreparedJob(request, on: device);

        guard let deviceIdentifier = UUID(uuidString: device.id) else {
            throw DeviceOperationError.unknownDevice;
        }

        let replySequence = DYMOLetraTagReplySequence();
        let exchangeRequest = BluetoothGATTExchangeRequest(
            deviceIdentifier: deviceIdentifier,
            serviceIdentifier: Self.serviceIdentifier,
            writeCharacteristicIdentifier: Self.requestIdentifier,
            notificationCharacteristicIdentifier: Self.replyIdentifier,
            timeoutSeconds: Self.printTimeoutSeconds,
            makeWrites: { maximumWriteLength in
                try DYMOLetraTagEncoder.makeWrites(
                    bodyData: preparedJob.bodyData,
                    maximumWriteLength: maximumWriteLength
                );
            },
            handleNotification: { notification in
                replySequence.receive(notification);
            }
        );

        do {
            let replyData = try await transport.exchange(exchangeRequest);

            try DYMOLetraTagProtocol.validateReply(replyData);
        } catch {
            throw Self.mapTransportError(error);
        }
    }

    ///
    /// DYMO LetraTag Adapter - Make Prepared Job.
    ///
    /// Enforces adapter ownership and the physically verified adaptive area
    /// before image conversion or Bluetooth work begins.
    ///
    /// - Parameters:
    ///   - request: Rendered label request.
    ///   - device: Destination device descriptor.
    /// - Returns: Exact preview and protocol body.
    /// - Throws: An ownership, dimension, content, or raster error.
    ///
    /// - Since: 1.0.0
    ///
    private func makePreparedJob(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) throws -> DYMOLetraTagPreparedJob {
        guard device.adapterIdentifier == identifier,
              device.capabilities.contains(.printing) else {
            throw DeviceOperationError.unknownDevice;
        }

        guard let canvasWidthMillimeters = request.canvasWidthMillimeters,
              let canvasHeightMillimeters = request.canvasHeightMillimeters,
              DYMOLetraTagProfile.printArea.supports(
                widthMillimeters: canvasWidthMillimeters,
                heightMillimeters: canvasHeightMillimeters
              ),
              DYMOLetraTagProfile.logicalWidthPixels(
                forPrintableWidth: canvasWidthMillimeters
              ) != nil else {
            throw DYMOLetraTagError.invalidDimensions;
        }

        switch request.content {
            case .text: do {
                throw DYMOLetraTagError.unsupportedContent;
            }

            case .image(let imageData, _): do {
                return try DYMOLetraTagEncoder.prepare(imageData: imageData);
            }
        }
    }

    ///
    /// DYMO LetraTag Adapter - Matches Advertisement.
    ///
    /// Applies LT-200B model identification outside the native transport.
    /// A known local name or verified service makes a candidate discoverable.
    ///
    /// - Parameter advertisement: Transport-provided advertisement facts.
    /// - Returns: Whether the advertisement is an LT-200B candidate.
    ///
    /// - Since: 1.0.0
    ///
    private static func matchesAdvertisement(
        _ advertisement: BluetoothGATTAdvertisement
    ) -> Bool {
        let matchesName = advertisement.localName.localizedCaseInsensitiveContains("Letratag");
        let matchesService = advertisement.serviceIdentifiers.contains { serviceIdentifier in
            serviceIdentifier.caseInsensitiveCompare(Self.serviceIdentifier) == .orderedSame;
        };

        return matchesName || matchesService;
    }

    ///
    /// DYMO LetraTag Adapter - Make Device Descriptor.
    ///
    /// Adds the verified profile and optional advertised address to one
    /// transport identity without exposing Bluetooth objects to the app.
    ///
    /// - Parameters:
    ///   - advertisement: Matching Bluetooth advertisement facts.
    ///   - adapterIdentifier: Owning Ivrato adapter identifier.
    /// - Returns: Capability-driven LT-200B descriptor.
    ///
    /// - Since: 1.0.0
    ///
    private static func makeDeviceDescriptor(
        advertisement: BluetoothGATTAdvertisement,
        adapterIdentifier: String
    ) -> DeviceDescriptor {
        var identityFields: [DeviceIdentityField] = [];

        if let macAddress = DYMOLetraTagProfile.macAddress(
            fromAdvertisedName: advertisement.localName
        ) {
            identityFields.append(
                DeviceIdentityField(
                    id: "bluetooth-mac-address",
                    label: String(localized: "MAC address", bundle: .module, comment: "Device detail label for the printer's Bluetooth hardware address."),
                    value: macAddress
                )
            );
        }

        return DeviceDescriptor(
            id: advertisement.identifier.uuidString,
            name: "DYMO LetraTag 200B",
            adapterIdentifier: adapterIdentifier,
            capabilities: [.printing],
            identityFields: identityFields,
            printAreas: [DYMOLetraTagProfile.printArea]
        );
    }

    ///
    /// DYMO LetraTag Adapter - Map Transport Error.
    ///
    /// Converts native Bluetooth failures into the adapter's stable public
    /// error vocabulary while preserving protocol and preparation failures.
    ///
    /// - Parameter error: Transport or device-protocol error.
    /// - Returns: Adapter-facing operation error.
    ///
    /// - Since: 1.0.0
    ///
    private static func mapTransportError(_ error: Error) -> Error {
        guard let transportError = error as? BluetoothGATTTransportError else {
            return error;
        }

        switch transportError {
            case .unavailable: do {
                return DYMOLetraTagError.bluetoothUnavailable;
            }

            case .unauthorized: do {
                return DYMOLetraTagError.bluetoothUnauthorized;
            }

            case .operationBusy: do {
                return DYMOLetraTagError.operationBusy;
            }

            case .deviceUnavailable: do {
                return DeviceOperationError.unknownDevice;
            }

            case .connectionFailed: do {
                return DYMOLetraTagError.connectionFailed;
            }

            case .serviceUnavailable: do {
                return DYMOLetraTagError.serviceUnavailable;
            }

            case .characteristicUnavailable: do {
                return DYMOLetraTagError.characteristicUnavailable;
            }

            case .notificationFailed: do {
                return DYMOLetraTagError.notificationFailed;
            }

            case .writeFailed: do {
                return DYMOLetraTagError.writeFailed;
            }

            case .timedOut: do {
                return DYMOLetraTagError.timedOut;
            }
        }
    }
}
