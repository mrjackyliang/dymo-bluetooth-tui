import IvratoCore;
import SwiftUI;

///
/// Devices View.
///
/// Shows the user's saved printers and scanners on iPhone and iPad.
/// Discovery choices live in a separate pairing sheet.
///
/// - Since: 1.0.0
///
internal struct DevicesView: View {
    @ObservedObject internal var model: AppModel;
    @State private var isPairingPresented: Bool = false;

    ///
    /// Devices View - Body.
    ///
    /// Starts with a clear pairing action and lists only added devices.
    /// Native navigation opens the selected device's usable actions.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if model.pairedDevices.isEmpty {
                        emptyState;
                    } else {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Your devices")
                                .font(.title2.bold());
                            Text("Printers and scanners you've added to Ivrato.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary);
                        }

                        ForEach(model.pairedDevices) { device in
                            NavigationLink {
                                DeviceDetailView(model: model, device: device);
                            } label: {
                                deviceCard(device);
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ivrato.devices.device.\(device.id)");
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity);
            }
            .background(Color.secondary.opacity(0.05))
            .navigationTitle("Devices")
            .toolbar {
                Button {
                    isPairingPresented = true;
                } label: {
                    Label("Pair a Device", systemImage: "plus");
                }
                .accessibilityIdentifier("ivrato.devices.pair");
            }
            .sheet(isPresented: $isPairingPresented) {
                PairDeviceView(model: model);
            };
        }
    }

    ///
    /// Devices View - Empty State.
    ///
    /// Invites the first device association without showing transport
    /// categories as though they were devices.
    ///
    /// - Since: 1.0.0
    ///
    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "printer.and.paper")
                .font(.system(size: 44, weight: .ultraLight))
                .foregroundStyle(.tint)
                .frame(width: 90, height: 90)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 24));

            Text("Add your first device")
                .font(.title2.bold());

            Text("Pair a printer or scanner to use it in Ivrato. You can also add a demo to explore the app.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center);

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
        .frame(maxWidth: .infinity, minHeight: 330)
        .padding(24)
        .background(.background, in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(.quaternary);
        };
    }

    ///
    /// Devices View - Device Card.
    ///
    /// Identifies an added device, its capabilities, and live availability.
    /// Simulations remain clearly labeled after being added.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceCard(_ device: DeviceDescriptor) -> some View {
        let readiness = model.deviceReadiness(for: device);

        return HStack(alignment: .center, spacing: 14) {
            Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 50, height: 50)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 13));

            VStack(alignment: .leading, spacing: 6) {
                Text(device.name)
                    .font(.headline)
                    .foregroundStyle(.primary);

                ForEach(device.identityFields) { identityField in
                    Text("\(identityField.label): \(identityField.value)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary);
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

                Text(device.isSimulated && readiness == .ready ? String(localized: "Demo ready", comment: "Sample device status.") : readiness.label)
                    .font(.caption)
                    .foregroundStyle(readinessColor(readiness));

                if let failureMessage = readiness.failureMessage {
                    Text(failureMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2);
                }
            }

            Spacer(minLength: 0);

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.tertiary);
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.quaternary);
        };
    }

    ///
    /// Devices View - Readiness Color.
    ///
    /// - Parameter readiness: Device readiness state.
    /// - Returns: Status color.
    ///
    /// - Since: 1.0.0
    ///
    private func readinessColor(_ readiness: DeviceReadinessState) -> Color {
        switch readiness {
            case .unavailable: do {
                return .secondary;
            }

            case .preparing: do {
                return .orange;
            }

            case .ready: do {
                return .accentColor;
            }

            case .failed: do {
                return .red;
            }
        }
    }
}
