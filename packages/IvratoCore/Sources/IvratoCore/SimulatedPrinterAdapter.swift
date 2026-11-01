import Foundation;
import ImageIO;

///
/// Simulated Printer Adapter.
///
/// Provides a discoverable printer for exercising the shared job flow.
/// It never sends data to physical hardware.
///
/// - Since: 1.0.0
///
public struct SimulatedPrinterAdapter: PrintingDeviceAdapter {
    public let identifier: String = "ivrato.simulated.printer";
    private static let demoPrintAreas = [
        PrintArea(
            id: "demo-label",
            name: String(localized: "Demo label", bundle: .module, comment: "Print area name on the sample printer."),
            widthMillimeters: 90,
            heightMillimeters: 30,
            defaultDesignCategory: .label
        ),
        PrintArea(
            id: "demo-photo",
            name: String(localized: "Demo photo", bundle: .module, comment: "Print area name on the sample printer."),
            widthMillimeters: 150,
            heightMillimeters: 100,
            defaultDesignCategory: .image
        ),
    ];

    ///
    /// Simulated Printer Adapter - Constructor.
    ///
    /// Creates the fixed demonstration printer.
    /// The app can include it while physical adapters are unfinished.
    ///
    /// - Since: 1.0.0
    ///
    public init() {}

    ///
    /// Simulated Printer Adapter - Discover.
    ///
    /// Returns one labeled demonstration device.
    /// The descriptor keeps simulation visible to the UI.
    ///
    /// - Returns: A single simulated printer.
    ///
    /// - Since: 1.0.0
    ///
    public func discover() async throws -> [DeviceDescriptor] {
        return [DeviceDescriptor(
            id: "ivrato.simulated.printer.one",
            name: "Demo Printer",
            adapterIdentifier: identifier,
            capabilities: [.printing],
            isSimulated: true,
            printAreas: Self.demoPrintAreas
        )];
    }

    ///
    /// Simulated Printer Adapter - Prepare Print.
    ///
    /// Returns rendered image bytes unchanged after applying demo area checks.
    /// The simulation has no device raster conversion of its own.
    ///
    /// - Parameters:
    ///   - request: Content to prepare.
    ///   - device: Demonstration printer.
    /// - Returns: Original rendered image artifact.
    /// - Throws: An invalid destination, content, or print-area error.
    ///
    /// - Since: 1.0.0
    ///
    public func preparePrint(
        _ request: PrintJobRequest,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation {
        try validate(request, on: device);

        switch request.content {
            case .text: do {
                throw DeviceOperationError.invalidPrintImage;
            }

            case .image(let imageData, let fileExtension): do {
                return PrintJobPreparation(imageData: imageData, fileExtension: fileExtension);
            }
        }
    }

    ///
    /// Simulated Printer Adapter - Print.
    ///
    /// Checks the destination and text or image, then completes a sample job.
    /// It gives the UI a real asynchronous operation without hardware.
    ///
    /// - Parameters:
    ///   - request: Content to simulate printing.
    ///   - device: Demonstration printer.
    /// - Throws: An invalid destination or empty content error.
    ///
    /// - Since: 1.0.0
    ///
    public func print(_ request: PrintJobRequest, on device: DeviceDescriptor) async throws {
        try validate(request, on: device);

        try await Task.sleep(nanoseconds: 250_000_000);
    }

    ///
    /// Simulated Printer Adapter - Validate.
    ///
    /// Applies the same demo checks to preparation and asynchronous printing.
    /// Keeping one path prevents preview and submission from drifting apart.
    ///
    /// - Parameters:
    ///   - request: Content to validate.
    ///   - device: Demonstration printer.
    /// - Throws: An invalid destination, content, or print-area error.
    ///
    /// - Since: 1.0.0
    ///
    private func validate(_ request: PrintJobRequest, on device: DeviceDescriptor) throws {
        guard device.id == "ivrato.simulated.printer.one" else {
            throw DeviceOperationError.unknownDevice;
        }

        switch request.content {
            case .text(let text): do {
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw DeviceOperationError.emptyPrintContent;
                }
            }

            case .image(let imageData, _): do {
                guard let width = request.canvasWidthMillimeters,
                      let height = request.canvasHeightMillimeters,
                      Self.demoPrintAreas.contains(where: {
                          $0.widthMillimeters == width && $0.heightMillimeters == height
                      }) else {
                    throw DeviceOperationError.unsupportedPrintArea;
                }

                guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
                      CGImageSourceCreateImageAtIndex(source, 0, nil) != nil else {
                    throw DeviceOperationError.invalidPrintImage;
                }
            }
        }
    }
}
