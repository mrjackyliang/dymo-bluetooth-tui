import Foundation;
import XCTest;
@testable import IvratoCore;

/// Verifies the PrintMaker translator without scanning or printing hardware.
///
/// - Since: 1.0.0
///
internal final class PrintMakerAdapterTests: XCTestCase {
    /// Accepts only the qualified service record and withholds print support.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDiscoversQualifiedFamilyWithoutClaimingPrinting() async throws {
        let acceptedIdentifier = try XCTUnwrap(
            UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")
        );
        let rejectedIdentifier = try XCTUnwrap(
            UUID(uuidString: "11111111-2222-3333-4444-555555555555")
        );
        let serviceIdentifier =
            "6822D239-7B61-4718-BDC1-189221946209";
        let discoveryTransport = PrintMakerAdapterDiscoveryTransport(
            advertisements: [
                BluetoothGATTAdvertisement(
                    identifier: acceptedIdentifier,
                    localName: "PrintMaker",
                    serviceIdentifiers: [serviceIdentifier],
                    serviceData: [
                        serviceIdentifier.lowercased(): Data([
                            0xE8, 0x4D, 0x06, 0x00, 0x01, 0x00,
                        ]),
                    ]
                ),
                BluetoothGATTAdvertisement(
                    identifier: rejectedIdentifier,
                    localName: "PrintMaker",
                    serviceIdentifiers: [serviceIdentifier],
                    serviceData: [
                        serviceIdentifier: Data([
                            0xE9, 0x4D, 0x06, 0x00, 0x01, 0x00,
                        ]),
                    ]
                ),
            ]
        );
        let adapter = makeAdapter(discoveryTransport: discoveryTransport);

        let devices = try await adapter.discover();
        let discoveryDuration = await discoveryTransport.recordedDuration();

