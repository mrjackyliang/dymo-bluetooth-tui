import IvratoCore;
import SwiftUI;

///
/// Home View.
///
/// Presents the current Library summary before showing devices that are ready
/// now. Temporarily absent pairings remain in Devices instead of occupying the
/// Home workspace with unavailable cards.
///
/// - Since: 1.0.0
///
internal struct HomeView: View {
    @ObservedObject internal var model: AppModel;

    ///
    /// Home View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Ready when your hardware is")
                            .font(.title2.bold());
                        Text("Start a scan or open an available printer without searching through Devices.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);
                    }

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10),
                        ],
                        spacing: 10
                    ) {
                        homeFact(
                            value: "\(savedScanCount)",
                            label: "Saved scans",
                            symbol: "photo.on.rectangle.angled"
                        );
                        homeFact(
                            value: "\(model.scanCategories.count)",
                            label: "Categories",
                            symbol: "folder"
                        );
                        homeFact(
                            value: "\(model.availableDevices.count)",
                            label: "Printers & scanners",
                            symbol: "dot.radiowaves.left.and.right"
                        );
                    }

                    if !model.availableDevices.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("AVAILABLE NOW")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary);

                            ForEach(model.availableDevices) { device in
                                availableDevice(device);
                            }
                        }
                    }
                }
                .frame(maxWidth: 720, alignment: .leading)
                .padding(18)
                .frame(maxWidth: .infinity);
            }
            .background(Color.secondary.opacity(0.045))
            .navigationTitle("Ivrato")
            .toolbar {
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
    }

    ///
    /// Home View - Saved Scan Count.
    ///
    /// - Since: 1.0.0
    ///
    private var savedScanCount: Int {
        return model.records.filter { record in
            record.kind == .scanning;
        }.count;
    }

    ///
    /// Home View - Available Device.
    ///
    /// Scanners enter the shared scan dialog. Printer-only devices open their
    /// ordinary detail view so Home never invents a separate print workflow.
    ///
    /// - Parameter device: Present paired device.
    /// - Returns: Interactive device row.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private func availableDevice(_ device: DeviceDescriptor) -> some View {
        if device.capabilities.contains(.scanning) {
            Button {
                model.openScanDialog(for: device);
            } label: {
                deviceRow(device, action: "Scan");
            }
            .buttonStyle(.plain)
            .disabled(!model.isReady(device))
            .accessibilityIdentifier("ivrato.home.scanner.\(device.id)");
        } else {
            NavigationLink {
                DeviceDetailView(model: model, device: device);
            } label: {
                deviceRow(device, action: "Open");
            }
            .buttonStyle(.plain)
            .disabled(!model.isReady(device))
            .accessibilityIdentifier("ivrato.home.printer.\(device.id)");
        }
    }

    ///
    /// Home View - Device Row.
    ///
    /// - Parameters:
    ///   - device: Present paired device.
    ///   - action: Primary action label.
    /// - Returns: Device row content.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceRow(
        _ device: DeviceDescriptor,
        action: LocalizedStringKey
    ) -> some View {
        HStack(spacing: 15) {
            Image(systemName: deviceSymbol(device))
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.tint)
                .frame(width: 56, height: 56)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 15));

            VStack(alignment: .leading, spacing: 5) {
                Text(device.name)
                    .font(.headline)
                    .foregroundStyle(.primary);
                Text(deviceSummary(device))
                    .font(.subheadline)
                    .foregroundStyle(.secondary);
            }

            Spacer(minLength: 0);

            Label(action, systemImage: "chevron.right")
                .labelStyle(.titleAndIcon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint);
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.secondary.opacity(0.12));
        };
    }

    ///
    /// Home View - Home Fact.
    ///
    /// - Since: 1.0.0
    ///
    private func homeFact(value: String, label: LocalizedStringKey, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: symbol)
                .foregroundStyle(.tint);
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7);
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true);
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16));
    }

    ///
    /// Home View - Device Symbol.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceSymbol(_ device: DeviceDescriptor) -> String {
        return device.capabilities.contains(.scanning) ? "scanner" : "printer";
    }

    ///
    /// Home View - Device Summary.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceSummary(_ device: DeviceDescriptor) -> String {
        let readiness = model.deviceReadiness(for: device);
        if let failureMessage = readiness.failureMessage {
            return String(
                localized: "Needs attention · \(failureMessage)",
                comment: "Device status with its error message."
            );
        }

        guard readiness == .ready else {
            return readiness.label;
        }

        if device.capabilities.contains(.scanning) {
            guard !device.scanModes.isEmpty else {
                return String(localized: "Ready · Device default resolution", comment: "Status of a scanner that has no selectable resolutions.");
            }

            let scanModeNames = device.scanModes.map(\.name).formatted(.list(type: .or));

            return String(
                localized: "Ready · \(scanModeNames)",
                comment: "Scanner status. The placeholder lists its resolutions, for example \"300 DPI or 600 DPI\"."
            );
        }

        return String(localized: "Ready to print", comment: "Printer status.");
    }
}

