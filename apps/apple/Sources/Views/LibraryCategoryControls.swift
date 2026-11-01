import IvratoCore;
import SwiftUI;

///
/// Library Category Controls.
///
/// Presents scan categories as folders in the Library instead of hiding them
/// inside a picker. Empty categories remain visible and selectable.
///
/// - Since: 1.0.0
///
internal struct LibraryCategoryControls: View {
    @ObservedObject internal var model: AppModel;
    @Binding internal var selection: String?;

    ///
    /// Library Category Controls - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Categories")
                    .font(.headline);
                Spacer(minLength: 12);
                CreateScanCategoryButton(model: model) { category in
                    selection = category;
                };
            }

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    CategoryFolderButton(
                        title: String(localized: "All scans", comment: "Library category button that shows every scan."),
                        detail: String(localized: "\(scanCount) items", comment: "Number of saved scans in a Library category."),
                        isSelected: selection == nil,
                        systemImage: "square.stack.fill"
                    ) {
                        selection = nil;
                    }
                    .accessibilityIdentifier("ivrato.library.category.all");

                    ForEach(model.scanCategories, id: \.self) { category in
                        CategoryFolderButton(
                            title: category,
                            detail: String(localized: "\(count(for: category)) items", comment: "Number of saved scans in a Library category."),
                            isSelected: selection == category,
                            systemImage: "folder.fill"
                        ) {
                            selection = category;
                        }
                        .accessibilityIdentifier("ivrato.library.category.\(category)");
                    }
                }
                .padding(.vertical, 2);
            }
            .scrollIndicators(.hidden);
        };
    }

    ///
    /// Library Category Controls - Scan Count.
    ///
    /// - Since: 1.0.0
    ///
    private var scanCount: Int {
        return model.records.filter { record in
            record.kind == .scanning;
        }.count;
    }

    ///
    /// Library Category Controls - Count.
    ///
    /// - Parameter category: Category name.
    /// - Returns: Saved scans in the category.
    ///
    /// - Since: 1.0.0
    ///
    private func count(for category: String) -> Int {
        return model.records.filter { record in
            record.kind == .scanning && record.scanCategory == category;
        }.count;
    }
}

///
/// Category Folder Button.
///
/// Gives Library and Scan the same folder-shaped category vocabulary while
/// allowing each caller to supply its own subtitle and selection binding.
///
/// - Since: 1.0.0
///
internal struct CategoryFolderButton: View {
    internal let title: String;
    internal let detail: String;
    internal let isSelected: Bool;
    internal let systemImage: String;
    internal let action: () -> Void;

    ///
    /// Category Folder Button - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary);

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1);
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1);
                }
            }
            .padding(.horizontal, 13)
            .frame(width: 168, alignment: .leading)
            .frame(minHeight: 66, alignment: .leading)
            .background(
                isSelected ? Color.accentColor.opacity(0.1) : Color.secondary.opacity(0.055),
                in: RoundedRectangle(cornerRadius: 13)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .strokeBorder(
                        isSelected ? Color.accentColor.opacity(0.55) : Color.secondary.opacity(0.14)
                    );
            }
            .contentShape(RoundedRectangle(cornerRadius: 13));
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : []);
    }
}

///
/// Create Scan Category Button.
///
/// Opens one native naming dialog and returns the model's canonical category.
/// The same component is used from Library and the scan workflow.
///
/// - Since: 1.0.0
///
internal struct CreateScanCategoryButton: View {
    @ObservedObject internal var model: AppModel;
    internal let onCreated: (String) -> Void;
    @State private var isNamingCategory: Bool = false;
    @State private var categoryName: String = "";

    ///
    /// Create Scan Category Button - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Button {
            categoryName = "";
            isNamingCategory = true;
        } label: {
            Label("Create Category", systemImage: "folder.badge.plus");
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("ivrato.category.create")
        .alert("Create a Category", isPresented: $isNamingCategory) {
            TextField("Category name", text: $categoryName)
                .accessibilityIdentifier("ivrato.category.name");
            Button("Cancel", role: .cancel) {
                categoryName = "";
            };
            Button("Create") {
                createCategory();
            }
            .disabled(categoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty);
        } message: {
            Text("Give this group of scans a name.");
        };
    }

    ///
    /// Create Scan Category Button - Create Category.
    ///
    /// - Since: 1.0.0
    ///
    private func createCategory() {
        guard let category = model.createScanCategory(named: categoryName) else {
            return;
        }

        categoryName = "";
        onCreated(category);
    }
}
