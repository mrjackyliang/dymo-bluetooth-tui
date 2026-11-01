import SwiftUI;

///
/// Root View.
///
/// Chooses the native workspace for each Apple platform.
/// Shared models keep projects and jobs consistent across both shells.
///
/// - Since: 1.0.0
///
internal struct RootView: View {
    @ObservedObject internal var model: AppModel;

    ///
    /// Root View - Body.
    ///
    /// Uses a Mac sidebar or an iOS tab bar around the same app model.
    /// The model loads local work and devices when either shell appears.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            MacWorkspaceView(model: model)
                .task {
                    await model.load();
                }
                .task {
                    await model.monitorPairedDevices();
                };
            #else
            TabView {
                HomeView(model: model)
                    .tabItem {
                        Label("Home", systemImage: "house")
                            .accessibilityIdentifier("ivrato.tab.home");
                    };

                CreateView(model: model)
                    .tabItem {
                        Label("Create", systemImage: "square.and.pencil")
                            .accessibilityIdentifier("ivrato.tab.create");
                    };

                DevicesView(model: model)
                    .tabItem {
                        Label("Devices", systemImage: "printer")
                            .accessibilityIdentifier("ivrato.tab.devices");
                    };

                LibraryView(model: model)
                    .tabItem {
                        Label("Library", systemImage: "square.stack")
                            .accessibilityIdentifier("ivrato.tab.library");
                    };

                iOS_SettingsView(model: model)
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                            .accessibilityIdentifier("ivrato.tab.settings");
                    };
            }
            .task {
                await model.load();
            }
            .task {
                await model.monitorPairedDevices();
            };
            #endif
        }
        .sheet(item: $model.scanDialogDevice) { device in
            NavigationStack {
                ScanDialogView(model: model, device: device);
            }
        };
    }
}
