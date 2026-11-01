import IvratoCore;
import SwiftUI;

///
/// Settings View.
///
/// Holds application-wide storage choices, portable Library transfer, app
/// customization and the app's branding on iPhone and iPad.
///
/// - Since: 1.0.0
///
internal struct iOS_SettingsView: View {
    ///
    /// Settings View - Model.
    ///
    /// - Since: 1.0.0
    ///
    @ObservedObject internal var model: AppModel;

    ///
    /// Settings View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            Form {
                Section("Scan Files") {
                    Picker("Keep after review", selection: $model.scanSaveOption) {
                        Text("Original").tag(ScanSaveOption.original);
                        Text("Cropped").tag(ScanSaveOption.cropped);
                        Text("Both").tag(ScanSaveOption.both);
                    }

                    Text("This preference applies to scans from every scanner. You can still adjust the crop before saving.")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }

                Section("Library Transfer") {
                    LibraryArchiveControls(model: model);
                    Text("Import or export one portable Ivrato archive containing saved work and editable designs.")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }

                Section("iCloud") {
                    Toggle("Sync Library with iCloud", isOn: iCloudSyncBinding)
                        .accessibilityIdentifier("ivrato.settings.icloud-sync");

                    Text(model.isICloudSyncEnabled
                        ? "Ivrato keeps a private Library snapshot in your iCloud container."
                        : "Your Library stays on this device until you turn sync on again.")
                        .font(.caption)
                        .foregroundStyle(.secondary);

                    if let cloudSyncMessage = model.cloudSyncMessage {
                        Label(cloudSyncMessage, systemImage: "icloud")
                            .foregroundStyle(.secondary);
                    }
                }

                if AppIconTheme.allCases.contains(where: { theme in theme.isAvailable && theme != .default }) {
                    Section("App Customization") {
                        NavigationLink {
                            iOS_AppIconView();
                        } label: {
                            Label("App Icon", systemImage: "app.dashed");
                        };
                    }
                }

                Section {
                    AboutBrandingView();
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings");
        }
    }

    ///
    /// Settings View - iCloud Sync Binding.
    ///
    /// Routes the toggle through the model so enabling performs one immediate
    /// reconciliation and disabling prevents future CloudKit requests.
    ///
    /// - Since: 1.0.0
    ///
    private var iCloudSyncBinding: Binding<Bool> {
        return Binding(
            get: {
                return model.isICloudSyncEnabled;
            },
            set: { isEnabled in
                Task {
                    await model.setICloudSyncEnabled(isEnabled);
                }
            }
        );
    }
}

///
/// About Branding View.
///
/// - Since: 1.0.0
///
private struct AboutBrandingView: View {
    ///
    /// About Branding View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Image("IvratoIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72);
            }
            .accessibilityHidden(true)
            .padding(.top, 16);

            Text("Ivrato")
                .font(.headline);

            Text("A CBN Ventures Creation")
                .font(.footnote)
                .foregroundColor(.secondary);
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .listRowInsets(EdgeInsets(top: 23, leading: 0, bottom: 12, trailing: 0))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings_about");
    }
}
