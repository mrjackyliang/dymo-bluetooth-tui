import Foundation;

///
/// Design Text Alignment.
///
/// Stores text placement without tying a saved design to SwiftUI or a printer.
/// The editor and future renderers can interpret the same value.
///
/// - Since: 1.0.0
///
public enum DesignTextAlignment: String, CaseIterable, Codable, Sendable {
    case leading;
    case center;
    case trailing;
}

///
/// Design Category.
///
/// Identifies a canvas by its intended content rather than a printer model.
/// Library previews can distinguish labels from images after printing.
///
/// - Since: 1.0.0
///
public enum DesignCategory: String, CaseIterable, Codable, Hashable, Sendable {
    ///
    /// Design Category - Label.
    ///
    /// Marks a design intended as a label with a bounded canvas.
    /// Device media validation remains a separate step.
    ///
    /// - Since: 1.0.0
    ///
    case label;

    ///
    /// Design Category - Image.
    ///
    /// Marks an image-oriented print design.
    /// It does not imply support from a particular printer.
    ///
    /// - Since: 1.0.0
    ///
    case image;

    ///
    /// Design Category - Custom.
    ///
    /// Keeps other content types distinct from labels and images.
    /// It does not permit custom dimensions.
    ///
    /// - Since: 1.0.0
    ///
    case custom;
}

///
/// Design Color.
///
/// Stores RGB color in the project instead of a platform-specific UI value.
/// A future printer renderer can convert it for supported color modes.
///
/// - Since: 1.0.0
///
public struct DesignColor: Codable, Equatable, Hashable, Sendable {
    public var red: Double;
    public var green: Double;
    public var blue: Double;

    ///
    /// Design Color - Constructor.
    ///
    /// Expects channels from zero to one for native color controls.
    /// Callers choose the default palette for a new design.
    ///
    /// - Since: 1.0.0
    ///
    public init(red: Double, green: Double, blue: Double) {
        self.red = red;
        self.green = green;
        self.blue = blue;
    }
}

///
/// Design Image Content Mode.
///
/// Controls how an imported image initially occupies the working canvas.
/// Additional scale and position values remain non-destructive.
///
/// - Since: 1.0.0
///
public enum DesignImageContentMode: String, Codable, CaseIterable, Sendable {
    case fit;
    case fill;
}

///
/// Design Image Placement.
///
/// Stores portable, non-destructive image-layer controls. Offsets are normalized
/// canvas fractions so the same composition adapts to device-defined output.
///
/// - Since: 1.0.0
///
public struct DesignImagePlacement: Codable, Equatable, Sendable {
    public var contentMode: DesignImageContentMode;
    public var scale: Double;
    public var horizontalOffset: Double;
    public var verticalOffset: Double;
    public var rotationDegrees: Double;
    public var opacity: Double;

    ///
    /// Design Image Placement - Constructor.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        contentMode: DesignImageContentMode = .fill,
        scale: Double = 1,
        horizontalOffset: Double = 0,
        verticalOffset: Double = 0,
        rotationDegrees: Double = 0,
        opacity: Double = 1
    ) {
        self.contentMode = contentMode;
        self.scale = scale;
        self.horizontalOffset = horizontalOffset;
        self.verticalOffset = verticalOffset;
        self.rotationDegrees = rotationDegrees;
        self.opacity = opacity;
    }
}

///
/// Design Project.
///
/// Keeps an editable canvas independent of completed print and scan jobs.
/// Canvas dimensions preserve the draft's working aspect ratio; they are not
/// user-selected output dimensions. Print Preview maps a temporary copy onto
/// an adapter-declared physical print area.
///
/// - Since: 1.0.0
///
public struct DesignProject: Codable, Equatable, Identifiable, Sendable {
    public static let canvasDimensionRangeMillimeters: ClosedRange<Double> = 1...1000;

    public let id: UUID;
    public var title: String;
    public var category: DesignCategory?;
    public var canvasWidthMillimeters: Double;
    public var canvasHeightMillimeters: Double;
    public var targetDeviceID: String?;
    public var targetAdapterIdentifier: String?;
    public var printAreaID: String?;
    public var text: String;
    public var fontSize: Double;
    public var fontFamily: String;
    public var textAlignment: DesignTextAlignment;
    public var textColor: DesignColor;
    public var backgroundColor: DesignColor;
    public var mediaOptionID: String?;
    public var imageFilename: String?;
    public var imagePlacement: DesignImagePlacement?;
    public var updatedAt: Date;

    ///
    /// Design Project - Has Valid Canvas Dimensions.
    ///
    /// Uses the same shared bounds for storage, editing, and rendering. Device
    /// canvases may be physically smaller than 10 mm, such as the DYMO
    /// LetraTag's 4.7625 mm printable height.
    ///
    /// - Since: 1.0.0
    ///
    public var hasValidCanvasDimensions: Bool {
        return canvasWidthMillimeters.isFinite
            && canvasHeightMillimeters.isFinite
            && Self.canvasDimensionRangeMillimeters.contains(canvasWidthMillimeters)
            && Self.canvasDimensionRangeMillimeters.contains(canvasHeightMillimeters);
    }

    ///
    /// Design Project - Constructor.
    ///
    /// Creates a portable draft with a working canvas and editable content.
    /// Optional target fields keep older device-bound projects decodable and
    /// support temporary print preparation without changing the saved draft.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: UUID = UUID(),
        title: String,
        category: DesignCategory? = nil,
        canvasWidthMillimeters: Double,
        canvasHeightMillimeters: Double,
        targetDeviceID: String? = nil,
        targetAdapterIdentifier: String? = nil,
        printAreaID: String? = nil,
        text: String = "",
        fontSize: Double = 28,
        fontFamily: String = "",
        textAlignment: DesignTextAlignment = .center,
        textColor: DesignColor = DesignColor(red: 0, green: 0, blue: 0),
        backgroundColor: DesignColor = DesignColor(red: 1, green: 1, blue: 1),
        mediaOptionID: String? = nil,
        imageFilename: String? = nil,
        imagePlacement: DesignImagePlacement? = nil,
        updatedAt: Date = Date()
    ) {
        self.id = id;
        self.title = title;
        self.category = category;
        self.canvasWidthMillimeters = canvasWidthMillimeters;
        self.canvasHeightMillimeters = canvasHeightMillimeters;
        self.targetDeviceID = targetDeviceID;
        self.targetAdapterIdentifier = targetAdapterIdentifier;
        self.printAreaID = printAreaID;
        self.text = text;
        self.fontSize = fontSize;
        self.fontFamily = fontFamily;
        self.textAlignment = textAlignment;
        self.textColor = textColor;
        self.backgroundColor = backgroundColor;
        self.mediaOptionID = mediaOptionID;
        self.imageFilename = imageFilename;
        self.imagePlacement = imagePlacement;
        self.updatedAt = updatedAt;
    }
}
