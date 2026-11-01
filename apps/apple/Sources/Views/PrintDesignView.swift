import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Print Design View.
///
/// Chooses hardware only when a design is ready to print. The selected adapter
/// supplies every physical dimension, material option, raster rule, and final
/// WYSIWYG preview.
///
/// - Since: 1.0.0
///
internal struct PrintDesignView: View {
    @ObservedObject internal var model: AppModel;
    internal let project: DesignProject;
    internal let imageData: Data?;
    internal let sourceImageExtension: String?;
    @State private var selectedDeviceKey: String;
    @State private var selectedAreaIdentifier: String;
    @State private var selectedMediaOptionIdentifier: String;
    @State private var renderedData: Data?;
    @State private var renderErrorMessage: String?;

    ///
    /// Print Design View - Constructor.
    ///
    /// Preserves an older saved destination as a convenience while allowing
    /// every design to choose another supported printer at print time.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        model: AppModel,
        project: DesignProject,
        imageData: Data?,
        sourceImageExtension: String?
    ) {
        self.model = model;
        self.project = project;
        self.imageData = imageData;
        self.sourceImageExtension = sourceImageExtension;

        if let deviceIdentifier = project.targetDeviceID,
           let adapterIdentifier = project.targetAdapterIdentifier {
            self._selectedDeviceKey = State(
                initialValue: Self.deviceKey(
                    deviceIdentifier: deviceIdentifier,
                    adapterIdentifier: adapterIdentifier
                )
            );
        } else {
            self._selectedDeviceKey = State(initialValue: "");
        }

        self._selectedAreaIdentifier = State(initialValue: project.printAreaID ?? "");
        self._selectedMediaOptionIdentifier = State(initialValue: project.mediaOptionID ?? "");
    }

    ///
    /// Print Design View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            MacStageLayout {
                desktopPreview;
            } inspector: {
                printForm;
            };
            #else
            printForm;
            #endif
        }
        .navigationTitle("Print Preview")
        .onAppear {
            model.clearStatus();
            selectAvailableDestination();
        }
        .task(id: renderIdentity) {
            await render();
        };
    }

    ///
    /// Print Design View - Print Form.
    ///
    /// - Since: 1.0.0
    ///
    private var printForm: some View {
        Form {
            Section("Destination") {
                if model.printReadyDevices.isEmpty {
                    ContentUnavailableView(
                        "No Printer Ready",
                        systemImage: "printer",
                        description: Text("Pair and power on a supported printer before printing this design.")
                    );
                } else {
                    Picker("Printer", selection: $selectedDeviceKey) {
                        ForEach(model.printReadyDevices) { device in
                            Text(device.name).tag(Self.deviceKey(for: device));
                        }
                    }
                    .onChange(of: selectedDeviceKey) { _, _ in
                        chooseFirstArea();
                    }
                    .accessibilityIdentifier("ivrato.print-preview.device");

                    Picker("Output", selection: $selectedAreaIdentifier) {
                        ForEach(selectedDevice?.printAreas ?? []) { area in
                            Text(outputOptionName(for: area))
                                .tag(area.id);
                        }
                    }
                    .onChange(of: selectedAreaIdentifier) { _, _ in
                        chooseDefaultMaterial();
                    }
                    .accessibilityIdentifier("ivrato.print-preview.area");

                    if let mediaLayout = selectedPrintArea?.mediaLayout,
                       !mediaLayout.options.isEmpty {
                        Picker("Material", selection: $selectedMediaOptionIdentifier) {
                            ForEach(mediaLayout.options) { option in
                                Text(option.name).tag(option.id);
                            }
                        }
                        .accessibilityIdentifier("ivrato.print-preview.material");
                    }
                }
            }

            Section("Exact Preview") {
                #if !os(macOS)
                if let previewImage {
                    PrintMediaPreviewView(
                        image: previewImage,
                        printArea: selectedPrintArea,
                        mediaOptionID: selectedMediaOptionIdentifier,
                        previewHeight: 260
                    );
                } else if renderErrorMessage == nil && selectedPrintArea != nil {
                    ProgressView("Preparing output…")
                        .frame(maxWidth: .infinity);
                }
                #endif

                if let selectedPrintArea {
                    LabeledContent(
                        "Output size",
                        value: dimensions(
                            width: selectedPrintArea.outputWidthMillimeters,
                            height: selectedPrintArea.outputHeightMillimeters
                        )
                    );
                    LabeledContent(
                        "Printable area",
                        value: dimensions(
                            width: selectedPrintArea.widthMillimeters,
                            height: selectedPrintArea.heightMillimeters
                        )
                    );

                    if let materialName = materialName(for: selectedPrintArea) {
                        LabeledContent("Material", value: materialName);
                    }

                    if let mediaLayout = selectedPrintArea.mediaLayout,
                       let alignmentNotice = mediaLayout.alignmentNotice {
                        Label(alignmentNotice, systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary);
                    }
                }

                Text(previewDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary);

                if let renderErrorMessage {
                    Label(renderErrorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red);
                }
            }

            Section("Print") {
                if let selectedDevice,
                   let preparedProject,
                   let renderedData {
                    Button {
                        Task {
                            await model.printDesign(
                                project: preparedProject,
                                renderedImageData: renderedData,
                                sourceImageData: imageData,
                                sourceImageExtension: sourceImageExtension,
                                on: selectedDevice
                            );
                        }
                    } label: {
                        Label(
                            selectedDevice.isSimulated ? "Run Demo Print" : "Print Design",
                            systemImage: "printer.fill"
                        )
                        .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.isWorking)
                    .accessibilityIdentifier("ivrato.print-preview.print");
                } else {
                    Text("Choose an available printer and output area to prepare the exact print preview.")
                        .foregroundStyle(.secondary);
                }
            }

            if model.isWorking {
                Section("Job Status") {
                    ProgressView();
                }
            } else if let statusMessage = model.statusMessage {
                Section("Job Status") {
                    Label(statusMessage, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green);
                }
            } else if let errorMessage = model.errorMessage {
                Section("Job Status") {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red);
                }
            }
        }
    }

    #if os(macOS)
    ///
    /// Print Design View - Desktop Preview.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopPreview: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Exact print preview")
                    .font(.title2.bold());
                Spacer();
                if let selectedPrintArea {
                    Text(dimensions(
                        width: selectedPrintArea.outputWidthMillimeters,
                        height: selectedPrintArea.outputHeightMillimeters
                    ))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary);
                }
            }

            Spacer(minLength: 12);

            if let previewImage {
                PrintMediaPreviewView(
                    image: previewImage,
                    printArea: selectedPrintArea,
                    mediaOptionID: selectedMediaOptionIdentifier,
                    previewHeight: 540
                );
            } else if renderErrorMessage == nil && selectedPrintArea != nil {
                ProgressView("Preparing output…")
                    .frame(maxWidth: .infinity, maxHeight: 540);
            } else {
                ContentUnavailableView(
                    model.printReadyDevices.isEmpty ? "No Printer Ready" : "Choose an Output",
                    systemImage: "printer"
                )
                .frame(maxWidth: .infinity, maxHeight: 540);
            }

            Spacer(minLength: 12);

            Text(previewDescription)
                .font(.caption)
                .foregroundStyle(.secondary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
    #endif

    ///
    /// Print Design View - Selected Device.
    ///
    /// - Since: 1.0.0
    ///
    private var selectedDevice: DeviceDescriptor? {
        return model.printReadyDevices.first { device in
            Self.deviceKey(for: device) == selectedDeviceKey;
        };
    }

    ///
    /// Print Design View - Declared Print Area.
    ///
    /// - Since: 1.0.0
    ///
    private var declaredPrintArea: PrintArea? {
        return selectedDevice?.printAreas.first { area in
            area.id == selectedAreaIdentifier;
        };
    }

    ///
    /// Print Design View - Selected Print Area.
    ///
    /// Resolves adaptive geometry from content while retaining adapter-owned
    /// bounds. Fixed areas remain byte-for-byte equivalent to their descriptor.
    ///
    /// - Since: 1.0.0
    ///
    private var selectedPrintArea: PrintArea? {
        guard let declaredPrintArea = declaredPrintArea else {
            return nil;
        }

        return PrintAreaResolver.resolve(
            declaredPrintArea,
            for: project,
            imageData: imageData
        );
    }

    ///
    /// Print Design View - Prepared Project.
    ///
    /// Applies device-owned geometry to a temporary print snapshot. The saved
    /// design remains device independent and can target other printers later.
    ///
    /// - Since: 1.0.0
    ///
    private var preparedProject: DesignProject? {
        guard let selectedDevice,
              let selectedPrintArea else {
            return nil;
        }

        var preparedProject = project;
        preparedProject.targetDeviceID = selectedDevice.id;
        preparedProject.targetAdapterIdentifier = selectedDevice.adapterIdentifier;
        preparedProject.printAreaID = selectedPrintArea.id;
        preparedProject.canvasWidthMillimeters = selectedPrintArea.widthMillimeters;
        preparedProject.canvasHeightMillimeters = selectedPrintArea.heightMillimeters;
        preparedProject.mediaOptionID = selectedMediaOptionIdentifier.isEmpty
            ? selectedPrintArea.mediaLayout?.defaultOptionID
            : selectedMediaOptionIdentifier;

        if selectedPrintArea.colorMode == .monochrome {
            preparedProject.textColor = DesignColor(red: 0, green: 0, blue: 0);
            preparedProject.backgroundColor = DesignColor(red: 1, green: 1, blue: 1);
        }

        return preparedProject;
    }

    ///
    /// Print Design View - Render Identity.
    ///
    /// - Since: 1.0.0
    ///
    private var renderIdentity: String {
        let width = selectedPrintArea?.widthMillimeters ?? 0;
        return "\(selectedDeviceKey)|\(selectedAreaIdentifier)|\(selectedMediaOptionIdentifier)|\(width)";
    }

    ///
    /// Print Design View - Preview Description.
    ///
    /// - Since: 1.0.0
    ///
    private var previewDescription: String {
        guard let selectedPrintArea else {
            return String(localized: "Physical size and output restrictions come from the printer selected here.");
        }

        if selectedPrintArea.colorMode == .monochrome {
            return String(localized: "Exact prepared dots are shown in black on the selected material.");
        }

        return String(localized: "The exact adapter-prepared image shown here will be printed.");
    }

    ///
    /// Print Design View - Preview Image.
    ///
    /// - Since: 1.0.0
    ///
    private var previewImage: CGImage? {
        guard let renderedData,
              let source = CGImageSourceCreateWithData(renderedData as CFData, nil) else {
            return nil;
        }

        return CGImageSourceCreateImageAtIndex(source, 0, nil);
    }

    ///
    /// Print Design View - Render.
    ///
    /// - Since: 1.0.0
    ///
    private func render() async {
        renderedData = nil;
        renderErrorMessage = nil;

        guard let selectedDevice,
              let selectedPrintArea,
              let preparedProject else {
            return;
        }

        do {
            let imageData = imageData;
            let pixelsPerMillimeter = selectedPrintArea.renderPixelsPerMillimeter;
            let sourceData = try await Task.detached(priority: .userInitiated) {
                return try DesignRasterizer.render(
                    project: preparedProject,
                    imageData: imageData,
                    pixelsPerMillimeter: pixelsPerMillimeter
                );
            }.value;
            let preparation = try await model.preparePrintDesign(
                project: preparedProject,
                renderedImageData: sourceData,
                on: selectedDevice
            );
            renderedData = preparation.imageData;
        } catch is CancellationError {
            return;
        } catch {
            renderErrorMessage = error.localizedDescription;
        }
    }

    ///
    /// Print Design View - Select Available Destination.
    ///
    /// - Since: 1.0.0
    ///
    private func selectAvailableDestination() {
        if selectedDevice == nil,
           let firstDevice = model.printReadyDevices.first {
            selectedDeviceKey = Self.deviceKey(for: firstDevice);
        }

        if selectedPrintArea == nil {
            chooseFirstArea();
        } else {
            chooseDefaultMaterialIfNeeded();
        }
    }

    ///
    /// Print Design View - Choose First Area.
    ///
    /// - Since: 1.0.0
    ///
    private func chooseFirstArea() {
        selectedAreaIdentifier = selectedDevice?.printAreas.first?.id ?? "";
        chooseDefaultMaterial();
    }

    ///
    /// Print Design View - Choose Default Material.
    ///
    /// - Since: 1.0.0
    ///
    private func chooseDefaultMaterial() {
        selectedMediaOptionIdentifier = selectedPrintArea?.mediaLayout?.defaultOptionID
            ?? selectedPrintArea?.mediaLayout?.options.first?.id
            ?? "";
    }

    ///
    /// Print Design View - Choose Default Material If Needed.
    ///
    /// - Since: 1.0.0
    ///
    private func chooseDefaultMaterialIfNeeded() {
        guard let mediaLayout = selectedPrintArea?.mediaLayout else {
            selectedMediaOptionIdentifier = "";
            return;
        }

        guard mediaLayout.options.contains(where: { option in
            option.id == selectedMediaOptionIdentifier;
        }) else {
            chooseDefaultMaterial();
            return;
        }
    }

    ///
    /// Print Design View - Dimensions.
    ///
    /// - Since: 1.0.0
    ///
    private func dimensions(width: Double, height: Double) -> String {
        return String(localized: "\(width.formatted()) × \(height.formatted()) mm");
    }

    ///
    /// Print Design View - Output Option Name.
    ///
    /// Adaptive areas describe their automatic range without presenting either
    /// endpoint as a user-selectable custom size.
    ///
    /// - Parameter printArea: Adapter-declared area.
    /// - Returns: Picker title.
    ///
    /// - Since: 1.0.0
    ///
    private func outputOptionName(for printArea: PrintArea) -> String {
        guard let widthRange = printArea.widthRange else {
            return "\(printArea.name) · \(dimensions(width: printArea.outputWidthMillimeters, height: printArea.outputHeightMillimeters))";
        }

        let minimumOutputWidth = printArea.mediaLayout.map { mediaLayout in
            widthRange.minimumMillimeters
                + mediaLayout.leadingMarginMillimeters
                + mediaLayout.trailingMarginMillimeters;
        } ?? widthRange.minimumMillimeters;
        let maximumOutputWidth = printArea.mediaLayout.map { mediaLayout in
            widthRange.maximumMillimeters
                + mediaLayout.leadingMarginMillimeters
                + mediaLayout.trailingMarginMillimeters;
        } ?? widthRange.maximumMillimeters;

        return String(
            localized: "\(printArea.name) · automatic \(minimumOutputWidth.formatted())–\(maximumOutputWidth.formatted()) mm",
            comment: "Print output choice whose width adapts to the design. The placeholders are the print area name and the minimum and maximum widths."
        );
    }

    ///
    /// Print Design View - Material Name.
    ///
    /// - Since: 1.0.0
    ///
    private func materialName(for printArea: PrintArea) -> String? {
        return printArea.mediaLayout?.option(id: selectedMediaOptionIdentifier)?.name;
    }

    ///
    /// Print Design View - Device Key.
    ///
    /// - Since: 1.0.0
    ///
    private static func deviceKey(for device: DeviceDescriptor) -> String {
        return deviceKey(
            deviceIdentifier: device.id,
            adapterIdentifier: device.adapterIdentifier
        );
    }

    ///
    /// Print Design View - Device Key Components.
    ///
    /// - Since: 1.0.0
    ///
    private static func deviceKey(
        deviceIdentifier: String,
        adapterIdentifier: String
    ) -> String {
        return "\(adapterIdentifier)|\(deviceIdentifier)";
    }
}
