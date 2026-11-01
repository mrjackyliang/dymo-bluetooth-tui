#if os(macOS)
import IvratoCore;
import SwiftUI;

///
/// Mac Workspace Section.
///
/// Identifies persistent destinations in the desktop sidebar.
/// The iOS tab selection stays independent of this Mac navigation state.
///
/// - Since: 1.0.0
///
private enum MacWorkspaceSection: String, CaseIterable, Identifiable {
    case home = "Home";
    case create = "Create";
    case devices = "Devices";
    case library = "Library";
    case settings = "Settings";

    ///
    /// Mac Workspace Section - Workspace Cases.
    ///
    /// Settings is anchored separately at the bottom of the sidebar.
    ///
    /// - Since: 1.0.0
    ///
    internal static let workspaceCases: [Self] = [
        .home,
        .create,
        .devices,
        .library,
    ];

    ///
    /// Mac Workspace Section - ID.
    ///
    /// Uses the stable case name as the sidebar selection identity.
    /// This keeps selection intact while jobs and devices refresh.
    ///
    /// - Since: 1.0.0
    ///
    internal var id: Self { self }

    ///
    /// Mac Workspace Section - Symbol.
    ///
    /// Gives each destination a familiar Mac sidebar icon.
    /// The sidebar remains useful at its minimum width.
    ///
    /// - Since: 1.0.0
    ///
    internal var symbol: String {
        switch self {
            case .home: do {
                return "house";
            }

            case .create: do {
                return "square.and.pencil";
            }

            case .devices: do {
                return "printer";
            }

            case .library: do {
                return "square.stack";
            }

            case .settings: do {
                return "gearshape";
            }
        }
    }

    ///
    /// Mac Workspace Section - Title.
    ///
    /// Names each destination in the user's language. The raw value stays the
    /// stable accessibility identifier that UI tests and automation rely on.
    ///
    /// - Since: 1.0.0
    ///
    internal var title: LocalizedStringKey {
        switch self {
            case .home: do {
                return "Home";
            }

            case .create: do {
                return "Create";
            }

            case .devices: do {
                return "Devices";
            }

            case .library: do {
                return "Library";
            }

            case .settings: do {
                return "Settings";
            }
        }
    }
}

///
/// Mac Workspace View.
///
/// Uses a persistent sidebar and spacious detail area for desktop work.
/// The iOS tab interface is defined separately in RootView.
///
/// - Since: 1.0.0
///
internal struct MacWorkspaceView: View {
    @ObservedObject internal var model: AppModel;
    @State private var selection: MacWorkspaceSection? = .home;
    @State private var columnVisibility: NavigationSplitViewVisibility = .all;

    ///
    /// Mac Workspace View - Body.
    ///
    /// Holds navigation steady while each workspace pushes its own details.
    /// A minimum window size leaves room for the design canvas and controls.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $selection) {
                Section("Workspace") {
                    ForEach(MacWorkspaceSection.workspaceCases) { section in
                        Label(section.title, systemImage: section.symbol)
                            .tag(section)
                            .accessibilityIdentifier("ivrato.sidebar.\(section.rawValue.lowercased())");
                    }
                }
            }
            .navigationTitle("Ivrato")
            .frame(minWidth: 260, idealWidth: 280, maxWidth: 340)
            .navigationSplitViewColumnWidth(min: 260, ideal: 280, max: 340)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Divider();
                    Button {
                        selection = .settings;
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: MacWorkspaceSection.settings.symbol)
                                .frame(width: 18);
                            Text(MacWorkspaceSection.settings.title);
                            Spacer(minLength: 0);
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .foregroundStyle(selection == .settings ? Color.white : Color.primary)
                        .background(
                            selection == .settings ? Color.accentColor : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7)
                        );
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ivrato.sidebar.settings")
                    .padding(8);
                }
                .background(.bar);
            }
            .toolbar(removing: .sidebarToggle);
        } detail: {
            Group {
                switch selection ?? .home {
                    case .home: do {
                        MacHomeWorkspaceView(model: model);
                    }

                    case .create: do {
                        MacCreateWorkspaceView(model: model);
                    }

                    case .devices: do {
                        MacDevicesWorkspaceView(model: model);
                    }

                    case .library: do {
                        MacLibraryWorkspaceView(model: model);
                    }

                    case .settings: do {
                        MacOS_SettingsView(model: model);
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        toggleSidebar();
                    } label: {
                        Label(
                            columnVisibility == .all ? "Hide Sidebar" : "Show Sidebar",
                            systemImage: "sidebar.leading"
                        );
                    };
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task {
                            await model.refreshDevices();
                        }
                    } label: {
                        Label("Refresh Devices", systemImage: "arrow.clockwise");
                    }
                    .disabled(model.isDiscoveringDevices)
                    .accessibilityIdentifier("ivrato.home.refresh");
                }
            };
        }
        .frame(minWidth: 920, minHeight: 620);
    }

    ///
    /// Mac Workspace View - Toggle Sidebar.
    ///
    /// Keeps the toggle in the detail toolbar as the sidebar moves.
    /// A single visibility binding controls both open and closed states.
    ///
    /// - Since: 1.0.0
    ///
    private func toggleSidebar() {
        withAnimation(.easeInOut(duration: 0.25)) {
            columnVisibility = columnVisibility == .all ? .detailOnly : .all;
        }
    }
}

