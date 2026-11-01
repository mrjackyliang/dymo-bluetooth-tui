#if os(macOS)
import AppKit;

///
/// Ivrato Application Delegate.
///
/// Gives managed hardware sessions time to perform their adapter-defined
/// shutdown before macOS terminates the process.
///
/// - Since: 1.0.0
///
@MainActor
internal final class IvratoApplicationDelegate: NSObject, NSApplicationDelegate {
    internal weak var model: AppModel?;

    private var terminationReplyPending: Bool = false;

    ///
    /// Ivrato Application Delegate - Application Should Terminate.
    ///
    /// - Parameter sender: Sender.
    /// - Returns: A delayed reply while device sessions close.
    ///
    /// - Since: 1.0.0
    ///
    internal func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {
        guard let model else {
            return .terminateNow;
        }

        guard !terminationReplyPending else {
            return .terminateLater;
        }

        terminationReplyPending = true;
        Task { @MainActor in
            await model.shutdown();
            terminationReplyPending = false;
            sender.reply(toApplicationShouldTerminate: true);
        }

        return .terminateLater;
    }
}
#endif