#if os(macOS)
///
/// Mac Home Workspace View.
///
/// Uses the desktop canvas for a compact status dashboard followed by only the
/// printers and scanners that can be used now.
///
/// - Since: 1.0.0
///
internal struct MacHomeWorkspaceView: View {
    @ObservedObject internal var model: AppModel;

    ///
    /// Mac Home Workspace View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Home")
                            .font(.largeTitle.bold());
                        Text("Your Library and currently available hardware, in one place.")
                            .foregroundStyle(.secondary);
                    }

                    HStack(spacing: 16) {
                        desktopFact(
                            value: "\(savedScanCount)",
                            label: "Saved scans",
                            symbol: "photo.on.rectangle.angled"
                        );
                        desktopFact(
                            value: "\(model.scanCategories.count)",
                            label: "Library categories",
                            symbol: "folder"
                        );
                        desktopFact(
                            value: "\(model.availableDevices.count)",
                            label: "Available printers & scanners",
                            symbol: "dot.radiowaves.left.and.right"
                        );
                    }

                    if !model.availableDevices.isEmpty {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Available now")
                                .font(.title3.bold());

                            LazyVGrid(
                                columns: [
                                    GridItem(.flexible(), spacing: 16, alignment: .top),
                                    GridItem(.flexible(), spacing: 16, alignment: .top),
                                ],
                                alignment: .leading,
                                spacing: 16
                            ) {
                                ForEach(model.availableDevices) { device in
                                    desktopDevice(device);
                                }
                            }
                        }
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
    /// Mac Home Workspace View - Saved Scan Count.
    ///
    /// - Since: 1.0.0
    ///
    private var savedScanCount: Int {
        return model.records.filter { record in
            record.kind == .scanning;
        }.count;
    }

    ///
    /// Mac Home Workspace View - Desktop Device.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private func desktopDevice(_ device: DeviceDescriptor) -> some View {
        if device.capabilities.contains(.scanning) {
            Button {
                model.openScanDialog(for: device);
            } label: {
                desktopDeviceCard(device, action: "Open Scan");
            }
            .buttonStyle(MacHoverCardStyle())
            .disabled(!model.isReady(device))
            .accessibilityIdentifier("ivrato.home.scanner.\(device.id)");
        } else {
            NavigationLink {
                DeviceDetailView(model: model, device: device);
            } label: {
                desktopDeviceCard(device, action: "Open Printer");
            }
            .buttonStyle(MacHoverCardStyle())
            .disabled(!model.isReady(device))
            .accessibilityIdentifier("ivrato.home.printer.\(device.id)");
        }
    }

    ///
    /// Mac Home Workspace View - Desktop Device Card.
    ///
    /// - Since: 1.0.0
    ///
    private func desktopDeviceCard(
        _ device: DeviceDescriptor,
        action: LocalizedStringKey
    ) -> some View {
        let readiness = model.deviceReadiness(for: device);

        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                    .font(.title2)
                    .foregroundStyle(.tint);
                Spacer();
                Label(readiness.label.uppercased(), systemImage: readiness.symbol)
                    .font(.caption2.bold())
                    .foregroundStyle(readiness.color);
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(device.name)
                    .font(.title3.bold())
                    .foregroundStyle(.primary);
                Text(desktopDeviceSummary(device))
                    .font(.subheadline)
                    .foregroundStyle(.secondary);
            }

            Label(action, systemImage: "arrow.right.circle.fill")
                .font(.headline)
                .foregroundStyle(.tint);
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 176, maxHeight: 176, alignment: .topLeading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.secondary.opacity(0.12));
        }
        .contentShape(RoundedRectangle(cornerRadius: 16));
    }

    ///
    /// Mac Home Workspace View - Desktop Fact.
    ///
    /// - Since: 1.0.0
    ///
    private func desktopFact(value: String, label: LocalizedStringKey, symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 42, height: 42)
                .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 11));
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title3.bold().monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7);
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true);
            }
            Spacer(minLength: 0);
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.quaternary);
        };
    }

    ///
    /// Mac Home Workspace View - Desktop Device Summary.
    ///
    /// - Since: 1.0.0
    ///
    private func desktopDeviceSummary(_ device: DeviceDescriptor) -> String {
        let readiness = model.deviceReadiness(for: device);
        if let failureMessage = readiness.failureMessage {
            return failureMessage;
        }

        guard readiness == .ready else {
            return readiness.label;
        }

        if !device.capabilities.contains(.scanning) {
            return String(localized: "Ready to print", comment: "Printer status.");
        }

        if device.scanModes.isEmpty {
            return String(localized: "Uses the scanner's default resolution");
        }

        return device.scanModes.map(\.name).joined(separator: " · ");
    }
}
#endif

private extension DeviceReadinessState {
    ///
    /// Device Readiness State - Color.
    ///
    /// - Since: 1.0.0
    ///
    var color: Color {
        switch self {
            case .unavailable: do {
                return .secondary;
            }

            case .preparing: do {
                return .orange;
            }

            case .ready: do {
                return .green;
            }

            case .failed: do {
                return .red;
            }
        }
    }
}
