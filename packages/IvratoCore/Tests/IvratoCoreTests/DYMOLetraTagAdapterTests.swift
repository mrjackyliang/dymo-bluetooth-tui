import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// DYMO LetraTag Adapter Tests.
///
/// Verifies the device-family translation boundary with a fake transport so
/// discovery and protocol behavior do not require Bluetooth or consume tape.
///
/// - Since: 1.0.0
///
internal final class DYMOLetraTagAdapterTests: XCTestCase {
    ///
    /// DYMO LetraTag Adapter Tests - Translates Advertisements.
    ///
    /// Model identification belongs to the adapter, while the transport only
    /// returns value objects accepted by the adapter-provided predicate.
    ///
    /// - Since: 1.0.0
    ///
    internal func testTranslatesAdvertisementsIntoDeviceDescriptors() async throws {
        let namedIdentifier = try XCTUnwrap(
            UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")
        );
        let serviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")
        );
        let unrelatedIdentifier = try XCTUnwrap(
            UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")
        );
        let transport = StubBluetoothGATTTransport(
            advertisements: [
                BluetoothGATTAdvertisement(
                    identifier: namedIdentifier,
                    localName: "Letratag DC0675EB1302",
                    serviceIdentifiers: []
                ),
                BluetoothGATTAdvertisement(
                    identifier: serviceIdentifier,
                    localName: "Nearby printer",
                    serviceIdentifiers: ["BE3DD650-2B3D-42F1-99C1-F0F749DD0678"]
                ),
                BluetoothGATTAdvertisement(
                    identifier: unrelatedIdentifier,
                    localName: "Wireless headphones",
                    serviceIdentifiers: []
                ),
            ],
            replyData: Data([0x1B, 0x52, 0x03])
        );
        let adapter = DYMOLetraTagAdapter(transport: transport);

        let devices = try await adapter.discover();
        let discoveryDurationSeconds = await transport.discoveryDurationSeconds();

