import Foundation;

///
/// Print Job Content.
///
/// Carries either plain text or a rendered image through the shared job path.
/// Adapters can reject formats they do not support without brand checks in UI.
///
/// - Since: 1.0.0
///
public enum PrintJobContent: Sendable {
    case text(String);
    case image(Data, fileExtension: String);
}

///
/// Print Job Request.
///
/// Holds printable content independently of a printer protocol.
/// The library preserves the submitted artifact after adapter completion.
///
/// - Since: 1.0.0
///
public struct PrintJobRequest: Sendable {
    public let title: String;
    public let content: PrintJobContent;
    public let designCategory: DesignCategory?;
    public let canvasWidthMillimeters: Double?;
    public let canvasHeightMillimeters: Double?;

    ///
    /// Print Job Request - Constructor.
    ///
    /// Provides a title and plain text for the original demo workflow.
    /// Device adapters may render text according to their own media.
    ///
    /// - Parameters:
    ///   - title: Name shown in the library.
    ///   - text: Printable content.
    ///
    /// - Since: 1.0.0
    ///
    public init(title: String, text: String) {
        self.title = title;
        self.content = .text(text);
        self.designCategory = nil;
        self.canvasWidthMillimeters = nil;
        self.canvasHeightMillimeters = nil;
    }

    ///
    /// Print Job Request - Image Constructor.
    ///
    /// Sends a rendered design with the file type adapters need to inspect.
    /// The saved artifact is the exact image submitted to the printer adapter.
    /// Canvas metadata comes from a selected printer area for new designs.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        title: String,
        imageData: Data,
        fileExtension: String,
        designCategory: DesignCategory? = nil,
        canvasWidthMillimeters: Double? = nil,
        canvasHeightMillimeters: Double? = nil
    ) {
        self.title = title;
        self.content = .image(imageData, fileExtension: fileExtension);
        self.designCategory = designCategory;
        self.canvasWidthMillimeters = canvasWidthMillimeters;
        self.canvasHeightMillimeters = canvasHeightMillimeters;
    }
}

///
/// Print Job Preparation.
///
/// Carries the exact adapter-prepared artifact shown before printing.
/// The same bytes can be submitted and preserved in the local library.
///
/// - Since: 1.0.0
///
public struct PrintJobPreparation: Sendable {
    public let imageData: Data;
    public let fileExtension: String;

    ///
    /// Print Job Preparation - Constructor.
    ///
    /// Keeps prepared preview bytes paired with their encoded image type.
    /// Printer adapters must return content matching their physical raster.
    ///
    /// - Parameters:
    ///   - imageData: Exact prepared preview image bytes.
    ///   - fileExtension: Extension matching the encoded image.
    ///
    /// - Since: 1.0.0
    ///
    public init(imageData: Data, fileExtension: String) {
        self.imageData = imageData;
        self.fileExtension = fileExtension;
    }
}

///
/// Scan Job Result.
///
/// Carries the original image bytes produced by a scanner adapter.
/// The library saves them without replacing or editing the original.
///
/// - Since: 1.0.0
///
public struct ScanJobResult: Sendable {
    public let imageData: Data;
    public let fileExtension: String;

    ///
    /// Scan Job Result - Constructor.
    ///
    /// Keeps image bytes and the matching extension together.
    /// The library uses them when it creates an artifact.
    ///
    /// - Parameters:
    ///   - imageData: Original encoded image.
    ///   - fileExtension: Extension for the encoded image.
    ///
    /// - Since: 1.0.0
    ///
    public init(imageData: Data, fileExtension: String) {
        self.imageData = imageData;
        self.fileExtension = fileExtension;
    }
}
