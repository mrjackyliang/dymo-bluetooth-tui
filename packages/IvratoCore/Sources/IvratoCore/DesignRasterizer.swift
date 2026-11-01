import CoreGraphics;
import CoreText;
import Foundation;
import ImageIO;
import UniformTypeIdentifiers;

///
/// Design Rasterizer Error.
///
/// Describes invalid design input or a failed PNG rendering step.
/// The editor can present these errors before a printer receives a job.
///
/// - Since: 1.0.0
///
public enum DesignRasterizerError: LocalizedError {
    case invalidCanvas;
    case invalidImage;
    case encodingFailed;

    ///
    /// Design Rasterizer Error - Error Description.
    ///
    /// Gives print preview a useful message for rejected input.
    /// Errors stay independent of a specific printer adapter.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .invalidCanvas: do {
                return String(localized: "Use a device canvas between 1 and 1,000 mm with a valid preview resolution.", bundle: .module);
            }

            case .invalidImage: do {
                return String(localized: "The design image could not be opened.", bundle: .module);
            }

            case .encodingFailed: do {
                return String(localized: "The print preview could not be created.", bundle: .module);
            }
        }
    }
}

///
/// Design Rasterizer.
///
/// Converts a device-neutral design into an image print artifact.
/// A future device profile can choose its own resolution and media checks.
///
/// - Since: 1.0.0
///
public enum DesignRasterizer {
    ///
    /// Design Rasterizer - Preferred Canvas Width Pixels.
    ///
    /// Measures content for an adaptive device axis without granting the design
    /// permission to choose output dimensions. The profile resolver applies its
    /// verified minimum and maximum after this suggestion is returned.
    ///
    /// - Parameters:
    ///   - project: Device-neutral design.
    ///   - imageData: Optional imported image bytes.
    ///   - pixelsPerMillimeter: Target device raster density.
    ///   - canvasHeightPixels: Fixed device height in pixels.
    ///   - defaultWidthPixels: Adapter's default width.
    /// - Returns: Suggested whole-pixel canvas width.
    ///
    /// - Since: 1.0.0
    ///
    internal static func preferredCanvasWidthPixels(
        project: DesignProject,
        imageData: Data?,
        pixelsPerMillimeter: Double,
        canvasHeightPixels: Int,
        defaultWidthPixels: Int
    ) -> Int {
        guard pixelsPerMillimeter.isFinite,
              pixelsPerMillimeter > 0,
              canvasHeightPixels > 0,
              defaultWidthPixels > 0 else {
            return max(1, defaultWidthPixels);
        }

        let canvasHeight = CGFloat(canvasHeightPixels);
        var preferredWidth = CGFloat(defaultWidthPixels);

        if project.canvasWidthMillimeters.isFinite,
           project.canvasHeightMillimeters.isFinite,
           project.canvasWidthMillimeters > 0,
           project.canvasHeightMillimeters > 0 {
            preferredWidth = max(
                preferredWidth,
                canvasHeight
                    * CGFloat(project.canvasWidthMillimeters / project.canvasHeightMillimeters)
            );
        }

        if let imageData = imageData,
           let source = CGImageSourceCreateWithData(imageData as CFData, nil),
           let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
           image.height > 0 {
            preferredWidth = max(
                preferredWidth,
                canvasHeight * CGFloat(image.width) / CGFloat(image.height)
            );
        }

        if !project.text.isEmpty {
            let font = designFont(
                for: project,
                pixelsPerMillimeter: pixelsPerMillimeter,
                canvasHeight: canvasHeight
            );
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
            ];
            let explicitLines = project.text.components(separatedBy: .newlines);
            let widestLine = explicitLines.reduce(CGFloat.zero) { currentWidth, lineText in
                let attributedLine = NSAttributedString(
                    string: lineText,
                    attributes: attributes
                );
                let line = CTLineCreateWithAttributedString(attributedLine);
                return max(currentWidth, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)));
            };
            let totalHorizontalInset = canvasHeight * 0.08;
            preferredWidth = max(preferredWidth, widestLine + totalHorizontalInset);
        }

        guard preferredWidth.isFinite else {
            return defaultWidthPixels;
        }

        return max(1, Int(ceil(preferredWidth)));
    }

    ///
    /// Design Rasterizer - Render.
    ///
    /// Draws the background, optional imported image, and text into a PNG.
    /// Preview and submitted demo jobs use the same returned bytes.
    ///
    /// - Since: 1.0.0
    ///
    public static func render(
        project: DesignProject,
        imageData: Data?,
        pixelsPerMillimeter: Double = 4
    ) throws -> Data {
        guard project.hasValidCanvasDimensions,
              pixelsPerMillimeter.isFinite,
              (1...20).contains(pixelsPerMillimeter) else {
            throw DesignRasterizerError.invalidCanvas;
        }

        let width = Int((project.canvasWidthMillimeters * pixelsPerMillimeter).rounded());
        let height = Int((project.canvasHeightMillimeters * pixelsPerMillimeter).rounded());

        guard (1...4096).contains(width), (1...4096).contains(height),
              let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            throw DesignRasterizerError.invalidCanvas;
        }

        let canvas = CGRect(x: 0, y: 0, width: width, height: height);
        context.setFillColor(
            red: CGFloat(channel(project.backgroundColor.red)),
            green: CGFloat(channel(project.backgroundColor.green)),
            blue: CGFloat(channel(project.backgroundColor.blue)),
            alpha: 1
        );
        context.fill(canvas);

        if let imageData = imageData {
            let imageOptions: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 4096,
            ];

            guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, imageOptions as CFDictionary) else {
                throw DesignRasterizerError.invalidImage;
            }

            let placement = project.imagePlacement ?? DesignImagePlacement();
            let widthScale = CGFloat(width) / CGFloat(image.width);
            let heightScale = CGFloat(height) / CGFloat(image.height);
            let baseScale: CGFloat;

            switch placement.contentMode {
                case .fit: do {
                    baseScale = min(widthScale, heightScale);
                }

                case .fill: do {
                    baseScale = max(widthScale, heightScale);
                }
            }

            let requestedScale = placement.scale.isFinite
                ? max(0.1, min(8, placement.scale))
                : 1;
            let scale = baseScale * CGFloat(requestedScale);
            let imageWidth = CGFloat(image.width) * scale;
            let imageHeight = CGFloat(image.height) * scale;
            let horizontalOffset = placement.horizontalOffset.isFinite
                ? max(-2, min(2, placement.horizontalOffset))
                : 0;
            let verticalOffset = placement.verticalOffset.isFinite
                ? max(-2, min(2, placement.verticalOffset))
                : 0;
            let rotationDegrees = placement.rotationDegrees.isFinite
                ? placement.rotationDegrees
                : 0;
            context.saveGState();
            context.clip(to: canvas);
            context.setAlpha(CGFloat(channel(placement.opacity)));
            context.translateBy(
                x: canvas.midX + CGFloat(horizontalOffset) * canvas.width / 2,
                y: canvas.midY + CGFloat(verticalOffset) * canvas.height / 2
            );
            context.rotate(by: CGFloat(rotationDegrees * .pi / 180));
            context.draw(
                image,
                in: CGRect(
                    x: -imageWidth / 2,
                    y: -imageHeight / 2,
                    width: imageWidth,
                    height: imageHeight
                )
            );
            context.restoreGState();
        }

        if !project.text.isEmpty {
            drawText(project, in: canvas, pixelsPerMillimeter: pixelsPerMillimeter, context: context);
        }

        guard let image = context.makeImage() else {
            throw DesignRasterizerError.encodingFailed;
        }

        let output = NSMutableData();

        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw DesignRasterizerError.encodingFailed;
        }

        CGImageDestinationAddImage(destination, image, nil);

        guard CGImageDestinationFinalize(destination) else {
            throw DesignRasterizerError.encodingFailed;
        }

        return output as Data;
    }

    ///
    /// Design Rasterizer - Channel.
    ///
    /// Keeps stored RGB values inside the native drawing range.
    /// Malformed local metadata cannot produce invalid graphics values.
    ///
    /// - Since: 1.0.0
    ///
    private static func channel(_ value: Double) -> Double {
        return value.isFinite ? max(0, min(1, value)) : 0;
    }

    ///
    /// Design Rasterizer - Draw Text.
    ///
    /// Uses the chosen system font and alignment over the image layer.
    /// Font points are converted to physical millimeters at output resolution.
    ///
    /// - Since: 1.0.0
    ///
    private static func drawText(
        _ project: DesignProject,
        in canvas: CGRect,
        pixelsPerMillimeter: Double,
        context: CGContext
    ) {
        let font = designFont(
            for: project,
            pixelsPerMillimeter: pixelsPerMillimeter,
            canvasHeight: canvas.height
        );
        let foreground = CGColor(
            red: CGFloat(channel(project.textColor.red)),
            green: CGFloat(channel(project.textColor.green)),
            blue: CGFloat(channel(project.textColor.blue)),
            alpha: 1
        );
        var alignment: CTTextAlignment;

        switch project.textAlignment {
            case .leading: do {
                alignment = .left;
            }

            case .center: do {
                alignment = .center;
            }

            case .trailing: do {
                alignment = .right;
            }
        }

        var lineBreakMode: CTLineBreakMode = .byWordWrapping;
        let paragraph = withUnsafePointer(to: &alignment) { alignmentPointer in
            return withUnsafePointer(to: &lineBreakMode) { lineBreakPointer in
                let settings = [
                    CTParagraphStyleSetting(
                        spec: .alignment,
                        valueSize: MemoryLayout<CTTextAlignment>.size,
                        value: alignmentPointer
                    ),
                    CTParagraphStyleSetting(
                        spec: .lineBreakMode,
                        valueSize: MemoryLayout<CTLineBreakMode>.size,
                        value: lineBreakPointer
                    ),
                ];

                return CTParagraphStyleCreate(settings, settings.count);
            };
        };
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
            NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): foreground,
            NSAttributedString.Key(rawValue: kCTParagraphStyleAttributeName as String): paragraph,
        ];
        let attributed = NSAttributedString(string: project.text, attributes: attributes);
        let framesetter = CTFramesetterCreateWithAttributedString(attributed);
        let horizontalInset = min(canvas.width, canvas.height) * 0.04;
        let availableWidth = max(1, canvas.width - 2 * horizontalInset);
        let availableHeight = max(1, canvas.height);
        let measured = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter,
            CFRange(location: 0, length: 0),
            nil,
            CGSize(width: availableWidth, height: .greatestFiniteMagnitude),
            nil
        );
        let minimumLineHeight = CTFontGetAscent(font)
            + CTFontGetDescent(font)
            + CTFontGetLeading(font);
        let textHeight = min(availableHeight, max(minimumLineHeight, measured.height));
        let textRectangle = CGRect(
            x: horizontalInset,
            y: (canvas.height - textHeight) / 2,
            width: availableWidth,
            height: textHeight
        );
        let path = CGPath(rect: textRectangle, transform: nil);
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil);
        CTFrameDraw(frame, context);
    }

    ///
    /// Design Rasterizer - Fitted Font.
    ///
    /// Keeps at least one text line renderable on very short device rasters.
    /// CoreText omits a line entirely when its metrics exceed the frame, which
    /// previously produced an enabled but blank DYMO print preview.
    ///
    /// - Parameters:
    ///   - name: Requested system font family.
    ///   - requestedPixelSize: Font size converted from points to output pixels.
    ///   - canvasHeight: Device raster height in pixels.
    /// - Returns: Requested font or the largest size whose line fits the canvas.
    ///
    /// - Since: 1.0.0
    ///
    private static func fittedFont(
        named name: String,
        requestedPixelSize: CGFloat,
        canvasHeight: CGFloat
    ) -> CTFont {
        let requestedFont = CTFontCreateWithName(name as CFString, requestedPixelSize, nil);
        let requestedLineHeight = CTFontGetAscent(requestedFont)
            + CTFontGetDescent(requestedFont)
            + CTFontGetLeading(requestedFont);

        guard requestedLineHeight > canvasHeight, requestedLineHeight > 0 else {
            return requestedFont;
        }

        let fittedPixelSize = requestedPixelSize * canvasHeight / requestedLineHeight;
        return CTFontCreateWithName(name as CFString, fittedPixelSize, nil);
    }

    ///
    /// Design Rasterizer - Design Font.
    ///
    /// Creates the same height-fitted font for content measurement and drawing.
    /// This keeps adaptive label width and the final rendered text in agreement.
    ///
    /// - Parameters:
    ///   - project: Design containing font choices.
    ///   - pixelsPerMillimeter: Target raster density.
    ///   - canvasHeight: Fixed canvas height in pixels.
    /// - Returns: Font used for measurement and drawing.
    ///
    /// - Since: 1.0.0
    ///
    private static func designFont(
        for project: DesignProject,
        pixelsPerMillimeter: Double,
        canvasHeight: CGFloat
    ) -> CTFont {
        let fontName = project.fontFamily.isEmpty ? "Helvetica" : project.fontFamily;
        let pointSize = project.fontSize.isFinite ? max(1, project.fontSize) : 28;
        let requestedPixelSize = CGFloat(pointSize * pixelsPerMillimeter / 2.834645669);

        return fittedFont(
            named: fontName,
            requestedPixelSize: requestedPixelSize,
            canvasHeight: canvasHeight
        );
    }
}
