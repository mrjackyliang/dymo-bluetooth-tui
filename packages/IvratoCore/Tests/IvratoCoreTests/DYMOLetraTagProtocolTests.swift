import Foundation;
import XCTest;
@testable import IvratoCore;

///
/// DYMO LetraTag Protocol Tests.
///
/// Verifies the device-owned reply sequence without Bluetooth or physical
/// tape. These cases mirror the pinned upstream implementation's ordering.
///
/// - Since: 1.0.0
///
internal final class DYMOLetraTagProtocolTests: XCTestCase {
    ///
    /// DYMO LetraTag Protocol Tests - Waits After Initial Success Reply.
    ///
    /// The first zero or one is a progress reply, while the following valid
    /// envelope is the terminal printer result.
    ///
    /// - Since: 1.0.0
    ///
    internal func testWaitsAfterInitialSuccessLikeReply() {
        let sequence = DYMOLetraTagReplySequence();

        XCTAssertEqual(
            sequence.receive(notification(status: 1, ordinal: 1)),
            .waitForMore
        );
        XCTAssertEqual(
            sequence.receive(notification(status: 0, ordinal: 2)),
            .complete
        );
    }

    ///
    /// DYMO LetraTag Protocol Tests - Completes Immediate Failure Reply.
    ///
    /// Error results do not represent printing progress and therefore remain
    /// terminal even when they are the first recognized notification.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCompletesImmediateFailureReply() {
        let sequence = DYMOLetraTagReplySequence();

        XCTAssertEqual(
            sequence.receive(notification(status: 6, ordinal: 1)),
            .complete
        );
    }

    ///
    /// DYMO LetraTag Protocol Tests - Ignores Unrelated Notification.
    ///
    /// A foreign value does not consume the first success-like reply slot.
    /// This keeps endpoint noise outside the device result sequence.
    ///
    /// - Since: 1.0.0
    ///
    internal func testIgnoresUnrelatedNotification() {
        let sequence = DYMOLetraTagReplySequence();
        let unrelatedNotification = BluetoothGATTNotificationEvent(
            data: Data([0x00, 0x01, 0x02]),
            elapsedMilliseconds: 1,
            acknowledgedWriteCount: 1,
            totalWriteCount: 3
        );

        XCTAssertEqual(sequence.receive(unrelatedNotification), .ignore);
        XCTAssertEqual(
            sequence.receive(notification(status: 0, ordinal: 2)),
            .waitForMore
        );
    }

    ///
    /// DYMO LetraTag Protocol Tests - Notification.
    ///
    /// Creates a recognized reply with stable diagnostic timing and progress.
    /// Tests vary only the status and ordinal relevant to sequence behavior.
    ///
    /// - Parameters:
    ///   - status: Raw LT-200B result value.
    ///   - ordinal: One-based synthetic notification position.
    /// - Returns: Generic transport notification event.
    ///
    /// - Since: 1.0.0
    ///
    private func notification(
        status: UInt8,
        ordinal: Int
    ) -> BluetoothGATTNotificationEvent {
        return BluetoothGATTNotificationEvent(
            data: Data([0x1B, 0x52, status]),
            elapsedMilliseconds: UInt64(ordinal * 10),
            acknowledgedWriteCount: min(ordinal, 3),
            totalWriteCount: 3
        );
    }
}