        XCTAssertEqual(devices.count, 2);
        XCTAssertEqual(devices.map { device in device.id }, [
            namedIdentifier.uuidString,
            serviceIdentifier.uuidString,
        ]);
        XCTAssertEqual(devices[0].name, "DYMO LetraTag 200B");
        XCTAssertEqual(devices[0].capabilities, [.printing]);
        XCTAssertEqual(devices[0].printAreas, [DYMOLetraTagProfile.printArea]);
        XCTAssertEqual(devices[0].identityFields.first?.value, "DC:06:75:EB:13:02");
        XCTAssertTrue(devices[1].identityFields.isEmpty);
        XCTAssertEqual(discoveryDurationSeconds, 4);
    }

    ///
    /// DYMO LetraTag Adapter Tests - Sends Protocol Through Transport.
    ///
    /// The adapter supplies device endpoints and deterministic packets while
    /// the transport remains responsible only for the native byte exchange.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSendsProtocolThroughTransport() async throws {
        let deviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")
        );
        let transport = StubBluetoothGATTTransport(
            advertisements: [],
            replyData: Data([0x1B, 0x52, 0x03])
        );
        let adapter = DYMOLetraTagAdapter(transport: transport);
        let request = try makePrintRequest();
        let device = makeDevice(identifier: deviceIdentifier);

        try await adapter.print(request, on: device);

        let recordedExchange = await transport.exchangeRecord();
        let exchangeRecord = try XCTUnwrap(recordedExchange);
        XCTAssertEqual(exchangeRecord.deviceIdentifier, deviceIdentifier);
        XCTAssertEqual(
            exchangeRecord.serviceIdentifier,
            "BE3DD650-2B3D-42F1-99C1-F0F749DD0678"
        );
        XCTAssertEqual(
            exchangeRecord.writeCharacteristicIdentifier,
            "BE3DD651-2B3D-42F1-99C1-F0F749DD0678"
        );
        XCTAssertEqual(
            exchangeRecord.notificationCharacteristicIdentifier,
            "BE3DD652-2B3D-42F1-99C1-F0F749DD0678"
        );
        XCTAssertEqual(exchangeRecord.timeoutSeconds, 30);
        XCTAssertEqual(exchangeRecord.writeLengths, [9, 501, 327]);
    }

    ///
    /// DYMO LetraTag Adapter Tests - Sends Maximum Verified Width.
    ///
    /// Locks the adapter-to-transport handoff at the physical 319-column
    /// boundary without connecting to Bluetooth or consuming tape.
    ///
    /// - Since: 1.0.0
    ///
    internal func testSendsMaximumVerifiedWidthThroughTransport() async throws {
        let deviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "ABABABAB-ABAB-ABAB-ABAB-ABABABABABAB")
        );
        let transport = StubBluetoothGATTTransport(
            advertisements: [],
            replyData: Data([0x1B, 0x52, 0x03])
        );
        let adapter = DYMOLetraTagAdapter(transport: transport);
        let request = try makePrintRequest(
            widthMillimeters: DYMOLetraTagProfile.maximumPrintableWidthMillimeters
        );

        try await adapter.print(request, on: makeDevice(identifier: deviceIdentifier));

        let recordedExchange = await transport.exchangeRecord();
        let exchangeRecord = try XCTUnwrap(recordedExchange);
        XCTAssertEqual(exchangeRecord.writeLengths, [9, 501, 501, 501, 501, 501, 79]);
    }

    ///
    /// DYMO LetraTag Adapter Tests - Rejects Non-Pixel-Aligned Width.
    ///
    /// A physical value inside the broad range is still invalid unless it maps
    /// to a whole logical column chosen by Ivrato's resolver.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsNonPixelAlignedWidth() async throws {
        let deviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "CDCDCDCD-CDCD-CDCD-CDCD-CDCDCDCDCDCD")
        );
        let transport = StubBluetoothGATTTransport(
            advertisements: [],
            replyData: Data([0x1B, 0x52, 0x03])
        );
        let adapter = DYMOLetraTagAdapter(transport: transport);
        let request = try makePrintRequest(widthMillimeters: 20);

        do {
            _ = try await adapter.preparePrint(
                request,
                on: makeDevice(identifier: deviceIdentifier)
            );
            XCTFail("The adapter accepted a width between logical columns.");
        } catch DYMOLetraTagError.invalidDimensions {
            // The adapter retained ownership of discrete device geometry.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }

    ///
    /// DYMO LetraTag Adapter Tests - Interprets Printer Reply.
    ///
    /// Raw device status remains in the protocol layer and reaches callers as
    /// the stable LetraTag error rather than a transport-specific failure.
    ///
    /// - Since: 1.0.0
    ///
    internal func testInterpretsPrinterReplyOutsideTransport() async throws {
        let deviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "EEEEEEEE-EEEE-EEEE-EEEE-EEEEEEEEEEEE")
        );
        let transport = StubBluetoothGATTTransport(
            advertisements: [],
            replyData: Data([0x1B, 0x52, 0x06])
        );
        let adapter = DYMOLetraTagAdapter(transport: transport);
        let request = try makePrintRequest();
        let device = makeDevice(identifier: deviceIdentifier);

        do {
            try await adapter.print(request, on: device);
            XCTFail("The adapter accepted a low-battery reply.");
        } catch DYMOLetraTagError.lowBattery {
            // The protocol layer translated the raw status as expected.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }

    ///
    /// DYMO LetraTag Adapter Tests - Make Print Request.
    ///
    /// Produces one exact-profile image used to exercise the adapter boundary.
    /// The helper performs no Bluetooth work and never reaches physical tape.
    ///
    /// - Returns: Valid rendered LT-200B print request.
    /// - Throws: A deterministic rasterization error.
    ///
    /// - Since: 1.0.0
    ///
    private func makePrintRequest(
        widthMillimeters: Double = DYMOLetraTagProfile.printableWidthMillimeters
    ) throws -> PrintJobRequest {
        let project = DesignProject(
            title: "Adapter boundary",
            canvasWidthMillimeters: widthMillimeters,
            canvasHeightMillimeters: DYMOLetraTagProfile.printableHeightMillimeters,
            backgroundColor: DesignColor(red: 0, green: 0, blue: 0)
        );
        let sourceData = try DesignRasterizer.render(
            project: project,
            imageData: nil,
            pixelsPerMillimeter: DYMOLetraTagProfile.logicalDotsPerInch / 25.4
        );

        return PrintJobRequest(
            title: project.title,
            imageData: sourceData,
            fileExtension: "png",
            designCategory: .label,
            canvasWidthMillimeters: project.canvasWidthMillimeters,
            canvasHeightMillimeters: project.canvasHeightMillimeters
        );
    }

    ///
    /// DYMO LetraTag Adapter Tests - Make Device.
    ///
    /// Creates a discovered-device equivalent owned by the real DYMO adapter.
    /// This keeps request validation active while replacing only native I/O.
    ///
    /// - Parameter identifier: Stable fake Core Bluetooth identifier.
    /// - Returns: Printable LT-200B descriptor.
    ///
    /// - Since: 1.0.0
    ///
    private func makeDevice(identifier: UUID) -> DeviceDescriptor {
        return DeviceDescriptor(
            id: identifier.uuidString,
            name: "DYMO LetraTag 200B",
            adapterIdentifier: DYMOLetraTagProfile.adapterIdentifier,
            capabilities: [.printing],
            printAreas: [DYMOLetraTagProfile.printArea]
        );
    }
}