///
/// Mac Create Workspace View.
///
/// Presents templates as large starting points and saved work as a desk list.
/// Selecting a design opens the editor in the main Mac detail area.
///
/// - Since: 1.0.0
///
private struct MacCreateWorkspaceView: View {
    @ObservedObject internal var model: AppModel;

    ///
    /// Mac Create Workspace View - Body.
    ///
    /// Uses the width of a desktop window for template and project browsing.
    /// Navigation remains inside the selected sidebar workspace.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Create")
                            .font(.largeTitle.bold());
                        Text("Build the design first. Ivrato fits it to a supported printer when you are ready to print.")
                            .foregroundStyle(.secondary);
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Start something new")
                            .font(.title3.bold());

                        LazyVGrid(columns: [
                            GridItem(.adaptive(minimum: 330), spacing: 18, alignment: .top),
                        ], spacing: 18) {
                            starterLink(category: .label);
                            starterLink(category: .image);
                        }
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Your designs")
                                .font(.title3.bold());
                            Spacer();
                            Text("\(model.projects.count) saved")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary);
                        }

                        if let projectsErrorMessage = model.projectsErrorMessage {
                            Label(projectsErrorMessage, systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.red);
                        } else if model.projects.isEmpty {
                            ContentUnavailableView(
                                "No Saved Designs",
                                systemImage: "square.and.pencil",
                                description: Text("Choose Label or Image to make your first design.")
                            )
                            .frame(maxWidth: .infinity, minHeight: 190)
                            .background(.background, in: RoundedRectangle(cornerRadius: 18));
                        } else {
                            LazyVGrid(columns: [
                                GridItem(.adaptive(minimum: 250), spacing: 16, alignment: .top),
                            ], spacing: 16) {
                                ForEach(model.projects) { project in
                                    NavigationLink {
                                        DesignEditorView(model: model, initialProject: project);
                                    } label: {
                                        CreateSavedProjectCard(project: project);
                                    }
                                    .buttonStyle(MacHoverCardStyle())
                                    .accessibilityIdentifier("ivrato.create.saved-design")
                                    .accessibilityLabel("Open saved design \(project.title)");
                                }
                            };
                        }
                    }
                }
                .frame(maxWidth: 1120, alignment: .leading)
                .padding(30)
                .frame(maxWidth: .infinity, alignment: .top);
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle("Ivrato");
        }
    }

    ///
    /// Mac Create Workspace View - Starter Link.
    ///
    /// Opens a neutral working layout before hardware is selected for printing.
    ///
    /// - Since: 1.0.0
    ///
    private func starterLink(category: DesignCategory) -> some View {
        return NavigationLink {
            DesignEditorView(
                model: model,
                initialProject: makeNewDesignProject(category: category)
            );
        } label: {
            CreateStarterCard(category: category);
        }
        .buttonStyle(MacHoverCardStyle())
        .accessibilityIdentifier("ivrato.create.template.\(category.rawValue)")
        .accessibilityLabel(starterAccessibilityLabel(for: category));
    }
}

///
/// Mac Devices Workspace View.
///
/// Shows printers and scanners the user has added to Ivrato on Mac.
/// A separate sheet handles discovery and demo choices.
///
/// - Since: 1.0.0
///
private struct MacDevicesWorkspaceView: View {
    @ObservedObject internal var model: AppModel;
    @State private var isPairingPresented: Bool = false;

