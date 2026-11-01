import Foundation;

///
/// Print Width Range.
///
/// Describes a device-verified adaptive print axis. The application may choose
/// a width inside this range from content, but never exposes arbitrary output
/// dimensions to the user.
///
/// - Since: 1.0.0
///
public struct PrintWidthRange: Codable, Hashable, Sendable {
    public let minimumMillimeters: Double;
    public let maximumMillimeters: Double;

    ///
    /// Print Width Range - Constructor.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        minimumMillimeters: Double,
        maximumMillimeters: Double
    ) {
        self.minimumMillimeters = minimumMillimeters;
        self.maximumMillimeters = maximumMillimeters;
    }

    ///
    /// Print Width Range - Contains.
    ///
    /// Uses the same sub-millimeter tolerance as adapter dimension checks.
    ///
    /// - Parameter widthMillimeters: Proposed device output width.
    /// - Returns: Whether the width is inside the verified range.
    ///
    /// - Since: 1.0.0
    ///
    public func contains(_ widthMillimeters: Double) -> Bool {
        return widthMillimeters.isFinite
            && widthMillimeters >= minimumMillimeters - 0.001
            && widthMillimeters <= maximumMillimeters + 0.001;
    }
}

///
/// Print Area.
///
/// Describes one size supplied by a printer adapter, rather than by the
/// design editor. Physical adapters must report only verified options.
///
/// - Since: 1.0.0
///
public struct PrintArea: Codable, Hashable, Identifiable, Sendable {
    public let id: String;
    public let name: String;
    public let widthMillimeters: Double;
    public let heightMillimeters: Double;
    public let defaultDesignCategory: DesignCategory;
    public let renderPixelsPerMillimeter: Double;
    public let colorMode: PrintColorMode;
    public let mediaLayout: PrintMediaLayout?;
    public let widthRange: PrintWidthRange?;

    ///
    /// Print Area - Output Width Millimeters.
    ///
    /// Uses the full media width when an adapter supplies a WYSIWYG layout.
    /// Plain fixed areas continue to report their editable canvas width.
    ///
    /// - Since: 1.0.0
    ///
    public var outputWidthMillimeters: Double {
        guard let mediaLayout = mediaLayout else {
            return widthMillimeters;
        }

        return mediaLayout.widthMillimeters;
    }

    ///
    /// Print Area - Output Height Millimeters.
    ///
    /// Uses physical media height when it differs from the printable band.
    /// Plain fixed areas continue to report their editable canvas height.
    ///
    /// - Since: 1.0.0
    ///
    public var outputHeightMillimeters: Double {
        guard let mediaLayout = mediaLayout else {
            return heightMillimeters;
        }

        return mediaLayout.heightMillimeters;
    }

    ///
    /// Print Area - Coding Keys.
    ///
    /// Saved pairings from the first print-area build lacked a suggested
    /// content category and remain readable.
    ///
    /// - Since: 1.0.0
    ///
    private enum CodingKeys: String, CodingKey {
        case id;
        case name;
        case widthMillimeters;
        case heightMillimeters;
        case defaultDesignCategory;
        case renderPixelsPerMillimeter;
        case colorMode;
        case mediaLayout;
        case widthRange;
    }

