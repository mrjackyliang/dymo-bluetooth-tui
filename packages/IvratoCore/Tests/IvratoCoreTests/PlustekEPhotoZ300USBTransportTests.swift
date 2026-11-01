import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// Plustek ePhoto Z300 USB Transport Tests.
///
/// Verifies request validation without opening physical hardware.
///
/// - Since: 1.0.0
///
internal final class PlustekEPhotoZ300USBTransportTests: XCTestCase {
    ///
    /// Plustek ePhoto Z300 USB Transport Tests - Accepts Control Directions.
    ///
    /// - Since: 1.0.0
    ///
    internal func testAcceptsControlDirections() throws {
        let write = try PlustekEPhotoZ300USBControlTransfer(
            direction: .hostToDevice,
            request: 0xa0,
            value: 0x83,
            index: 0,
            payload: Data([0x01, 0x02])
        );
        let read = try PlustekEPhotoZ300USBControlTransfer(
            direction: .deviceToHost,
            request: 0xa0,
            value: 0x8a,
            index: 0,
            expectedResponseLength: 2
        );

        XCTAssertEqual(write.payload, Data([0x01, 0x02]));
        XCTAssertEqual(read.expectedResponseLength, 2);
    }

    ///
    /// Plustek ePhoto Z300 USB Transport Tests - Rejects Mixed Direction Data.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsMixedDirectionData() {
        XCTAssertThrowsError(
            try PlustekEPhotoZ300USBControlTransfer(
                direction: .deviceToHost,
                request: 0xa0,
                value: 0x8a,
                index: 0,
                payload: Data([0x01]),
                expectedResponseLength: 2
            )
        ) { error in
            XCTAssertEqual(
                error as? PlustekEPhotoZ300USBTransportError,
                .invalidControlTransfer
            );
        };
    }

    ///
    /// Plustek ePhoto Z300 USB Transport Tests - Rejects Invalid Timeout.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsInvalidTimeout() {
        XCTAssertThrowsError(
            try PlustekEPhotoZ300USBControlTransfer(
                direction: .hostToDevice,
                request: 0xa0,
                value: 0x83,
                index: 0,
                timeoutSeconds: 0
            )
        ) { error in
            XCTAssertEqual(
                error as? PlustekEPhotoZ300USBTransportError,
                .invalidTimeout
            );
        };
    }

    #if os(macOS)
    ///
    /// Plustek ePhoto Z300 USB Transport Tests - Discovers Known Identity.
    ///
    /// Keeps the real-hardware assertion opt-in so ordinary builds do not need
    /// a connected scanner. Qualification runs set the environment variable.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDiscoversKnownIdentityWhenHardwareTestingIsEnabled() async throws {
        guard ProcessInfo.processInfo.environment["IVRATO_Z300_HARDWARE_TEST"] == "1" else {
            throw XCTSkip("Set IVRATO_Z300_HARDWARE_TEST=1 with a connected Z300.");
        }

        let transport = IOUSBHostPlustekEPhotoZ300Transport();
        let devices = try await transport.discover();

        XCTAssertTrue(devices.contains { device in
            device.vendorIdentifier == 0x07b3
                && [UInt16(0x131c), UInt16(0x143d)].contains(device.productIdentifier)
        });

        let device = try XCTUnwrap(devices.first);
        let connection = try await transport.open(device);
        await connection.close();
    }
    #endif
}
