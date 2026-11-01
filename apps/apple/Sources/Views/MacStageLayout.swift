#if os(macOS)
import SwiftUI;

///
/// Mac Stage Layout.
///
/// Gives desktop previews a broad stage and keeps controls in an inspector.
/// Print, scan, device, and library details share this spatial pattern.
///
/// - Since: 1.0.0
///
internal struct MacStageLayout<Stage: View, Inspector: View>: View {
    private let stage: Stage;
    private let inspector: Inspector;
    private let stageBackground: Color;

    ///
    /// Mac Stage Layout - Constructor.
    ///
    /// Accepts independent preview and control regions from a detail screen.
    /// Each screen keeps its own actions and asynchronous state.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        stageBackground: Color = Color(nsColor: .underPageBackgroundColor),
        @ViewBuilder stage: () -> Stage,
        @ViewBuilder inspector: () -> Inspector
    ) {
        self.stage = stage();
        self.inspector = inspector();
        self.stageBackground = stageBackground;
    }

    ///
    /// Mac Stage Layout - Body.
    ///
    /// Centers the preview and top-aligns a fixed-width control panel.
    /// The workspace sidebar stays visible outside this detail view.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        HStack(spacing: 0) {
            stage
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(28)
                .background(stageBackground);

            Divider();

            inspector
                .frame(width: 350)
                .frame(maxHeight: .infinity, alignment: .top);
        }
    }
}

///
/// Mac Detail Inspector.
///
/// Gives device and Library details a scrollable, readable action column.
/// These screens share spacing while retaining their own native controls.
///
/// - Since: 1.0.0
///
internal struct MacDetailInspector<Content: View>: View {
    internal let title: LocalizedStringKey;
    internal let subtitle: LocalizedStringKey;
    private let content: Content;

    ///
    /// Mac Detail Inspector - Constructor.
    ///
    /// Takes screen-specific actions and facts as a view builder.
    /// The inspector remains usable at the minimum Mac window height.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title;
        self.subtitle = subtitle;
        self.content = content();
    }

    ///
    /// Mac Detail Inspector - Body.
    ///
    /// Anchors the heading above compact sections and scrolls long content.
    /// The surrounding stage continues to fill the rest of the window.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.title3.bold());
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary);
                }

                content;
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22);
        }
        .background(Color(nsColor: .windowBackgroundColor));
    }
}

///
/// Mac Detail Section.
///
/// Groups a small set of related detail controls or metadata rows.
/// Each card has a stable visual boundary without using an iOS-style form.
///
/// - Since: 1.0.0
///
internal struct MacDetailSection<Content: View>: View {
    internal let title: LocalizedStringKey;
    private let content: Content;

    ///
    /// Mac Detail Section - Constructor.
    ///
    /// Accepts the section's content without changing its control behavior.
    /// Callers keep their own action, navigation, and loading state.
    ///
    /// - Since: 1.0.0
    ///
    internal init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title;
        self.content = content();
    }

    ///
    /// Mac Detail Section - Body.
    ///
    /// Uses an adaptive system surface with a subtle border in both modes.
    /// Padding keeps text fields and action buttons easy to target.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.subheadline.bold());

            content;
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.quaternary);
        };
    }
}
#endif
