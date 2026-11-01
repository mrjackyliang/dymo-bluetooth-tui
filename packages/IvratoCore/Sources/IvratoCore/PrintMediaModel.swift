import Foundation;

///
/// Print Color Mode.
///
/// Tells shared previews whether an adapter preserves color or converts the
/// design to monochrome before sending it to hardware.
///
/// - Since: 1.0.0
///
public enum PrintColorMode: String, Codable, Hashable, Sendable {
    ///
    /// Print Color Mode - Color.
    ///
    /// Keeps the design's rendered colors in adapter preparation.
    /// Color-capable printers use this default behavior.
    ///
    /// - Since: 1.0.0
    ///
    case color;

    ///
    /// Print Color Mode - Monochrome.
    ///
    /// Converts rendered artwork to black printer dots and unprinted space.
    /// Thermal label adapters use this mode for an accurate preview.
    ///
    /// - Since: 1.0.0
    ///
    case monochrome;
}

///
/// Print Media Option.
///
/// Describes one adapter-approved material appearance for the preview.
/// Selecting an option never changes device dimensions or raster rules.
///
/// - Since: 1.0.0
///
public struct PrintMediaOption: Codable, Hashable, Identifiable, Sendable {
    public let id: String;
    public let name: String;
    public let previewColor: DesignColor;
    public let isTransparent: Bool;

    ///
    /// Print Media Option - Constructor.
    ///
    /// Gives UI code a stable material identifier and a visual approximation.
    /// The physical adapter remains responsible for actual media compatibility.
    ///
    /// - Parameters:
    ///   - id: Stable adapter-defined option identifier.
    ///   - name: Material name shown in the editor.
    ///   - previewColor: Approximate substrate color.
    ///   - isTransparent: Whether the preview should reveal its background.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: String,
        name: String,
        previewColor: DesignColor,
        isTransparent: Bool = false
    ) {
        self.id = id;
        self.name = name;
        self.previewColor = previewColor;
        self.isTransparent = isTransparent;
    }
}

///
/// Print Media Layout.
///
/// Places a verified printable band inside the physical material shown in a
/// WYSIWYG preview without making blank device margins editable.
///
/// - Since: 1.0.0
///
public struct PrintMediaLayout: Codable, Hashable, Sendable {
    public let widthMillimeters: Double;
    public let heightMillimeters: Double;
    public let leadingMarginMillimeters: Double;
    public let trailingMarginMillimeters: Double;
    public let alignmentNotice: String?;
    public let options: [PrintMediaOption];
    public let defaultOptionID: String?;

    ///
    /// Print Media Layout - Constructor.
    ///
    /// Records outer material size and device-created end margins separately
    /// from the editable print area supplied by the parent profile.
    ///
    /// - Parameters:
    ///   - widthMillimeters: Complete output width after device margins.
    ///   - heightMillimeters: Physical media height.
    ///   - leadingMarginMillimeters: Blank material before printable content.
    ///   - trailingMarginMillimeters: Blank material after printable content.
    ///   - alignmentNotice: Optional physical-alignment limitation.
    ///   - options: Adapter-approved material appearances.
    ///   - defaultOptionID: Initially selected material identifier.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        widthMillimeters: Double,
        heightMillimeters: Double,
        leadingMarginMillimeters: Double,
        trailingMarginMillimeters: Double,
        alignmentNotice: String? = nil,
        options: [PrintMediaOption] = [],
        defaultOptionID: String? = nil
    ) {
        self.widthMillimeters = widthMillimeters;
        self.heightMillimeters = heightMillimeters;
        self.leadingMarginMillimeters = leadingMarginMillimeters;
        self.trailingMarginMillimeters = trailingMarginMillimeters;
        self.alignmentNotice = alignmentNotice;
        self.options = options;
        self.defaultOptionID = defaultOptionID;
    }

    ///
    /// Print Media Layout - Option.
    ///
    /// Resolves a saved material choice and falls back to the adapter default.
    /// Missing legacy selections therefore retain a stable preview appearance.
    ///
    /// - Parameter id: Saved material option identifier.
    /// - Returns: Matching or default material option.
    ///
    /// - Since: 1.0.0
    ///
    public func option(id: String?) -> PrintMediaOption? {
        if let id = id,
           let selectedOption = options.first(where: { option in option.id == id }) {
            return selectedOption;
        }

        if let defaultOptionID = defaultOptionID {
            return options.first { option in option.id == defaultOptionID };
        }

        return options.first;
    }

    ///
    /// Print Media Layout - Resolve Printable Width.
    ///
    /// Preserves measured device margins while an adaptive print area changes
    /// its content width. Fixed layouts pass the same width for both values.
    ///
    /// - Parameters:
    ///   - originalWidthMillimeters: Profile's default printable width.
    ///   - resolvedWidthMillimeters: Device-selected printable width.
    /// - Returns: Layout with a matching complete output width.
    ///
    /// - Since: 1.0.0
    ///
    public func resolvingPrintableWidth(
        from originalWidthMillimeters: Double,
        to resolvedWidthMillimeters: Double
    ) -> PrintMediaLayout {
        return PrintMediaLayout(
            widthMillimeters: widthMillimeters
                + resolvedWidthMillimeters
                - originalWidthMillimeters,
            heightMillimeters: heightMillimeters,
            leadingMarginMillimeters: leadingMarginMillimeters,
            trailingMarginMillimeters: trailingMarginMillimeters,
            alignmentNotice: alignmentNotice,
            options: options,
            defaultOptionID: defaultOptionID
        );
    }
}
