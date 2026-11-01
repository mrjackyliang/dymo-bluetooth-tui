import Foundation;
import OSLog;

///
/// DYMO LetraTag Protocol.
///
/// Interprets LT-200B replies independently of Core Bluetooth callbacks.
/// Device transports can therefore remain unaware of printer status values.
///
/// - Since: 1.0.0
///
internal enum DYMOLetraTagProtocol {
    ///
    /// DYMO LetraTag Protocol - Is Reply.
    ///
    /// Recognizes the fixed reply envelope used by the verified LT-200B.
    /// The Bluetooth transport uses this predicate to ignore unrelated values.
    ///
    /// - Parameter data: Raw notification bytes.
    /// - Returns: Whether the bytes contain a LetraTag result envelope.
    ///
    /// - Since: 1.0.0
    ///
    internal static func isReply(_ data: Data) -> Bool {
        return data.count >= 3
            && data[0] == 0x1B
            && data[1] == 0x52;
    }

    ///
    /// DYMO LetraTag Protocol - Validate Reply.
    ///
    /// Maps a recognized device status into the error model exposed by the
    /// adapter. A normal return means the printer accepted the submitted job.
    ///
    /// - Parameter data: Raw LetraTag reply bytes.
    /// - Throws: A reply-envelope or printer-status error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func validateReply(_ data: Data) throws {
        guard isReply(data) else {
            throw DYMOLetraTagError.notificationFailed;
        }

        switch data[2] {
            case 0, 1, 3: do {
                return;
            }

            case 4: do {
                throw DYMOLetraTagError.printCancelled;
            }

            case 6: do {
                throw DYMOLetraTagError.lowBattery;
            }

            case 7: do {
                throw DYMOLetraTagError.noCassette;
            }

            default: do {
                throw DYMOLetraTagError.printRejected(data[2]);
            }
        }
    }
}

///
/// DYMO LetraTag Reply Sequence.
///
/// Implements the LT-200B's observed two-message result sequence separately
/// from Core Bluetooth. The first success-like reply is progress; the next
/// recognized reply is the terminal printer result.
///
/// - Since: 1.0.0
///
internal final class DYMOLetraTagReplySequence: @unchecked Sendable {
    private static let logger = Logger(
        subsystem: "io.cbnventures.ivrato",
        category: "DYMOLetraTagProtocol"
    );

    private let lock = NSLock();
    private var recognizedReplyCount: Int = 0;
    private var discardedInitialSuccessLikeReply: Bool = false;

    ///
    /// DYMO LetraTag Reply Sequence - Receive.
    ///
    /// Interprets one timestamped transport value and records only protocol
    /// status facts. Label pixels and device identity never enter diagnostics.
    ///
    /// - Parameter notification: Raw value with generic transport progress.
    /// - Returns: Whether the transport should ignore, wait, or complete.
    ///
    /// - Since: 1.0.0
    ///
    internal func receive(
        _ notification: BluetoothGATTNotificationEvent
    ) -> BluetoothGATTNotificationDisposition {
        lock.lock();
        defer {
            lock.unlock();
        }

        guard DYMOLetraTagProtocol.isReply(notification.data) else {
            return .ignore;
        }

        recognizedReplyCount += 1;
        let status = notification.data[2];
        let disposition: BluetoothGATTNotificationDisposition;

        if !discardedInitialSuccessLikeReply,
           status == 0 || status == 1 {
            discardedInitialSuccessLikeReply = true;
            disposition = .waitForMore;
        } else {
            disposition = .complete;
        }

        let dispositionName: String;
        switch disposition {
            case .ignore: do {
                dispositionName = "ignore";
            }

            case .waitForMore: do {
                dispositionName = "wait";
            }

            case .complete: do {
                dispositionName = "complete";
            }
        }

        Self.logger.notice(
            "LT-200B reply \(self.recognizedReplyCount, privacy: .public): status=\(status, privacy: .public), elapsedMilliseconds=\(notification.elapsedMilliseconds, privacy: .public), acknowledgedWrites=\(notification.acknowledgedWriteCount, privacy: .public)/\(notification.totalWriteCount, privacy: .public), transmissionCompleted=\(notification.transmissionCompleted, privacy: .public), action=\(dispositionName, privacy: .public)."
        );

        return disposition;
    }
}
