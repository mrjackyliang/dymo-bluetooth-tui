import Foundation;

///
/// DYMO LetraTag Profile.
///
/// Keeps verified LT-200B media and raster measurements in one adapter-owned
/// profile shared by model identification, preparation, and preview code.
///
/// - Since: 1.0.0
///
public enum DYMOLetraTagProfile {
    public static let adapterIdentifier: String = "ivrato.dymo.letratag";
    public static let advertisedNamePrefix: String = "Letratag ";
    public static let logicalDotsPerInch: Double = 160;
    public static let feedColumnsPerLogicalPixel: Int = 2;
    public static let minimumLogicalWidthPixels: Int = 100;
    public static let maximumLogicalWidthPixels: Int = 319;
    public static let defaultLogicalWidthPixels: Int = minimumLogicalWidthPixels;
    public static let logicalWidthPixels: Int = defaultLogicalWidthPixels;
    public static let logicalHeightPixels: Int = 30;
    public static let tapeHeightMillimeters: Double = 12;
    public static let leadingMarginMillimeters: Double = 9;
    public static let trailingMarginMillimeters: Double = 9;
    public static let printableWidthMillimeters: Double = 15.875;
    public static let maximumPrintableWidthMillimeters: Double = 50.64125;
    public static let printableHeightMillimeters: Double = 4.7625;
    public static let cutWidthMillimeters: Double = 33.875;

    ///
    /// DYMO LetraTag Profile - MAC Address.
    ///
    /// Formats the 12 hexadecimal MAC suffix that LT-200B firmware includes
    /// in its advertised local name. Core Bluetooth's own UUID remains an
    /// internal transport identifier and is not presented as a MAC address.
    ///
    /// - Parameter advertisedName: BLE local name from an advertisement.
    /// - Returns: Colon-separated uppercase address when the name is valid.
    ///
    /// - Since: 1.0.0
    ///
    public static func macAddress(fromAdvertisedName advertisedName: String) -> String? {
        guard let prefixRange = advertisedName.range(
            of: advertisedNamePrefix,
            options: [.anchored, .caseInsensitive]
        ) else {
            return nil;
        }

        let compactAddress = advertisedName[prefixRange.upperBound...]
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased();
        guard compactAddress.count == 12,
              compactAddress.allSatisfy({ character in character.isHexDigit }) else {
            return nil;
        }

        return stride(from: 0, to: compactAddress.count, by: 2)
            .map { offset in
                let startIndex = compactAddress.index(compactAddress.startIndex, offsetBy: offset);
                let endIndex = compactAddress.index(startIndex, offsetBy: 2);
                return String(compactAddress[startIndex..<endIndex]);
            }
            .joined(separator: ":");
    }

    ///
    /// DYMO LetraTag Profile - Print Area.
    ///
    /// Exposes the physically verified adaptive range on 12 mm continuous tape.
    /// Content chooses a width while the device retains control of every limit.
    ///
    /// - Since: 1.0.0
    ///
    public static let printArea = PrintArea(
        id: "dymo-letratag-calibrated-34mm",
        name: String(localized: "12 mm continuous label", bundle: .module, comment: "Print area name for 12 mm wide continuous label tape."),
        widthMillimeters: printableWidthMillimeters,
        heightMillimeters: printableHeightMillimeters,
        defaultDesignCategory: .label,
        renderPixelsPerMillimeter: logicalDotsPerInch / 25.4,
        colorMode: .monochrome,
        mediaLayout: PrintMediaLayout(
            widthMillimeters: cutWidthMillimeters,
            heightMillimeters: tapeHeightMillimeters,
            leadingMarginMillimeters: leadingMarginMillimeters,
            trailingMarginMillimeters: trailingMarginMillimeters,
            alignmentNotice: String(localized: "Print placement may vary slightly from the preview.", bundle: .module),
            options: mediaOptions,
            defaultOptionID: "white-paper"
        ),
        widthRange: PrintWidthRange(
            minimumMillimeters: printableWidthMillimeters,
            maximumMillimeters: maximumPrintableWidthMillimeters
        )
    );

    ///
    /// DYMO LetraTag Profile - Printable Width.
    ///
    /// Converts a logical column count into its 160-dpi physical width.
    ///
    /// - Parameter logicalWidthPixels: Logical source columns.
    /// - Returns: Printable width in millimeters.
    ///
    /// - Since: 1.0.0
    ///
    public static func printableWidthMillimeters(
        forLogicalWidth logicalWidthPixels: Int
    ) -> Double {
        return Double(logicalWidthPixels) * 25.4 / logicalDotsPerInch;
    }

    ///
    /// DYMO LetraTag Profile - Logical Width.
    ///
    /// Resolves only pixel-aligned physical widths inside the verified range.
    ///
    /// - Parameter printableWidthMillimeters: Prepared printable width.
    /// - Returns: Logical source columns, or `nil` when unsupported.
    ///
    /// - Since: 1.0.0
    ///
    public static func logicalWidthPixels(
        forPrintableWidth printableWidthMillimeters: Double
    ) -> Int? {
        guard printableWidthMillimeters.isFinite else {
            return nil;
        }

        let exactWidth = printableWidthMillimeters * logicalDotsPerInch / 25.4;
        let logicalWidth = Int(exactWidth.rounded());

        guard (minimumLogicalWidthPixels...maximumLogicalWidthPixels).contains(logicalWidth),
              abs(exactWidth - Double(logicalWidth)) <= 0.001 else {
            return nil;
        }

        return logicalWidth;
    }

    ///
    /// DYMO LetraTag Profile - Media Options.
    ///
    /// Lists official LT material appearances without changing print geometry.
    /// The printer always renders black thermal dots on the selected substrate.
    ///
    /// - Since: 1.0.0
    ///
    public static let mediaOptions: [PrintMediaOption] = [
        PrintMediaOption(
            id: "white-paper",
            name: String(localized: "White paper", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.98, green: 0.98, blue: 0.96)
        ),
        PrintMediaOption(
            id: "white-plastic",
            name: String(localized: "White plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 1, green: 1, blue: 1)
        ),
        PrintMediaOption(
            id: "clear-plastic",
            name: String(localized: "Clear plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.94, green: 0.97, blue: 1),
            isTransparent: true
        ),
        PrintMediaOption(
            id: "yellow-plastic",
            name: String(localized: "Yellow plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 1, green: 0.88, blue: 0.25)
        ),
        PrintMediaOption(
            id: "red-plastic",
            name: String(localized: "Red plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.88, green: 0.24, blue: 0.22)
        ),
        PrintMediaOption(
            id: "green-plastic",
            name: String(localized: "Green plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.30, green: 0.70, blue: 0.37)
        ),
        PrintMediaOption(
            id: "blue-plastic",
            name: String(localized: "Blue plastic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.24, green: 0.52, blue: 0.88)
        ),
        PrintMediaOption(
            id: "silver-metallic",
            name: String(localized: "Silver metallic", bundle: .module, comment: "Label tape material."),
            previewColor: DesignColor(red: 0.73, green: 0.75, blue: 0.78)
        ),
        PrintMediaOption(
            id: "white-iron-on",
            name: String(localized: "White iron-on", bundle: .module, comment: "Label tape material that is ironed onto fabric."),
            previewColor: DesignColor(red: 0.96, green: 0.96, blue: 0.93)
        ),
    ];
}