    ///
    /// Mac Devices Workspace View - Body.
    ///
    /// Makes pairing the first action, then opens saved device details.
    /// Device transport rules stay in adapter and platform support logic.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .center, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Devices")
                                .font(.largeTitle.bold());
                            Text("Printers and scanners you've added to Ivrato.")
                                .foregroundStyle(.secondary);
                        }

                        Spacer(minLength: 0);

                        if !model.pairedDevices.isEmpty {
                            Button {
                                isPairingPresented = true;
                            } label: {
                                Label("Pair a Device", systemImage: "plus");
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("ivrato.devices.pair");
                        }
                    }

                    if model.pairedDevices.isEmpty {
                        emptyState;
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Your devices")
                                .font(.headline);
                            deviceGrid(model.pairedDevices);
                        }
                    }
                }
                .frame(maxWidth: 1000, alignment: .leading)
                .padding(30)
                .frame(maxWidth: .infinity, alignment: .top);
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle("Ivrato")
            .sheet(isPresented: $isPairingPresented) {
                PairDeviceView(model: model);
            };
        }
    }

    ///
    /// Mac Devices Workspace View - Empty State.
    ///
    /// Fills the desktop stage with a focused first-device action.
    /// This avoids presenting connection methods as device entries.
    ///
    /// - Since: 1.0.0
    ///
    private var emptyState: some View {
        VStack(spacing: 15) {
            Image(systemName: "printer")
                .font(.system(size: 54, weight: .ultraLight))
                .foregroundStyle(.tint)
                .frame(width: 110, height: 110)
                .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 28));

            Text("Add your first device")
                .font(.title2.bold());
            Text("Pair a printer or scanner to use it in Ivrato. You can also add a demo to explore the app.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420);

            Button {
                isPairingPresented = true;
            } label: {
                Label("Pair a Device", systemImage: "plus");
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("ivrato.devices.pair")
            .padding(.top, 4);
        }
        .frame(maxWidth: .infinity, minHeight: 380)
        .background(Color.secondary.opacity(0.025), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.quaternary);
        };
    }

    ///
    /// Mac Devices Workspace View - Device Grid.
    ///
    /// Keeps paired devices aligned in a desktop grid with clear availability.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceGrid(_ devices: [DeviceDescriptor]) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 14) {
            ForEach(Array(stride(from: 0, to: devices.count, by: 2)), id: \.self) { rowStart in
                GridRow(alignment: .top) {
                    deviceCard(devices[rowStart]);

                    if devices.indices.contains(rowStart + 1) {
                        deviceCard(devices[rowStart + 1]);
                    } else {
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .gridCellUnsizedAxes(.vertical)
                            .accessibilityHidden(true);
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading);
    }

    ///
    /// Mac Devices Workspace View - Device Card.
    ///
    /// Expands to the height proposed by its content-sized grid row so cards in
    /// the same row match without imposing a fixed height.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceCard(_ device: DeviceDescriptor) -> some View {
        let readiness = model.deviceReadiness(for: device);

        return NavigationLink {
            DeviceDetailView(model: model, device: device);
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                        .font(.title2)
                        .foregroundStyle(.tint);
                    Spacer();
                    Text(device.isSimulated && readiness == .ready
                        ? String(localized: "DEMO", comment: "Badge on a sample device or an item made with one.")
                        : readiness.label.uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(readiness.isFailure ? Color.red : Color.secondary);
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(device.name)
                        .font(.headline);

                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(device.identityFields) { identityField in
                            Text("\(identityField.label): \(identityField.value)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary);
                        }
                    }
                }

                HStack(spacing: 12) {
                    if device.capabilities.contains(.printing) {
                        Label("Print", systemImage: "printer");
                    }

                    if device.capabilities.contains(.scanning) {
                        Label("Scan", systemImage: "scanner");
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary);
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.quaternary);
            };
        }
        .buttonStyle(MacHoverCardStyle())
        .accessibilityIdentifier("ivrato.devices.device.\(device.id)");
    }
}

///
/// Mac Library Workspace View.
///
/// Browses completed jobs in a spacious desktop gallery.
/// Workflow filters keep print and scan artifacts easy to find.
///
/// - Since: 1.0.0
///
private struct MacLibraryWorkspaceView: View {
    @ObservedObject internal var model: AppModel;
    @State private var filter: JobLibraryFilter = .all;
    @State private var selectedCategory: String?;

