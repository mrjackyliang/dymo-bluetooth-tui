import Foundation;
import SwiftUI;

///
/// Ivrato App.
///
/// - Since: 1.0.0
///
@main
internal struct IvratoApp: App {
    /// Qualification mode supplied by the signed launcher.
    ///
    /// The argument survives macOS's debug-app handoff while the environment
    /// value remains compatible with earlier direct qualification launches.
    ///
    /// - Since: 1.0.0
    ///
    private static let printMakerProbeMode: String? = {
        if let environmentMode = ProcessInfo.processInfo.environment[
            "IVRATO_PRINTMAKER_HARDWARE_PROBE"
        ] {
            return environmentMode;
        }

        let prefix = "--ivrato-printmaker-hardware-probe=";
        if let argument = ProcessInfo.processInfo.arguments.first(where: {
            argument in argument.hasPrefix(prefix)
        }) {
            return String(argument.dropFirst(prefix.count));
        }

        guard let bundleMode = Bundle.main.object(
            forInfoDictionaryKey: "IvratoPrintMakerQualificationMode"
        ) as? String,
              !bundleMode.isEmpty,
              !bundleMode.hasPrefix("$(") else {
            return nil;
        }

        return bundleMode;
    }();

    @StateObject private var model = AppModel();
    #if os(macOS)
    @NSApplicationDelegateAdaptor(IvratoApplicationDelegate.self)
    private var applicationDelegate;
    #endif

    internal var body: some Scene {
        WindowGroup {
            #if os(macOS)
            if let printMakerProbeMode = Self.printMakerProbeMode {
                PrintMakerQualificationProbeView(mode: printMakerProbeMode);
            } else {
                RootView(model: model)
                    .onAppear {
                        applicationDelegate.model = model;
                    };
            }
            #else
            RootView(model: model)
            #endif
        }
    }
}
