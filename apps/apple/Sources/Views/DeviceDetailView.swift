import IvratoCore;
import SwiftUI;

///
/// Device Detail View.
///
/// Exposes only the actions reported by a device descriptor.
/// The first adapters exercise print and scan jobs without hardware.
///
/// - Since: 1.0.0
///
internal struct DeviceDetailView: View {
    @ObservedObject internal var model: AppModel;
    internal let device: DeviceDescriptor;
    @Environment(\.dismiss) private var dismiss;

    ///
    /// Device Detail View - Body.
    ///
    /// Gives Mac a device stage with actions in an inspector.
    /// Completion and errors remain visible on both platforms.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            MacStageLayout(stageBackground: Color(nsColor: .windowBackgroundColor)) {
                desktopDevice;
            } inspector: {
                desktopActions;
            };
            #else
            mobileDevice;
            #endif
        }
        .navigationTitle(detailNavigationTitle)
        .toolbar {
            Menu {
                Button("Forget Device", systemImage: "minus.circle", role: .destructive) {
                    Task {
                        let didForget = await model.forgetDevice(device);
                        if didForget {
                            dismiss();
                        }
                    }
                }
                .disabled(model.isWorking);
            } label: {
                Label("Device Options", systemImage: "ellipsis.circle");
            };
        }
        .onAppear {
            model.clearStatus();
        };
    }

    ///
    /// Device Detail View - Calibration Controls.
    ///
    /// Presents the shared two-step workflow while the adapter owns material
    /// detection, revalidation, and every device-specific command.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var calibrationControls: some View {
        switch model.calibrationState(for: device) {
            case .idle:
                Group {
                    Text("Ivrato prepares the device and waits for its calibration material. Nothing moves until you confirm the detected material is ready.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary);

                    Button {
                        Task {
                            await model.calibrate(on: device);
                        }
                    } label: {
                        Label("Prepare Calibration", systemImage: "scope")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.isWorking || !model.isReady(device));
                }

            case .preparing:
                Group {
                    ProgressView("Preparing the device…");
                }

            case .waitingForSheet:
                Group {
                    ProgressView("Waiting for calibration material…");

                    if calibrationRequiresSheet {
                        Text("Insert the original calibration sheet. Ivrato will detect it and keep it still until you choose Start Calibration.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);
                    }
                }

            case .readyForConfirmation:
                Group {
                    Label("Calibration sheet detected", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green);
                    Text("Check that the sheet is straight and your hands are clear. It will begin moving after you choose Start Calibration.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary);

                    Button {
                        Task {
                            await model.confirmCalibrationStart(on: device);
                        }
                    } label: {
                        Label("Start Calibration", systemImage: "play.fill")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large);
                }

            case .calibrating:
                Group {
                    ProgressView("Calibrating…");
                    Text("Keep the scanner powered on and let the calibration material exit completely.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary);
                }

            case .completed:
                Group {
                    Label("Calibration complete", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green);

                    Button {
                        Task {
                            await model.calibrate(on: device);
                        }
                    } label: {
                        Label("Calibrate Again", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(model.isWorking || !model.isReady(device));
                }
        }
    }

    ///
    /// Device Detail View - Calibration Requires Sheet.
    ///
    /// Converts device-neutral requirements into the relevant preparation copy.
    ///
    /// - Since: 1.0.0
    ///
    private var calibrationRequiresSheet: Bool {
        guard let requirements = model.calibrationRequirements(for: device) else {
            return false;
        }

        return requirements.requiredMaterials.contains(.calibrationSheet);
    }

    ///
    /// Device Detail View - Detail Navigation Title.
    ///
    /// Keeps Ivrato in the Mac toolbar while the stage names the device.
    /// iOS continues to identify the selected device in navigation.
    ///
    /// - Since: 1.0.0
    ///
    private var detailNavigationTitle: String {
        #if os(macOS)
        return "Ivrato";
        #else
        return device.name;
        #endif
    }

    #if os(iOS)
    ///
    /// Device Detail View - Mobile Device.
    ///
    /// Presents device identity and available workflows as touch-sized cards.
    /// The page keeps SwiftUI navigation and text controls on iPhone and iPad.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileDevice: some View {
        let readiness = model.deviceReadiness(for: device);

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 14) {
                    Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.tint)
                        .frame(width: 68, height: 68)
                        .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 18));

                    VStack(alignment: .leading, spacing: 5) {
                        Text(device.isSimulated ? "SIMULATED DEVICE" : "PHYSICAL DEVICE")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary);
                        if readiness == .ready {
                            Text(device.isSimulated ? "Ready for a demo" : "Device discovered")
                                .font(.title3.bold());
                        } else {
                            Text(readiness.label)
                                .font(.title3.bold());
                        }
                        if let failureMessage = readiness.failureMessage {
                            Text(failureMessage)
                                .font(.caption)
                                .foregroundStyle(.red);
                        }
                        Text(mobileCapabilitySummary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary);
                        ForEach(device.identityFields) { identityField in
                            Text("\(identityField.label): \(identityField.value)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary);
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));

                if device.capabilities.contains(.printing) && device.isSimulated {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Text-only demo print", systemImage: "printer")
                            .font(.headline);

                        TextField("Job name", text: $model.printTitle)
                            .textFieldStyle(.roundedBorder);

                        Text("Text to save")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary);
                        TextEditor(text: $model.printText)
                            .frame(height: 110)
                            .padding(5)
                            .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10)
                                    .strokeBorder(.quaternary);
                            };

                        Label("No label size or output layout is saved. Use Create for a rendered design preview.", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary);

                        Button {
                            Task {
                                await model.print(on: device);
                            }
                        } label: {
                            Label("Run Demo Print", systemImage: "printer.fill")
                                .frame(maxWidth: .infinity);
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(model.isWorking || !model.isReady(device));
                    }
                    .mobileDeviceCard();
                } else if device.capabilities.contains(.printing) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Ready for designs", systemImage: "printer")
                            .font(.headline);
                        Text("Open Create to make a label using this printer's calibrated output. Ivrato shows the exact prepared pixels before printing.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);

                        ForEach(device.printAreas) { area in
                            LabeledContent(
                                area.name,
                                value: String(localized: "\(area.outputWidthMillimeters.formatted()) × \(area.outputHeightMillimeters.formatted()) mm")
                            )
                            .font(.caption);
                        }
                    }
                    .mobileDeviceCard();
                }

                if device.capabilities.contains(.scanning) {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Scan", systemImage: "scanner")
                            .font(.headline);

                        Text("Choose resolution, category, and manual or automatic scanning in the scan dialog.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);

                        Button {
                            model.openScanDialog(for: device);
                        } label: {
                            Label("Open Scan", systemImage: "scanner")
                                .frame(maxWidth: .infinity);
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("ivrato.device.scan")
                        .disabled(model.isWorking || !model.isReady(device));
                    }
                    .mobileDeviceCard();
                }

                if device.capabilities.contains(.calibration) {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Calibration", systemImage: "scope")
                            .font(.headline);
                        calibrationControls;
                    }
                    .mobileDeviceCard();
                }

                if model.calibrationState(for: device) == .idle {
                    if model.isWorking {
                        ProgressView("Working…")
                            .mobileDeviceCard();
                    } else if let statusMessage = model.statusMessage {
                        Label(statusMessage, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .mobileDeviceCard();
                    } else if let errorMessage = model.errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                            .mobileDeviceCard();
                    }
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(18)
            .frame(maxWidth: .infinity);
        }
        .background(Color.secondary.opacity(0.05));
    }

    ///
    /// Device Detail View - Mobile Capability Summary.
    ///
    /// Reads capabilities from the descriptor rather than a device brand.
    /// The same header works when later adapters add combined devices.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileCapabilitySummary: String {
        if device.capabilities.contains(.printing) && device.capabilities.contains(.scanning) {
            return String(localized: "Print and scan", comment: "Summary of what a device can do.");
        }

        if device.capabilities.contains(.scanning) {
            return String(localized: "Scan", comment: "Scanning, as an action or a device capability.");
        }

        if device.capabilities.contains(.printing) {
            return String(localized: "Print", comment: "Printing, as an action or a device capability.");
        }

        return String(localized: "No actions", comment: "Summary of what a device can do.");
    }
    #endif

    #if os(macOS)
    ///
    /// Device Detail View - Desktop Actions.
    ///
    /// Makes each available demo workflow clear in the Mac inspector.
    /// Inputs and status use the same model actions as the iOS cards.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopActions: some View {
        MacDetailInspector(
            title: "Device actions",
            subtitle: device.isSimulated ? "Try this device in simulation." : "Available device controls."
        ) {
            if device.capabilities.contains(.printing) && device.isSimulated {
                MacDetailSection(title: "Text-only demo print") {
                    Text("Job name")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary);
                    TextField("Job name", text: $model.printTitle)
                        .textFieldStyle(.roundedBorder);

                    Text("Text to save")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary);
                    TextEditor(text: $model.printText)
                        .frame(height: 118)
                        .background(Color(nsColor: .textBackgroundColor))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(.quaternary);
                        };

                    Text("No label size or output layout is saved. Use Create for a sized, rendered design preview.")
                        .font(.caption)
                        .foregroundStyle(.secondary);

                    Button {
                        Task {
                            await model.print(on: device);
                        }
                    } label: {
                        Label("Run Demo Print", systemImage: "printer.fill")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.isWorking || !model.isReady(device));
                }
            } else if device.capabilities.contains(.printing) {
                MacDetailSection(title: "Printing") {
                    Label("Create a design with this printer's calibrated output, then confirm the exact prepared preview before printing.", systemImage: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary);

                    ForEach(device.printAreas) { area in
                        LabeledContent(
                            area.name,
                            value: String(localized: "\(area.outputWidthMillimeters.formatted()) × \(area.outputHeightMillimeters.formatted()) mm")
                        )
                        .font(.caption);
                    }
                }
            }

            if device.capabilities.contains(.scanning) {
                MacDetailSection(title: "Scan") {
                    Text("Choose resolution, category, and manual or automatic scanning in the scan dialog.")
                        .font(.caption)
                        .foregroundStyle(.secondary);

                    Button {
                        model.openScanDialog(for: device);
                    } label: {
                        Label("Open Scan", systemImage: "scanner")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("ivrato.device.scan")
                    .disabled(model.isWorking || !model.isReady(device));
                }
            }

            if device.capabilities.contains(.calibration) {
                MacDetailSection(title: "Calibration") {
                    calibrationControls;
                }
            }

            if model.calibrationState(for: device) == .idle {
                if model.isWorking {
                    MacDetailSection(title: "Job status") {
                        ProgressView("Working…");
                    }
                } else if let statusMessage = model.statusMessage {
                    MacDetailSection(title: "Job status") {
                        Label(statusMessage, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green);
                    }
                } else if let errorMessage = model.errorMessage {
                    MacDetailSection(title: "Job status") {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red);
                    }
                }
            }
        };
    }

    ///
    /// Device Detail View - Desktop Device.
    ///
    /// Shows device identity, capabilities, and availability on the stage.
    /// The illustration communicates device type without implying output size.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopDevice: some View {
        let readiness = model.deviceReadiness(for: device);

        return VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("DEVICE")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary);
                Text(device.name)
                    .font(.largeTitle.bold());
                Text(device.isSimulated ? "A sample device for trying Ivrato's workflows." : "Discovered device and supported actions.")
                    .foregroundStyle(.secondary);
            }

            ZStack {
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color.accentColor.opacity(0.07));

                VStack(spacing: 18) {
                    Image(systemName: device.capabilities.contains(.scanning) ? "scanner" : "printer")
                        .font(.system(size: 76, weight: .ultraLight))
                        .foregroundStyle(.tint);

                    if readiness == .ready {
                        Text(device.isSimulated ? "Ready for a demo" : "Device discovered")
                            .font(.title2.bold());

                        Text(device.isSimulated ? "Choose an action in the panel to the right." : "Available actions appear in the panel to the right.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary);
                    } else {
                        Text(readiness.label)
                            .font(.title2.bold());

                        Text(readiness.failureMessage
                            ?? String(localized: "Reconnect it or choose Forget Device from the toolbar."))
                            .font(.subheadline)
                            .foregroundStyle(readiness.isFailure ? Color.red : Color.secondary);
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 290)
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(Color.accentColor.opacity(0.12));
            };

            HStack(spacing: 14) {
                desktopInfoCard(
                    title: String(localized: "Source", comment: "Whether a device or Library item is physical or simulated."),
                    detail: device.isSimulated ? String(localized: "In-app simulation") : String(localized: "Physical device"),
                    symbol: device.isSimulated ? "sparkles" : "cable.connector"
                );
                desktopInfoCard(
                    title: String(localized: "Capabilities"),
                    detail: capabilitySummary,
                    symbol: "square.stack.3d.up"
                );
            }

            if !device.identityFields.isEmpty {
                HStack(spacing: 14) {
                    ForEach(device.identityFields) { identityField in
                        desktopInfoCard(
                            title: identityField.label,
                            detail: identityField.value,
                            symbol: "number"
                        );
                    }
                }
            }

            Spacer(minLength: 0);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading);
    }

    ///
    /// Device Detail View - Desktop Info Card.
    ///
    /// Displays a short device fact beneath the main device illustration.
    /// It remains descriptive rather than suggesting a physical print area.
    ///
    /// - Since: 1.0.0
    ///
    private func desktopInfoCard(title: String, detail: String, symbol: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.tint);
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary);
                Text(detail)
                    .font(.subheadline.weight(.medium));
            }
            Spacer(minLength: 0);
        }
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.quaternary);
        };
    }

    ///
    /// Device Detail View - Capability Summary.
    ///
    /// Names only the operations declared by this device descriptor.
    /// Future adapters can add capabilities without changing this layout.
    ///
    /// - Since: 1.0.0
    ///
    private var capabilitySummary: String {
        if device.capabilities.contains(.printing) && device.capabilities.contains(.scanning) {
            return String(localized: "Print and scan", comment: "Summary of what a device can do.");
        }

        if device.capabilities.contains(.scanning) {
            return String(localized: "Scan", comment: "Scanning, as an action or a device capability.");
        }

        if device.capabilities.contains(.printing) {
            return String(localized: "Print", comment: "Printing, as an action or a device capability.");
        }

        return String(localized: "No actions", comment: "Summary of what a device can do.");
    }
    #endif
}

#if os(iOS)
///
/// Mobile Device Card Style.
///
/// Gives device controls and status a consistent touch-friendly surface.
/// The styling remains local to this iOS detail screen.
///
/// - Since: 1.0.0
///
extension View {
    ///
    /// Mobile Device Card Style - Mobile Device Card.
    ///
    /// Adds shared padding and shape without changing the wrapped control.
    /// Native text, button, and progress interactions stay intact.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func mobileDeviceCard() -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(.background, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(.quaternary);
            };
    }
}
#endif
