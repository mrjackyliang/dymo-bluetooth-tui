import IvratoCore;
import SwiftUI;

///
/// Pair Device View.
///
/// Lists devices reported by adapters before they join the user's device list.
/// Opening the screen explicitly starts Bluetooth discovery when supported.
///
/// - Since: 1.0.0
///
internal struct PairDeviceView: View {
    @ObservedObject internal var model: AppModel;
    @Environment(\.dismiss) private var dismiss;

    ///
    /// Pair Device View - Body.
    ///
    /// Separates actual hardware discovery from optional sample devices.
    /// Adding a sample is a local association, never a Bluetooth pairing.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Add a printer or scanner")
                            .font(.title2.bold());
                        Text("Choose a device for Ivrato to remember. You can remove it later from its details.")
                            .foregroundStyle(.secondary);
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Nearby devices")
                            .font(.headline);

                        if model.isDiscoveringDevices {
                            HStack(spacing: 12) {
                                ProgressView();
                                Text("Searching nearby devices…")
                                    .font(.subheadline.weight(.medium));
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16));
                        } else if physicalCandidates.isEmpty {
                            VStack(alignment: .leading, spacing: 9) {
                                Label("No new supported devices found", systemImage: "antenna.radiowaves.left.and.right")
                                    .font(.subheadline.weight(.semibold));
                                Text("Turn on a supported device, keep it nearby, and search again.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary);
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16));
                        } else {
                            ForEach(physicalCandidates) { device in
                                candidateRow(device);
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Try a demo")
                            .font(.headline);
                        Text("Sample devices let you explore printing and scanning without hardware.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);

                        if demoCandidates.isEmpty {
                            Label("All demo devices are already in your list.", systemImage: "checkmark.circle")
                                .font(.subheadline)
                                .foregroundStyle(.secondary);
                        } else {
                            ForEach(demoCandidates) { device in
                                candidateRow(device);
                            }
                        }
                    }

                    if !model.discoveryReport.failures.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Discovery issues")
                                .font(.headline);
                            ForEach(model.discoveryReport.failures, id: \.adapterIdentifier) { failure in
                                Label("\(failure.adapterIdentifier): \(failure.message)", systemImage: "exclamationmark.triangle")
                                    .font(.subheadline)
                                    .foregroundStyle(.orange);
                            }
                        }
                    }
                }
                .frame(maxWidth: 620, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity);
            }
            .navigationTitle("Pair a Device")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss();
                    };
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task {
                            await model.refreshDevices();
                        }
                    } label: {
                        Label("Search Again", systemImage: "arrow.clockwise");
                    }
                    .disabled(model.isDiscoveringDevices);
                }
            };
        }
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 470)
        #endif
        .task {
            await model.refreshDevices();
        };
    }

    ///
    /// Pair Device View - Physical Candidates.
    ///
    /// Only devices not already saved can appear as new hardware choices.
    /// User-initiated adapters supply nearby supported hardware after a scan.
    ///
    /// - Since: 1.0.0
    ///
    private var physicalCandidates: [DeviceDescriptor] {
        return model.discoveryReport.devices.filter { device in
            !device.isSimulated && !model.isPaired(device)
        };
    }

    ///
    /// Pair Device View - Demo Candidates.
    ///
    /// Samples have their own section and never imply nearby hardware.
    /// Saved samples disappear here and appear in the main device list.
    ///
    /// - Since: 1.0.0
    ///
    private var demoCandidates: [DeviceDescriptor] {
        return model.discoveryReport.devices.filter { device in
            device.isSimulated && !model.isPaired(device)
        };
    }

    ///
    /// Pair Device View - Candidate Row.
    ///
    /// Adds the selected adapter result to the local list and closes the sheet.
    /// Its adapter retains transport ownership for later device operations.
    ///
    /// - Since: 1.0.0
    ///
    private func candidateRow(_ device: DeviceDescriptor) -> some View {
        HStack(spacing: 14) {
            Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 46, height: 46)
                .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 12));

            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline);
                Text(device.isSimulated ? "Sample device" : "Available device")
                    .font(.caption)
                    .foregroundStyle(.secondary);
                ForEach(device.identityFields) { identityField in
                    Text("\(identityField.label): \(identityField.value)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary);
                }
            }

            Spacer(minLength: 8);

            Button(device.isSimulated ? "Add Demo" : "Add Device") {
                Task {
                    await model.pairDevice(device);
                    dismiss();
                }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("ivrato.pair.add.\(device.id)");
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.quaternary);
        };
    }
}
