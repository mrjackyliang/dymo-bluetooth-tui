import Foundation;
#if canImport(UIKit)
import UIKit;
#endif

///
/// App Icon Theme.
///
/// - Since: 1.0.0
///
internal enum AppIconTheme: String, CaseIterable, Identifiable {
    ///
    /// App Icon Theme - Default.
    ///
    /// - Since: 1.0.0
    ///
    case `default` = "Default";

    ///
    /// App Icon Theme - Cyan.
    ///
    /// - Since: 1.0.0
    ///
    case cyan = "Cyan";

    ///
    /// App Icon Theme - Magenta.
    ///
    /// - Since: 1.0.0
    ///
    case magenta = "Magenta";

    ///
    /// App Icon Theme - Yellow.
    ///
    /// - Since: 1.0.0
    ///
    case yellow = "Yellow";

    ///
    /// App Icon Theme - Key.
    ///
    /// - Since: 1.0.0
    ///
    case key = "Key";

    ///
    /// App Icon Theme - Blueprint.
    ///
    /// - Since: 1.0.0
    ///
    case blueprint = "Blueprint";

    ///
    /// App Icon Theme - Riso.
    ///
    /// - Since: 1.0.0
    ///
    case riso = "Riso";

    ///
    /// App Icon Theme - Newsprint.
    ///
    /// - Since: 1.0.0
    ///
    case newsprint = "Newsprint";

    ///
    /// App Icon Theme - Toner.
    ///
    /// - Since: 1.0.0
    ///
    case toner = "Toner";

    ///
    /// App Icon Theme - Kraft.
    ///
    /// - Since: 1.0.0
    ///
    case kraft = "Kraft";

    ///
    /// App Icon Theme - ID.
    ///
    /// - Since: 1.0.0
    ///
    internal var id: String { rawValue; }

    ///
    /// App Icon Theme - Title.
    ///
    /// Names each icon choice in the user's language. The raw value stays the
    /// stable identity used by accessibility identifiers and icon matching.
    ///
    /// - Since: 1.0.0
    ///
    internal var title: String {
        switch self {
            case .default: do {
                return String(localized: "Default", comment: "App icon choice: the standard Ivrato icon.");
            }

            case .cyan: do {
                return String(localized: "Cyan", comment: "App icon choice named after the cyan printing ink.");
            }

            case .magenta: do {
                return String(localized: "Magenta", comment: "App icon choice named after the magenta printing ink.");
            }

            case .yellow: do {
                return String(localized: "Yellow", comment: "App icon choice named after the yellow printing ink.");
            }

            case .key: do {
                return String(localized: "Key", comment: "App icon choice named after the key (black) ink in CMYK printing.");
            }

            case .blueprint: do {
                return String(localized: "Blueprint", comment: "App icon choice styled like a technical blueprint.");
            }

            case .riso: do {
                return String(localized: "Riso", comment: "App icon choice styled like Risograph printing.");
            }

            case .newsprint: do {
                return String(localized: "Newsprint", comment: "App icon choice styled like newspaper paper.");
            }

            case .toner: do {
                return String(localized: "Toner", comment: "App icon choice named after laser printer toner.");
            }

            case .kraft: do {
                return String(localized: "Kraft", comment: "App icon choice styled like brown kraft paper.");
            }
        }
    }

    ///
    /// App Icon Theme - Alternate icon name.
    ///
    /// - Returns: Alternate icon name.
    ///
    /// - Since: 1.0.0
    ///
    internal var alternateIconName: String? {
        switch self {
        case .default:
            return nil;
        case .cyan:
            return "AppIconCyan";
        case .magenta:
            return "AppIconMagenta";
        case .yellow:
            return "AppIconYellow";
        case .key:
            return "AppIconKey";
        case .blueprint:
            return "AppIconBlueprint";
        case .riso:
            return "AppIconRiso";
        case .newsprint:
            return "AppIconNewsprint";
        case .toner:
            return "AppIconToner";
        case .kraft:
            return "AppIconKraft";
        }
    }

    ///
    /// App Icon Theme - Is available.
    ///
    /// Reads the alternate icons the asset catalog compiler listed in the
    /// app's "Info.plist".
    ///
    /// - Since: 1.0.0
    ///
    internal var isAvailable: Bool {
        #if os(iOS)
        guard let name = alternateIconName else {
            return true;
        }

        guard let icons = Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any] else {
            return false;
        }

        guard let alternates = icons["CFBundleAlternateIcons"] as? [String: Any] else {
            return false;
        }

        return alternates[name] != nil;
        #else
        return self == .default;
        #endif
    }

    ///
    /// App Icon Theme - Current theme.
    ///
    /// - Returns: Current theme.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    internal static var current: AppIconTheme {
        #if os(iOS)
        guard let name = UIApplication.shared.alternateIconName else {
            return .default;
        }

        return Self.allCases.first { theme in theme.alternateIconName == name } ?? .default;
        #else
        return .default;
        #endif
    }

    #if os(iOS)
    ///
    /// App Icon Theme - Apply.
    ///
    /// Applies this theme through iOS's alternate-icon API.
    ///
    /// - Parameter completion: Completion receiving the system icon-change error.
    ///
    /// - Since: 1.0.0
    ///
    @MainActor
    internal func apply(completion: @escaping @MainActor @Sendable (Error?) -> Void = { _ in }) {
        guard isAvailable else {
            completion(nil);

            return;
        }

        guard Self.current != self else {
            completion(nil);

            return;
        }

        let iconName = alternateIconName;

        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(iconName);

                completion(nil);
            } catch {
                completion(error);
            }
        };
    }
    #endif
}
