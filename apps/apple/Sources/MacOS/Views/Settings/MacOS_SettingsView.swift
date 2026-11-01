import IvratoCore;
import SwiftUI;

///
/// macOS Settings View.
///
/// Holds application-wide storage choices and portable Library transfer in the
/// desktop workspace's Settings section.
///
/// - Since: 1.0.0
///
internal struct MacOS_SettingsView: View {
    ///
    /// macOS Settings View - Model.
    ///
    /// - Since: 1.0.0
    ///
    @ObservedObject internal var model: AppModel;

    ///
    /// macOS Settings View - Body.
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
            }
            .formStyle(.grouped)
            .navigationTitle("Settings");
        }
    }

    ///
    /// macOS Settings View - iCloud Sync Binding.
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