    ///
    /// Print Area - Constructor.
    ///
    /// Gives the app a stable option and its adapter-defined canvas size.
    /// The adapter remains responsible for printable margins and resolution.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: String,
        name: String,
        widthMillimeters: Double,
        heightMillimeters: Double,
        defaultDesignCategory: DesignCategory = .custom,
        renderPixelsPerMillimeter: Double = 4,
        colorMode: PrintColorMode = .color,
        mediaLayout: PrintMediaLayout? = nil,
        widthRange: PrintWidthRange? = nil
    ) {
        self.id = id;
        self.name = name;
        self.widthMillimeters = widthMillimeters;
        self.heightMillimeters = heightMillimeters;
        self.defaultDesignCategory = defaultDesignCategory;
        self.renderPixelsPerMillimeter = renderPixelsPerMillimeter;
        self.colorMode = colorMode;
        self.mediaLayout = mediaLayout;
        self.widthRange = widthRange;
    }

    ///
    /// Print Area - Decode.
    ///
    /// - Since: 1.0.0
    ///
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self);
        self.id = try values.decode(String.self, forKey: .id);
        self.name = try values.decode(String.self, forKey: .name);
        self.widthMillimeters = try values.decode(Double.self, forKey: .widthMillimeters);
        self.heightMillimeters = try values.decode(Double.self, forKey: .heightMillimeters);
        self.defaultDesignCategory = try values.decodeIfPresent(DesignCategory.self, forKey: .defaultDesignCategory) ?? .custom;
        self.renderPixelsPerMillimeter = try values.decodeIfPresent(Double.self, forKey: .renderPixelsPerMillimeter) ?? 4;
        self.colorMode = try values.decodeIfPresent(PrintColorMode.self, forKey: .colorMode) ?? .color;
        self.mediaLayout = try values.decodeIfPresent(PrintMediaLayout.self, forKey: .mediaLayout);
        self.widthRange = try values.decodeIfPresent(PrintWidthRange.self, forKey: .widthRange);
    }

    ///
    /// Print Area - Encode.
    ///
    /// - Since: 1.0.0
    ///
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self);
        try values.encode(id, forKey: .id);
        try values.encode(name, forKey: .name);
        try values.encode(widthMillimeters, forKey: .widthMillimeters);
        try values.encode(heightMillimeters, forKey: .heightMillimeters);
        try values.encode(defaultDesignCategory, forKey: .defaultDesignCategory);
        try values.encode(renderPixelsPerMillimeter, forKey: .renderPixelsPerMillimeter);
        try values.encode(colorMode, forKey: .colorMode);
        try values.encodeIfPresent(mediaLayout, forKey: .mediaLayout);
        try values.encodeIfPresent(widthRange, forKey: .widthRange);
    }

    ///
    /// Print Area - Supports Dimensions.
    ///
    /// Fixed areas accept only their declared width. Adaptive areas accept a
    /// width inside the adapter's range. Height remains device controlled.
    ///
    /// - Parameters:
    ///   - widthMillimeters: Prepared printable width.
    ///   - heightMillimeters: Prepared printable height.
    /// - Returns: Whether this area permits the dimensions.
    ///
    /// - Since: 1.0.0
    ///
    public func supports(
        widthMillimeters: Double,
        heightMillimeters: Double
    ) -> Bool {
        guard widthMillimeters.isFinite,
              heightMillimeters.isFinite,
              abs(heightMillimeters - self.heightMillimeters) <= 0.001 else {
            return false;
        }

        if let widthRange = widthRange {
            return widthRange.contains(widthMillimeters);
        }

        return abs(widthMillimeters - self.widthMillimeters) <= 0.001;
    }

    ///
    /// Print Area - Resolve Width.
    ///
    /// Creates a temporary output area for an adapter-approved width. The full
    /// material width changes by the same amount, preserving physical margins.
    ///
    /// - Parameter widthMillimeters: Device-selected printable width.
    /// - Returns: Resolved area, or `nil` when the width is unsupported.
    ///
    /// - Since: 1.0.0
    ///
    public func resolvingWidth(_ widthMillimeters: Double) -> PrintArea? {
        guard supports(
            widthMillimeters: widthMillimeters,
            heightMillimeters: heightMillimeters
        ) else {
            return nil;
        }

        return PrintArea(
            id: id,
            name: name,
            widthMillimeters: widthMillimeters,
            heightMillimeters: heightMillimeters,
            defaultDesignCategory: defaultDesignCategory,
            renderPixelsPerMillimeter: renderPixelsPerMillimeter,
            colorMode: colorMode,
            mediaLayout: mediaLayout?.resolvingPrintableWidth(
                from: self.widthMillimeters,
                to: widthMillimeters
            ),
            widthRange: widthRange
        );
    }
}
