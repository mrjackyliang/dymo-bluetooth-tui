import SwiftUI;

#if os(macOS)
import AppKit;
#else
import UIKit;
#endif

///
/// Font Selection View.
///
/// Lists fonts installed on the current Apple device for label design.
/// The selected family name stays in the shared project document.
///
/// - Since: 1.0.0
///
internal struct FontSelectionView: View {
    @Binding internal var selectedFamily: String;
    @Environment(\.dismiss) private var dismiss;
    @State private var searchText: String = "";

    ///
    /// Font Selection View - Body.
    ///
    /// Offers system default and searchable local font families.
    /// Choosing one immediately updates the editor preview.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            List {
                Button {
                    selectedFamily = "";
                    dismiss();
                } label: {
                    Label("System Default", systemImage: selectedFamily.isEmpty ? "checkmark" : "textformat");
                };

                ForEach(filteredFamilies, id: \.self) { family in
                    Button {
                        selectedFamily = family;
                        dismiss();
                    } label: {
                        HStack {
                            Text(family)
                                .font(.custom(family, size: 17));
                            Spacer();

                            if selectedFamily == family {
                                Image(systemName: "checkmark");
                            }
                        }
                    };
                }
            }
            .searchable(text: $searchText)
            .navigationTitle("Choose Font")
            .toolbar {
                Button("Done") {
                    dismiss();
                };
            };
        }
        #if os(macOS)
        .frame(minWidth: 400, minHeight: 500)
        #endif
    }

    ///
    /// Font Selection View - Filtered Families.
    ///
    /// Narrows the installed fonts using the user's current search.
    /// A blank search shows every family on this device.
    ///
    /// - Since: 1.0.0
    ///
    private var filteredFamilies: [String] {
        let families: [String];

        #if os(macOS)
        families = NSFontManager.shared.availableFontFamilies;
        #else
        families = UIFont.familyNames;
        #endif

        let sortedFamilies = families.sorted();

        guard !searchText.isEmpty else {
            return sortedFamilies;
        }

        return sortedFamilies.filter { family in
            return family.localizedCaseInsensitiveContains(searchText);
        };
    }
}
