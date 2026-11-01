#if os(macOS)
import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// Plustek ePhoto Z300 Adapter Tests.
///
/// Verifies the production discovery boundary without opening USB hardware.
///
/// - Since: 1.0.0
///
internal final class PlustekEPhotoZ300AdapterTests: XCTestCase {
    ///
    /// Plustek ePhoto Z300 Adapter Tests - Exposes Qualified M21U.
    ///
    /// The adapter must hide M11U, publish both tested resolutions, and avoid
    /// claiming calibration before its persistent path is qualified.
    ///
    /// - Since: 1.0.0
    ///
    internal func testExposesOnlyQualifiedM21U() async throws {
        let adapter = PlustekEPhotoZ300Adapter(
            transport: DiscoveryOnlyZ300Transport(devices: [Self.m11u, Self.m21u])
        );

        let devices = try await adapter.discover();
        let device = try XCTUnwrap(devices.first);

        XCTAssertEqual(devices.count, 1);
        XCTAssertEqual(device.id, Self.m21u.identifier);
        XCTAssertEqual(device.name, "Plustek ePhoto Z300 (M21U)");
        XCTAssertEqual(device.adapterIdentifier, adapter.identifier);
        XCTAssertEqual(device.capabilities, [.scanning]);
        XCTAssertFalse(device.capabilities.contains(.calibration));
        XCTAssertEqual(device.scanModes.map(\.id), ["300-dpi", "600-dpi"]);
        XCTAssertEqual(
            device.scanModes.map(\.horizontalDotsPerInch),
            [300, 600]
        );
        XCTAssertEqual(
            device.scanModes.map(\.verticalDotsPerInch),
            [300, 600]
        );
        XCTAssertEqual(
            device.identityFields.first(where: { $0.id == "hardware-variant" })?.value,
            "M21U"
        );
        XCTAssertEqual(
            device.identityFields.first(where: { $0.id == "usb-identifier" })?.value,
            "07B3:143D"
        );
        XCTAssertEqual(
            device.identityFields.first(where: { $0.id == "usb-location" })?.value,
            "0x20211000"
        );
        XCTAssertEqual(
            device.identityFields.first(where: { $0.id == "usb-serial-number" })?.value,
            "1"
        );
    }

    ///
    /// Plustek ePhoto Z300 Adapter Tests - Rejects Undeclared Mode.
    ///
    /// Invalid mode identifiers must stop before any USB connection opens.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsUndeclaredScanMode() async throws {
        let adapter = PlustekEPhotoZ300Adapter(
            transport: DiscoveryOnlyZ300Transport(devices: [Self.m21u])
        );
        let devices = try await adapter.discover();
        let device = try XCTUnwrap(devices.first);

        do {
            _ = try await adapter.scan(
                ScanJobRequest(modeIdentifier: "1200-dpi"),
                on: device
            );
            XCTFail("The adapter unexpectedly accepted an undeclared mode.");
        } catch DeviceOperationError.unsupportedScanMode {
            // The invalid choice was rejected before transport ownership.
        } catch {
            XCTFail("Unexpected error: \(error)");
        }
    }

    private static let m11u = PlustekEPhotoZ300USBDevice(
        identifier: "07B3:131C:20210000",
        name: "Plustek ePhoto Z300",
        variant: .m11u,
        vendorIdentifier: 0x07b3,
        productIdentifier: 0x131c,
        locationIdentifier: 0x2021_0000,
        serialNumber: nil
    );

    private static let m21u = PlustekEPhotoZ300USBDevice(
        identifier: "07B3:143D:20211000",
        name: "Plustek ePhoto Z300",
        variant: .m21u,
        vendorIdentifier: 0x07b3,
        productIdentifier: 0x143d,
        locationIdentifier: 0x2021_1000,
        serialNumber: "1"
    );
}

///
/// Discovery Only Z300 Transport.
///
/// Returns fixed USB identities and rejects any unexpected attempt to open.
///
/// - Since: 1.0.0
///
private struct DiscoveryOnlyZ300Transport: PlustekEPhotoZ300USBTransport {
    fileprivate let devices: [PlustekEPhotoZ300USBDevice];

    ///
    /// Discovery Only Z300 Transport - Discover.
    ///
    /// - Returns: Fixed USB identities.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func discover() async throws -> [PlustekEPhotoZ300USBDevice] {
        return devices;
    }

    ///
    /// Discovery Only Z300 Transport - Open.
    ///
    /// - Parameter device: Device that should remain unopened in these tests.
    /// - Throws: An unconditional device-unavailable error.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func open(
        _ device: PlustekEPhotoZ300USBDevice
    ) async throws -> any PlustekEPhotoZ300USBConnection {
        throw PlustekEPhotoZ300USBTransportError.deviceUnavailable;
    }
}
#endif
