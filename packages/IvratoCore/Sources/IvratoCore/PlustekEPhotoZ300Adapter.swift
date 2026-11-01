import Foundation;

#if os(macOS)
///
/// Plustek ePhoto Z300 Adapter.
///
/// Exposes only the M21U revision and acquisition modes completed by physical
/// qualification. Other detected revisions remain hidden until independently
/// tested against their own protocol profile.
///
/// - Since: 1.0.0
///
public struct PlustekEPhotoZ300Adapter: ScanningDeviceAdapter, DeviceSessionReconcilingAdapter {
    public let identifier: String = "ivrato.plustek.ephoto-z300";
    public let discoveryRequiresUserAction: Bool = true;
    public let refreshesPairedDevicesPeriodically: Bool = true;
    public let periodicDiscoveryIntervalSeconds: Double = 1;
    public let sessionPolicy: DeviceSessionPolicy = .whileApplicationRuns;

    private static let dotsPerInch300ModeIdentifier: String = "300-dpi";
    private static let dotsPerInch600ModeIdentifier: String = "600-dpi";
    private static let supportedScanModes: [ScanMode] = [
        ScanMode(
            id: Self.dotsPerInch300ModeIdentifier,
            name: String(localized: "300 DPI", bundle: .module, comment: "Scan resolution option."),
            horizontalDotsPerInch: 300,
            verticalDotsPerInch: 300
        ),
        ScanMode(
            id: Self.dotsPerInch600ModeIdentifier,
            name: String(localized: "600 DPI", bundle: .module, comment: "Scan resolution option."),
            horizontalDotsPerInch: 600,
            verticalDotsPerInch: 600
        ),
    ];

    private let transport: any PlustekEPhotoZ300USBTransport;
    private let sessionController: PlustekEPhotoZ300SessionController;