///
/// Stub Bluetooth GATT Exchange Record.
///
/// Captures the adapter-supplied transaction facts and generated write sizes
/// without retaining executable closures inside test assertions.
///
/// - Since: 1.0.0
///
private struct StubBluetoothGATTExchangeRecord: Sendable {
    fileprivate let deviceIdentifier: UUID;
    fileprivate let serviceIdentifier: String;
    fileprivate let writeCharacteristicIdentifier: String;
    fileprivate let notificationCharacteristicIdentifier: String;
    fileprivate let timeoutSeconds: Double;
    fileprivate let writeLengths: [Int];
}

///
/// Stub Bluetooth GATT Transport.
///
/// Applies adapter predicates and packet closures like the native transport
/// while recording transactions and returning a controlled raw notification.
///
/// - Since: 1.0.0
///
private actor StubBluetoothGATTTransport: BluetoothGATTTransporting {
    private let advertisements: [BluetoothGATTAdvertisement];
    private let replyData: Data;
    private var recordedDiscoveryDurationSeconds: Double?;
    private var recordedExchange: StubBluetoothGATTExchangeRecord?;

    ///
    /// Stub Bluetooth GATT Transport - Constructor.
    ///
    /// Supplies deterministic advertisements and a raw device reply to adapter
    /// tests without creating Core Bluetooth objects.
    ///
    /// - Parameters:
    ///   - advertisements: Candidate advertisement values.
    ///   - replyData: Raw notification returned after writes.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate init(
        advertisements: [BluetoothGATTAdvertisement],
        replyData: Data
    ) {
        self.advertisements = advertisements;
        self.replyData = replyData;
    }

    ///
    /// Stub Bluetooth GATT Transport - Discover.
    ///
    /// Applies the real adapter predicate to controlled advertisement values.
    /// This verifies model identification without scanning nearby devices.
    ///
    /// - Parameters:
    ///   - durationSeconds: Requested discovery duration.
    ///   - matching: Device-owned advertisement predicate.
    /// - Returns: Matching controlled advertisements.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func discover(
        durationSeconds: Double,
        matching: @escaping @Sendable (BluetoothGATTAdvertisement) -> Bool
    ) async throws -> [BluetoothGATTAdvertisement] {
        recordedDiscoveryDurationSeconds = durationSeconds;

        return advertisements.filter { advertisement in
            matching(advertisement);
        };
    }

    ///
    /// Stub Bluetooth GATT Transport - Exchange.
    ///
    /// Builds packets against the observed 512-byte test limit and records the
    /// device-neutral transaction before returning a controlled reply.
    ///
    /// - Parameter request: Adapter-supplied exchange request.
    /// - Returns: Controlled raw notification data.
    /// - Throws: A packet-construction or notification-recognition failure.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func exchange(_ request: BluetoothGATTExchangeRequest) async throws -> Data {
        let writes = try request.makeWrites(512);

        let notification = BluetoothGATTNotificationEvent(
            data: replyData,
            elapsedMilliseconds: 1,
            acknowledgedWriteCount: writes.count,
            totalWriteCount: writes.count
        );

        guard request.handleNotification(notification) == .complete else {
            throw BluetoothGATTTransportError.notificationFailed;
        }

        recordedExchange = StubBluetoothGATTExchangeRecord(
            deviceIdentifier: request.deviceIdentifier,
            serviceIdentifier: request.serviceIdentifier,
            writeCharacteristicIdentifier: request.writeCharacteristicIdentifier,
            notificationCharacteristicIdentifier: request.notificationCharacteristicIdentifier,
            timeoutSeconds: request.timeoutSeconds,
            writeLengths: writes.map { writeData in writeData.count }
        );

        return replyData;
    }

    ///
    /// Stub Bluetooth GATT Transport - Discovery Duration Seconds.
    ///
    /// Returns the duration supplied by the adapter's most recent discovery.
    /// Tests use it to lock the existing presence-scan cadence.
    ///
    /// - Returns: Most recently requested duration.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func discoveryDurationSeconds() -> Double? {
        return recordedDiscoveryDurationSeconds;
    }

    ///
    /// Stub Bluetooth GATT Transport - Exchange Record.
    ///
    /// Returns the last completed fake transaction for adapter assertions.
    /// Executable packet and notification closures are intentionally omitted.
    ///
    /// - Returns: Most recent exchange record.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func exchangeRecord() -> StubBluetoothGATTExchangeRecord? {
        return recordedExchange;
    }
}
