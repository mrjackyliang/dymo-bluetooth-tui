import IvratoCore;
import SwiftUI;

///
/// Job Library Filter Bar View.
///
/// Presents library choices as individual native buttons with clear state.
/// Both Apple layouts use the same filters and accessible selection behavior.
///
/// - Since: 1.0.0
///
internal struct JobLibraryFilterBarView: View {
    ///
    /// Job Library Filter Bar View - Selection.
    ///
    /// Binds the selected category to its parent Library workspace.
    /// Selecting a button immediately updates the visible jobs.
    ///
    /// - Since: 1.0.0
    ///
    @Binding internal var selection: JobLibraryFilter;

    ///
    /// Job Library Filter Bar View - Records.
    ///
    /// Supplies the counts shown beside each filter name.
    /// The bar reads records without changing their saved order.
    ///
    /// - Since: 1.0.0
    ///
    internal let records: [JobRecord];

    ///
    /// Job Library Filter Bar View - Hovered Filter.
    ///
    /// Tracks pointer feedback independently of selected state.
    /// Touch users still see the same clear selection styling.
    ///
    /// - Since: 1.0.0
    ///
    @State private var hoveredFilter: JobLibraryFilter?;

    ///
    /// Job Library Filter Bar View - Body.
    ///
    /// Composes standard buttons into a compact set of filter chips.
    /// Selected traits and labels remain available to assistive technology.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        HStack(spacing: 8) {
            ForEach(JobLibraryFilter.allCases) { category in
                let isSelected = selection == category;
                let matchingCount = count(for: category);

                Button {
                    selection = category;
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: category.symbol)
                            .font(.system(size: 12, weight: .semibold));

                        Text(category.title)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium));

                        Text("\(matchingCount)")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            .frame(minWidth: 24, minHeight: 24)
                            .background(
                                isSelected ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08),
                                in: Capsule()
                            );
                    }
                    .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 40)
                    .background(
                        backgroundColor(for: category),
                        in: RoundedRectangle(cornerRadius: 10)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(borderColor(for: category), lineWidth: 1);
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 10));
                }
                .fixedSize(horizontal: true, vertical: false)
                .buttonStyle(JobLibraryFilterPressStyle())
                .accessibilityLabel("\(category.title), \(matchingCount) saved")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .help(category.helpText)
                .onHover { hovering in
                    if hovering {
                        hoveredFilter = category;
                    } else if hoveredFilter == category {
                        hoveredFilter = nil;
                    }
                };
            }
        }
        .animation(.easeOut(duration: 0.16), value: selection)
        .animation(.easeOut(duration: 0.16), value: hoveredFilter)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library filters");
    }

    ///
    /// Job Library Filter Bar View - Count.
    ///
    /// Uses the existing workflow matcher for each displayed total.
    /// New device adapters are included without filter-specific logic.
    ///
    /// - Since: 1.0.0
    ///
    private func count(for category: JobLibraryFilter) -> Int {
        return records.filter { record in
            category.matches(record);
        }.count;
    }

    ///
    /// Job Library Filter Bar View - Background Color.
    ///
    /// Separates selected and hovered buttons without a joined control tray.
    /// An idle chip stays clear against the surrounding workspace.
    ///
    /// - Since: 1.0.0
    ///
    private func backgroundColor(for category: JobLibraryFilter) -> Color {
        if selection == category {
            return Color.accentColor.opacity(0.11);
        }

        if hoveredFilter == category {
            return Color.secondary.opacity(0.09);
        }

        return .clear;
    }

    ///
    /// Job Library Filter Bar View - Border Color.
    ///
    /// Keeps inactive chips distinct while giving the active one emphasis.
    /// Hover darkens the outline without moving the layout.
    ///
    /// - Since: 1.0.0
    ///
    private func borderColor(for category: JobLibraryFilter) -> Color {
        if selection == category {
            return Color.accentColor.opacity(0.4);
        }

        if hoveredFilter == category {
            return Color.secondary.opacity(0.32);
        }

        return Color.secondary.opacity(0.16);
    }
}

///
/// Job Library Filter Press Style.
///
/// Adds restrained click feedback while retaining standard button behavior.
/// Keyboard focus and activation remain managed by SwiftUI.
///
/// - Since: 1.0.0
///
private struct JobLibraryFilterPressStyle: ButtonStyle {
    ///
    /// Job Library Filter Press Style - Make Body.
    ///
    /// Responds to a press without replacing native button interaction.
    /// It leaves the selected filter appearance to the filter bar.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed);
    }
}