        XCTAssertEqual(devices.count, 1);
        XCTAssertEqual(devices.first?.id, acceptedIdentifier.uuidString);
        XCTAssertEqual(devices.first?.name, "We R Memory Keepers PrintMaker");
        XCTAssertEqual(
            devices.first?.adapterIdentifier,
            PrintMakerAdapter.adapterIdentifier
        );
        XCTAssertEqual(devices.first?.capabilities, []);
        XCTAssertEqual(devices.first?.printAreas, []);
        XCTAssertEqual(devices.first?.identityFields.map(\.value), ["19944", "1"]);
        XCTAssertEqual(discoveryDuration, 4);
    }

    /// Keeps native connection mechanics below the adapter boundary.
    ///
    /// - Since: 1.0.0
    ///
    internal func testActivatesAndDeactivatesRetainedSession() async throws {
        let deviceIdentifier = try XCTUnwrap(
            UUID(uuidString: "ABABABAB-CDCD-EFEF-0101-232323232323")
        );
        let retainedTransport = PrintMakerAdapterRetainedTransport();
        let adapter = makeAdapter(retainedTransport: retainedTransport);
        let device = makeDevice(identifier: deviceIdentifier);

        try await adapter.activate(device);
        let snapshot = await adapter.currentSessionSnapshot();
        XCTAssertEqual(snapshot?.deviceIdentifier, deviceIdentifier);
        XCTAssertEqual(snapshot?.identity.superModel, 19_944);
        XCTAssertEqual(snapshot?.status.supplyLevel, 100);

        try await adapter.deactivate(device);
        let disconnectCount = await retainedTransport.disconnectCount();
        XCTAssertEqual(disconnectCount, 1);
    }

    /// Rejects a descriptor owned by another adapter before native work.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsForeignDevice() async throws {
        let retainedTransport = PrintMakerAdapterRetainedTransport();
        let adapter = makeAdapter(retainedTransport: retainedTransport);
        let foreignDevice = DeviceDescriptor(
            id: UUID().uuidString,
            name: "Foreign printer",
            adapterIdentifier: "ivrato.foreign",
            capabilities: []
        );

        do {
            try await adapter.activate(foreignDevice);
            XCTFail("The PrintMaker adapter accepted a foreign descriptor.");
        } catch DeviceOperationError.unknownDevice {
            // Ownership validation stopped the request before Bluetooth I/O.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }

        let connectionCount = await retainedTransport.connectionCount();
        XCTAssertEqual(connectionCount, 0);
    }

    #if !canImport(IvratoEngine)
    /// Refuses hardware qualification from an ordinary engine-free build.
    ///
    /// - Since: 1.0.0
    ///
    internal func testQualificationRequiresExplicitEngineBuild() async {
        do {
            _ = try await PrintMakerAllocationDropQualifier().run();
            XCTFail("An ordinary build unexpectedly attempted hardware qualification.");
        } catch PrintMakerAllocationDropError.engineUnavailable {
            // Only the explicit signed qualification build can reach hardware.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }
    #endif

    /// Creates an adapter with deterministic native boundaries.
    ///
    /// - Since: 1.0.0
    ///
    private func makeAdapter(
        discoveryTransport: any BluetoothGATTTransporting =
            PrintMakerAdapterDiscoveryTransport(advertisements: []),
        retainedTransport: any BluetoothGATTRetainedSessionTransporting =
            PrintMakerAdapterRetainedTransport()
    ) -> PrintMakerAdapter {
        return PrintMakerAdapter(
            engine: makeSyntheticPrintMakerProtocolEngineForTests(),
            discoveryTransport: discoveryTransport,
            retainedTransport: retainedTransport
        );
    }

    /// Creates a descriptor equivalent to the adapter's discovery output.
    ///
    /// - Since: 1.0.0
    ///
    private func makeDevice(identifier: UUID) -> DeviceDescriptor {
        return DeviceDescriptor(
            id: identifier.uuidString,
            name: "We R Memory Keepers PrintMaker",
            adapterIdentifier: PrintMakerAdapter.adapterIdentifier,
            capabilities: []
        );
    }
}

/// Applies the adapter's discovery predicate to controlled advertisements.
///
/// - Since: 1.0.0
///
private actor PrintMakerAdapterDiscoveryTransport: BluetoothGATTTransporting {
    private let advertisements: [BluetoothGATTAdvertisement];
    private var durationSeconds: Double?;

    fileprivate init(advertisements: [BluetoothGATTAdvertisement]) {
        self.advertisements = advertisements;
    }

    fileprivate func discover(
        durationSeconds: Double,
        matching: @escaping @Sendable (BluetoothGATTAdvertisement) -> Bool
    ) async throws -> [BluetoothGATTAdvertisement] {
        self.durationSeconds = durationSeconds;
        return advertisements.filter(matching);
    }

    fileprivate func exchange(_ request: BluetoothGATTExchangeRequest) async throws -> Data {
        throw BluetoothGATTTransportError.operationBusy;
    }

    fileprivate func recordedDuration() -> Double? {
        return durationSeconds;
    }
}

/// Replays the read-only responses observed from the user's PrintMaker.
///
/// - Since: 1.0.0
///
private actor PrintMakerAdapterRetainedTransport: BluetoothGATTRetainedSessionTransporting {
    private var connections: Int = 0;
    private var disconnects: Int = 0;

    fileprivate func connect(
        _ request: BluetoothGATTRetainedSessionRequest
    ) async throws -> Int {
        connections += 1;
        return 512;
    }

    fileprivate func exchange(
        _ request: BluetoothGATTRetainedExchangeRequest
    ) async throws -> Data {
        let message = try reassemble(request.writes);
        let response: Data;

        switch message.first {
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
                response = Self.connectedStatusResponse();
            }

            default: do {
                throw BluetoothGATTTransportError.notificationFailed;
            }
        }

        switch try request.handleNotification(Data([0x81]) + response) {
            case .complete(let decoded): return decoded;
            case .ignore, .waitForMore, .acknowledge:
                throw BluetoothGATTTransportError.notificationFailed;
        }
    }

    fileprivate func disconnect() async {
        disconnects += 1;
    }

    fileprivate func connectionCount() -> Int {
        return connections;
    }

    fileprivate func disconnectCount() -> Int {
        return disconnects;
    }

    private func reassemble(_ packets: [Data]) throws -> Data {
        var message = Data();
        for packet in packets {
            guard !packet.isEmpty else {
                throw BluetoothGATTTransportError.writeFailed;
            }

            message.append(packet.dropFirst());
        }
        return message;
    }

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

    private static func connectedStatusResponse() -> Data {
        return Data([
            0x09,
            0x01, 0x01, 0x00, 0x00, 0x00,
            0x02, 0x01,
            0x03, 0x24,
            0x04, 0x00,
            0x05, 0x00, 0x00,
            0x06, 0x01,
            0x0A, 0xFF,
            0x0B, 0x64,
        ]);
    }
}