    ///
    /// Mac Library Workspace View - Body.
    ///
    /// Centers the workspace while keeping gallery cells left aligned.
    /// Empty cells preserve the grid when only a few jobs are saved.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .center, spacing: 24) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Library")
                                .font(.largeTitle.bold());
                            Text("Your saved prints and scans, in one place.")
                                .foregroundStyle(.secondary);
                        }

                        Spacer();

                        VStack(alignment: .trailing, spacing: 12) {
                            JobLibraryFilterBarView(selection: $filter, records: model.records);
                            LibraryCategoryControls(model: model, selection: $selectedCategory);
                        }
                    }

                    if let libraryErrorMessage = model.libraryErrorMessage {
                        ContentUnavailableView(
                            "Library Unavailable",
                            systemImage: "exclamationmark.triangle",
                            description: Text(libraryErrorMessage)
                        )
                        .frame(maxWidth: .infinity, minHeight: 320);
                    } else if filteredRecords.isEmpty {
                        ContentUnavailableView(
                            model.records.isEmpty ? "Library Is Empty" : filter.emptyTitle,
                            systemImage: "square.stack",
                            description: Text("Completed prints and scans will appear here.")
                        )
                        .frame(maxWidth: .infinity, minHeight: 320);
                    } else {
                        LazyVGrid(columns: galleryColumns, alignment: .leading, spacing: 18) {
                            ForEach(filteredRecords) { record in
                                NavigationLink {
                                    JobDetailView(model: model, record: record);
                                } label: {
                                    JobGalleryCardView(model: model, record: record);
                                }
                                .buttonStyle(MacHoverCardStyle())
                                .accessibilityIdentifier("ivrato.library.item.\(record.id.uuidString)");
                            }

                            ForEach(0..<emptySlotCount, id: \.self) { _ in
                                emptySlot;
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading);
                    }
                }
                .frame(maxWidth: 1000, alignment: .leading)
                .padding(30)
                .frame(maxWidth: .infinity, alignment: .top);
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle("Ivrato");
        }
    }

    ///
    /// Mac Library Workspace View - Filtered Records.
    ///
    /// Limits the gallery to the selected workflow category.
    /// It preserves the library's existing job order.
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

    ///
    /// Mac Library Workspace View - Gallery Columns.
    ///
    /// Uses four fixed cells across the centered Library workspace.
    /// Flexible widths keep those cells usable at the minimum window size.
    ///
    /// - Since: 1.0.0
    ///
    private var galleryColumns: [GridItem] {
        return Array(
            repeating: GridItem(.flexible(minimum: 140), spacing: 18),
            count: 4
        );
    }

    ///
    /// Mac Library Workspace View - Empty Slot Count.
    ///
    /// Completes every row and shows at least two rows for a small library.
    /// Placeholders disappear as saved jobs occupy their positions.
    ///
    /// - Since: 1.0.0
    ///
    private var emptySlotCount: Int {
        let visibleRows = max(2, (filteredRecords.count + 3) / 4);
        return visibleRows * 4 - filteredRecords.count;
    }

    ///
    /// Mac Library Workspace View - Empty Slot.
    ///
    /// Marks unused gallery positions without suggesting an available action.
    /// It stays out of the accessibility tree and pointer hit testing.
    ///
    /// - Since: 1.0.0
    ///
    private var emptySlot: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color.secondary.opacity(0.035))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.secondary.opacity(0.08));
            }
            .frame(height: 252)
            .allowsHitTesting(false)
            .accessibilityHidden(true);
    }
}

///
/// Mac Hover Card Style.
///
/// Gives clickable workspace cards a stable highlight and pointer cue.
/// The border and shadow change without shifting neighboring cards.
///
/// - Since: 1.0.0
///
internal struct MacHoverCardStyle: ButtonStyle {
    @State private var isHovered: Bool = false;

    ///
    /// Mac Hover Card Style - Make Body.
    ///
    /// Adds visual feedback to navigation links across desktop workspaces.
    /// Press feedback stays visible for mouse and trackpad clicks.
    ///
    /// - Since: 1.0.0
    ///
    internal func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.accentColor.opacity(isHovered ? 0.65 : 0), lineWidth: 1.5);
            }
            .shadow(color: .black.opacity(isHovered ? 0.14 : 0), radius: isHovered ? 11 : 0, y: 4)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .onHover { hovering in
                isHovered = hovering;
            }
            .animation(.easeOut(duration: 0.16), value: isHovered)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed);
    }
}
#endif
