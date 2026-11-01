import IvratoCore;
import SwiftUI;

///
/// Library View.
///
/// Browses completed work as a gallery of saved artifacts.
/// Prints and scans can be viewed together or separately.
///
/// - Since: 1.0.0
///
internal struct LibraryView: View {
    @ObservedObject internal var model: AppModel;
    @State private var filter: JobLibraryFilter = .all;
    @State private var selectedCategory: String?;
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass;
    #endif

    ///
    /// Library View - Body.
    ///
    /// Shows saved image thumbnails and text previews in an adaptive grid.
    /// Filter choices match the desktop library without fixing a device brand.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Saved prints and scans, in one place.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary);

                    ScrollView(.horizontal) {
                        JobLibraryFilterBarView(selection: $filter, records: model.records)
                            .padding(.vertical, 2);
                    }
                    .scrollIndicators(.hidden);

                    LibraryCategoryControls(model: model, selection: $selectedCategory);

                    if let libraryErrorMessage = model.libraryErrorMessage {
                        ContentUnavailableView(
                            "Library Unavailable",
                            systemImage: "exclamationmark.triangle",
                            description: Text(libraryErrorMessage)
                        )
                        .frame(maxWidth: .infinity, minHeight: 300);
                    } else if filteredRecords.isEmpty {
                        ContentUnavailableView(
                            model.records.isEmpty ? "Library Is Empty" : filter.emptyTitle,
                            systemImage: "square.stack",
                            description: Text("Completed prints and scans will appear here.")
                        )
                        .frame(maxWidth: .infinity, minHeight: 300);
                    } else {
                        LazyVGrid(columns: galleryColumns, alignment: .leading, spacing: 14) {
                            ForEach(filteredRecords) { record in
                                NavigationLink {
                                    JobDetailView(model: model, record: record);
                                } label: {
                                    JobGalleryCardView(model: model, record: record);
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("ivrato.library.item.\(record.id.uuidString)");
                            }
                        }
                    }
                }
                .padding(16);
            }
            .background(Color.secondary.opacity(0.04))
            .navigationTitle("Library");
        }
    }

    ///
    /// Library View - Gallery Columns.
    ///
    /// Keeps two artwork cells visible on a phone while iPad can show more.
    /// Saved items remain left aligned as the collection grows.
    ///
    /// - Since: 1.0.0
    ///
    private var galleryColumns: [GridItem] {
        #if os(iOS)
        if horizontalSizeClass == .compact {
            return [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12),
            ];
        }
        #endif

        return [
            GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 14),
        ];
    }

    ///
    /// Library View - Filtered Records.
    ///
    /// Applies the selected workflow category to saved jobs.
    /// Newly completed jobs appear without changing the view structure.
    ///
    /// - Since: 1.0.0
    ///
    private var filteredRecords: [JobRecord] {
        model.records.filter { record in
            guard filter.matches(record) else {
                return false;
            }

            guard let selectedCategory else {
                return true;
            }

            return record.scanCategory == selectedCategory;
        }
    }
}