    ///
    /// Plustek ePhoto Z300 Adapter - Constructor.
    ///
    /// Creates the native macOS USB transport used by the shipping app.
    ///
    /// - Since: 1.0.0
    ///
    public init() {
        let transport = IOUSBHostPlustekEPhotoZ300Transport();
        self.init(transport: transport);
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Transport Constructor.
    ///
    /// Lets tests supply discovery and connection behavior without USB access.
    ///
    /// - Parameter transport: Z300 USB transport.
    ///
    /// - Since: 1.0.0
    ///
    internal init(transport: any PlustekEPhotoZ300USBTransport) {
        self.transport = transport;
        self.sessionController = PlustekEPhotoZ300SessionController(
            transport: transport
        );
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Discover.
    ///
    /// Returns only physically qualified M21U scanners. The installed Plustek
    /// driver also names M11U hardware, but that revision remains unverified.
    ///
    /// - Returns: Connected, supported Z300 scanners.
    /// - Throws: A USB discovery error.
    ///
    /// - Since: 1.0.0
    ///
    public func discover() async throws -> [DeviceDescriptor] {
        return try await transport.discover().compactMap { device in
            guard device.variant == .m21u else {
                return nil;
            }

            return descriptor(for: device);
        };
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Activate.
    ///
    /// Claims and initializes the selected M21U, leaving its LED blue while
    /// Ivrato retains the ready application session.
    ///
    /// - Parameter device: Previously discovered scanner.
    /// - Throws: An identity, USB, or initialization error.
    ///
    /// - Since: 1.0.0
    ///
    public func activate(_ device: DeviceDescriptor) async throws {
        let usbDevice = try await connectedDevice(matching: device);
        try await sessionController.activate(
            on: usbDevice,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(on: connection);
            }
        );
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Deactivate.
    ///
    /// Sends the verified shutdown sequence so the scanner returns to yellow,
    /// then releases the application-owned USB interface.
    ///
    /// - Parameter device: Scanner whose retained session should close.
    /// - Throws: An identity, busy, or cleanup error.
    ///
    /// - Since: 1.0.0
    ///
    public func deactivate(_ device: DeviceDescriptor) async throws {
        guard device.adapterIdentifier == identifier else {
            throw DeviceOperationError.unknownDevice;
        }

        try await sessionController.deactivate();
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Reconcile Session.
    ///
    /// Converts generic paired/present state into the Z300's retained USB
    /// lifecycle. Absence drops stale local ownership; presence verifies the
    /// claimed interface and reinitializes the scanner after a power cycle.
    ///
    /// - Parameters:
    ///   - pairedDevice: Saved scanner identity.
    ///   - discoveredDevice: Current matching USB discovery result, or nil.
    /// - Throws: An identity, USB, or readiness error.
    ///
    /// - Since: 1.0.0
    ///
    public func reconcileSession(
        for pairedDevice: DeviceDescriptor,
        discoveredDevice: DeviceDescriptor?
    ) async throws {
        guard pairedDevice.adapterIdentifier == identifier else {
            throw DeviceOperationError.unknownDevice;
        }

        guard let discoveredDevice else {
            await sessionController.invalidateDisconnectedSession();
            return;
        }

        guard discoveredDevice.id == pairedDevice.id,
              discoveredDevice.adapterIdentifier == identifier else {
            throw DeviceOperationError.unknownDevice;
        }

        let usbDevice = try await connectedDevice(matching: discoveredDevice);
        try await sessionController.reconcile(
            on: usbDevice,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(on: connection);
            },
            livenessCheck: { connection in
                try await PlustekEPhotoZ300M21Protocol.verifyReadyConnection(
                    on: connection
                );
            }
        );
    }

    ///
    /// Plustek ePhoto Z300 Adapter - Scan.
    ///
    /// Revalidates the exact connected M21U, executes its qualified lifecycle,
    /// and encodes the uncropped registered scan as a resolution-tagged PNG.
    ///
    /// - Parameters:
    ///   - request: Selected device-declared scan mode.
    ///   - device: Previously discovered scanner.
    /// - Returns: Original registered PNG scan.
    /// - Throws: A mode, identity, USB, protocol, or encoding error.
    ///
    /// - Since: 1.0.0
    ///
    public func scan(
        _ request: ScanJobRequest,
        on device: DeviceDescriptor
    ) async throws -> ScanJobResult {
        let resolution = try resolution(for: request.modeIdentifier);
        let usbDevice = try await connectedDevice(matching: device);

        let imageData = try await sessionController.perform(
            on: usbDevice,
            initialization: { connection in
                try await PlustekEPhotoZ300M21Protocol.initialize(on: connection);
            },
            operation: { connection in
                let rawScan = try await PlustekEPhotoZ300M21Protocol.scan(
                    on: connection,
                    resolution: resolution
                );
                return try PlustekEPhotoZ300ImageEncoder.encodePNG(rawScan);
            }
        );

        return ScanJobResult(imageData: imageData, fileExtension: "png");
    }

    private func connectedDevice(
        matching device: DeviceDescriptor
    ) async throws -> PlustekEPhotoZ300USBDevice {
        guard device.adapterIdentifier == identifier else {
            throw DeviceOperationError.unknownDevice;
        }

        let usbDevices = try await transport.discover();
        guard let usbDevice = usbDevices.first(where: { usbDevice in
            usbDevice.identifier == device.id && usbDevice.variant == .m21u
        }) else {
            throw DeviceOperationError.unknownDevice;
        }

        return usbDevice;
    }

    private func descriptor(
        for device: PlustekEPhotoZ300USBDevice
    ) -> DeviceDescriptor {
        var identityFields: [DeviceIdentityField] = [
            DeviceIdentityField(
                id: "hardware-variant",
                label: String(localized: "Hardware variant", bundle: .module, comment: "Device detail label for the scanner's hardware revision."),
                value: "M21U"
            ),
            DeviceIdentityField(
                id: "usb-identifier",
                label: String(localized: "USB ID", bundle: .module, comment: "Device detail label for the USB vendor and product identifier."),
                value: String(
                    format: "%04X:%04X",
                    device.vendorIdentifier,
                    device.productIdentifier
                )
            ),
            DeviceIdentityField(
                id: "usb-location",
                label: String(localized: "USB location", bundle: .module, comment: "Device detail label for the USB port location identifier."),
                value: String(format: "0x%08X", device.locationIdentifier)
            ),
        ];

        if let serialNumber = device.serialNumber,
           !serialNumber.isEmpty {
            identityFields.append(DeviceIdentityField(
                id: "usb-serial-number",
                label: String(localized: "USB serial", bundle: .module, comment: "Device detail label for the USB serial number."),
                value: serialNumber
            ));
        }

        return DeviceDescriptor(
            id: device.identifier,
            name: "Plustek ePhoto Z300 (M21U)",
            adapterIdentifier: identifier,
            capabilities: [.scanning],
            identityFields: identityFields,
            scanModes: Self.supportedScanModes
        );
    }

    private func resolution(
        for modeIdentifier: String?
    ) throws -> PlustekEPhotoZ300ScanResolution {
        switch modeIdentifier ?? Self.dotsPerInch300ModeIdentifier {
            case Self.dotsPerInch300ModeIdentifier: do {
                return .dotsPerInch300;
            }

            case Self.dotsPerInch600ModeIdentifier: do {
                return .dotsPerInch600;
            }

            default: do {
                throw DeviceOperationError.unsupportedScanMode;
            }
        }
    }
}
#endif
