import Foundation;
import ImageIO;
import XCTest;
@testable import IvratoCore;

///
/// DYMO LetraTag Encoder Tests.
///
/// Locks the physically measured LT-200B profile and verified wire payload.
/// Changes here should correspond to another measured hardware calibration.
///
/// - Since: 1.0.0
///
internal final class DYMOLetraTagEncoderTests: XCTestCase {
    ///
    /// DYMO LetraTag Encoder Tests - Formats Advertised MAC Address.
    ///
    /// The LT-200B's local name carries the address users can compare when
    /// several printers are nearby. Invalid or unrelated names stay hidden.
    ///
    /// - Since: 1.0.0
    ///
    internal func testFormatsAdvertisedMACAddress() {
        XCTAssertEqual(
            DYMOLetraTagProfile.macAddress(fromAdvertisedName: "Letratag DC0675EB1302"),
            "DC:06:75:EB:13:02"
        );
        XCTAssertEqual(
            DYMOLetraTagProfile.macAddress(fromAdvertisedName: "letratag 10b41d8220fe"),
            "10:B4:1D:82:20:FE"
        );
        XCTAssertNil(DYMOLetraTagProfile.macAddress(fromAdvertisedName: "Letratag nearby"));
        XCTAssertNil(DYMOLetraTagProfile.macAddress(fromAdvertisedName: "Another DC0675EB1302"));
    }

    ///
    /// DYMO LetraTag Encoder Tests - Uses Calibrated Media Dimensions.
    ///
    /// The editable band stays separate from full 12 mm tape and cut margins.
    /// These values drive both WYSIWYG layout and adapter validation.
    ///
    /// - Since: 1.0.0
    ///
    internal func testUsesCalibratedMediaDimensions() throws {
        let printArea = DYMOLetraTagProfile.printArea;
        let mediaLayout = try XCTUnwrap(printArea.mediaLayout);

        XCTAssertEqual(printArea.widthMillimeters, 15.875, accuracy: 0.0001);
        XCTAssertEqual(printArea.heightMillimeters, 4.7625, accuracy: 0.0001);
        XCTAssertEqual(printArea.renderPixelsPerMillimeter, 160 / 25.4, accuracy: 0.0001);
        XCTAssertEqual(printArea.colorMode, .monochrome);
        XCTAssertEqual(mediaLayout.widthMillimeters, 33.875, accuracy: 0.0001);
        XCTAssertEqual(mediaLayout.heightMillimeters, 12, accuracy: 0.0001);
        XCTAssertEqual(mediaLayout.leadingMarginMillimeters, 9, accuracy: 0.0001);
        XCTAssertEqual(mediaLayout.trailingMarginMillimeters, 9, accuracy: 0.0001);
        XCTAssertEqual(mediaLayout.defaultOptionID, "white-paper");

        let widthRange = try XCTUnwrap(printArea.widthRange);
        XCTAssertEqual(widthRange.minimumMillimeters, 15.875, accuracy: 0.0001);
        XCTAssertEqual(widthRange.maximumMillimeters, 50.64125, accuracy: 0.0001);

        let maximumArea = try XCTUnwrap(
            printArea.resolvingWidth(widthRange.maximumMillimeters)
        );
        XCTAssertEqual(maximumArea.outputWidthMillimeters, 68.64125, accuracy: 0.0001);
    }

    ///
    /// DYMO LetraTag Encoder Tests - Encodes Verified Black Raster.
    ///
    /// A solid 100 by 30 source produces the measured 824-byte body, duplicated
    /// feed columns, centered 30-row bit frame, and observed write sizes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testEncodesVerifiedBlackRaster() throws {
        let project = DesignProject(
            title: "Black calibration",
            canvasWidthMillimeters: DYMOLetraTagProfile.printableWidthMillimeters,
            canvasHeightMillimeters: DYMOLetraTagProfile.printableHeightMillimeters,
            backgroundColor: DesignColor(red: 0, green: 0, blue: 0)
        );
        let sourceData = try DesignRasterizer.render(
            project: project,
            imageData: nil,
            pixelsPerMillimeter: DYMOLetraTagProfile.logicalDotsPerInch / 25.4
        );
        let preparedJob = try DYMOLetraTagEncoder.prepare(imageData: sourceData);
        let writes = try DYMOLetraTagEncoder.makeWrites(
            bodyData: preparedJob.bodyData,
            maximumWriteLength: 512
        );
        let writeLengths = writes.map { writeData in writeData.count };
        let prefix = Array(preparedJob.bodyData.prefix(18));
        let firstColumns = Array(preparedJob.bodyData.subdata(in: 18..<26));
        let suffix = Array(preparedJob.bodyData.suffix(6));

        XCTAssertEqual(preparedJob.bodyData.count, 824);
        XCTAssertEqual(writeLengths, [9, 501, 327]);
        XCTAssertEqual(Array(writes[0]), [0xFF, 0xF0, 0x12, 0x34, 0x38, 0x03, 0x00, 0x00, 0x70]);
        XCTAssertEqual(prefix, [
            0x1B, 0x73, 0x9A, 0x02, 0x00, 0x00,
            0x1B, 0x44, 0x01, 0x02,
            0xC8, 0x00, 0x00, 0x00,
            0x20, 0x00, 0x00, 0x00,
        ]);
        XCTAssertEqual(firstColumns, [
            0xFE, 0xFF, 0xFF, 0x7F,
            0xFE, 0xFF, 0xFF, 0x7F,
        ]);
        XCTAssertEqual(suffix, [0x1B, 0x45, 0x1B, 0x41, 0x1B, 0x51]);
        XCTAssertEqual(writes[1][0], 0);
        XCTAssertEqual(writes[2][0], 1);
        XCTAssertEqual(Array(writes[2].suffix(2)), [0x12, 0x34]);

        let previewSource = try XCTUnwrap(
            CGImageSourceCreateWithData(preparedJob.previewImageData as CFData, nil)
        );
        let previewImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(previewSource, 0, nil));
        XCTAssertEqual(previewImage.width, 100);
        XCTAssertEqual(previewImage.height, 30);
    }

    ///
    /// DYMO LetraTag Encoder Tests - Encodes Verified Maximum Raster.
    ///
    /// The physically tested 319-column boundary must declare 638 wire columns
    /// and split its 2,576-byte body without changing the 100-column fixture.
    ///
    /// - Since: 1.0.0
    ///
    internal func testEncodesVerifiedMaximumRaster() throws {
        let project = DesignProject(
            title: "Long black calibration",
            canvasWidthMillimeters: DYMOLetraTagProfile.maximumPrintableWidthMillimeters,
            canvasHeightMillimeters: DYMOLetraTagProfile.printableHeightMillimeters,
            backgroundColor: DesignColor(red: 0, green: 0, blue: 0)
        );
        let sourceData = try DesignRasterizer.render(
            project: project,
            imageData: nil,
            pixelsPerMillimeter: DYMOLetraTagProfile.logicalDotsPerInch / 25.4
        );
        let preparedJob = try DYMOLetraTagEncoder.prepare(imageData: sourceData);
        let writes = try DYMOLetraTagEncoder.makeWrites(
            bodyData: preparedJob.bodyData,
            maximumWriteLength: 512
        );

        XCTAssertEqual(preparedJob.bodyData.count, 2_576);
        XCTAssertEqual(writes.map { writeData in writeData.count }, [
            9,
            501,
            501,
            501,
            501,
            501,
            79,
        ]);
        XCTAssertEqual(Array(writes[0]), [
            0xFF, 0xF0, 0x12, 0x34, 0x10, 0x0A, 0x00, 0x00, 0x4F,
        ]);
        XCTAssertEqual(Array(preparedJob.bodyData.prefix(18)), [
            0x1B, 0x73, 0x9A, 0x02, 0x00, 0x00,
            0x1B, 0x44, 0x01, 0x02,
            0x7E, 0x02, 0x00, 0x00,
            0x20, 0x00, 0x00, 0x00,
        ]);
        let finalWrite = try XCTUnwrap(writes.last);
        XCTAssertEqual(Array(finalWrite.suffix(2)), [0x12, 0x34]);

        let previewSource = try XCTUnwrap(
            CGImageSourceCreateWithData(preparedJob.previewImageData as CFData, nil)
        );
        let previewImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(previewSource, 0, nil));
        XCTAssertEqual(previewImage.width, 319);
        XCTAssertEqual(previewImage.height, 30);
    }

    ///
    /// DYMO LetraTag Encoder Tests - Resolves Long Text Width.
    ///
    /// Device-neutral text may request more room, while the profile supplies the
    /// whole-pixel range and complete cut-label geometry.
    ///
    /// - Since: 1.0.0
    ///
    internal func testResolvesLongTextInsideDeviceRange() throws {
        let project = DesignProject(
            title: "Long label",
            category: .label,
            canvasWidthMillimeters: 100,
            canvasHeightMillimeters: 30,
            text: "A B C D E F G H I J K L M N O P",
            fontSize: 28,
            fontFamily: "Helvetica"
        );
        let resolvedArea = PrintAreaResolver.resolve(
            DYMOLetraTagProfile.printArea,
            for: project,
            imageData: nil
        );
        let logicalWidth = try XCTUnwrap(
            DYMOLetraTagProfile.logicalWidthPixels(
                forPrintableWidth: resolvedArea.widthMillimeters
            )
        );

        XCTAssertGreaterThan(logicalWidth, DYMOLetraTagProfile.minimumLogicalWidthPixels);
        XCTAssertLessThanOrEqual(logicalWidth, DYMOLetraTagProfile.maximumLogicalWidthPixels);
        XCTAssertEqual(
            resolvedArea.outputWidthMillimeters,
            resolvedArea.widthMillimeters + 18,
            accuracy: 0.0001
        );
    }

    ///
    /// DYMO LetraTag Encoder Tests - Preserves Label Text At Device Resolution.
    ///
    /// The exact 100 by 30 raster used by the LT-200B must contain the label
    /// text before and after monochrome preparation. A valid but blank PNG
    /// would otherwise leave print preview enabled while wasting tape.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPreservesLabelTextAtDeviceResolution() throws {
        let project = DesignProject(
            title: "Diagnostic label",
            category: .label,
            canvasWidthMillimeters: DYMOLetraTagProfile.printableWidthMillimeters,
            canvasHeightMillimeters: DYMOLetraTagProfile.printableHeightMillimeters,
            text: "L 1 R",
            fontSize: 11,
            fontFamily: "Helvetica",
            textAlignment: .center,
            textColor: DesignColor(red: 0, green: 0, blue: 0),
            backgroundColor: DesignColor(red: 1, green: 1, blue: 1)
        );
        let sourceData = try DesignRasterizer.render(
            project: project,
            imageData: nil,
            pixelsPerMillimeter: DYMOLetraTagProfile.logicalDotsPerInch / 25.4
        );
        let preparedJob = try DYMOLetraTagEncoder.prepare(imageData: sourceData);

        XCTAssertTrue(try containsInk(in: sourceData));
        XCTAssertTrue(try containsInk(in: preparedJob.previewImageData));
    }

    ///
    /// DYMO LetraTag Encoder Tests - Preserves Source Row Orientation.
    ///
    /// A prepared job must keep the top and bottom rows from the source raster
    /// in the same places. This prevents previews and physical output from
    /// silently turning an asymmetric label upside down.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPreservesSourceRowOrientation() throws {
        let sourceData = try makeAsymmetricRaster();
        let preparedJob = try DYMOLetraTagEncoder.prepare(imageData: sourceData);

        XCTAssertEqual(
            try inkBounds(in: preparedJob.previewImageData),
            try inkBounds(in: sourceData)
        );
    }

    ///
    /// DYMO LetraTag Encoder Tests - Rejects Uncalibrated Raster Size.
    ///
    /// The adapter must not silently resize content outside its verified
    /// 100-through-319 by 30 logical-pixel range.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsUncalibratedRasterSize() throws {
        let pixelsPerMillimeter = DYMOLetraTagProfile.logicalDotsPerInch / 25.4;
        let invalidPixelSizes = [
            (99, DYMOLetraTagProfile.logicalHeightPixels),
            (320, DYMOLetraTagProfile.logicalHeightPixels),
            (DYMOLetraTagProfile.minimumLogicalWidthPixels, 29),
        ];

        for (width, height) in invalidPixelSizes {
            let project = DesignProject(
                title: "Wrong size",
                canvasWidthMillimeters: Double(width) / pixelsPerMillimeter,
                canvasHeightMillimeters: Double(height) / pixelsPerMillimeter
            );
            let sourceData = try DesignRasterizer.render(
                project: project,
                imageData: nil,
                pixelsPerMillimeter: pixelsPerMillimeter
            );

            XCTAssertThrowsError(try DYMOLetraTagEncoder.prepare(imageData: sourceData)) { error in
                guard case DYMOLetraTagError.invalidRaster = error else {
                    XCTFail("Unexpected error for \(width) by \(height): \(error)");
                    return;
                }
            };
        }
    }

    ///
    /// DYMO LetraTag Encoder Tests - Contains Ink.
    ///
    /// Normalizes an encoded image and reports whether it contains a pixel
    /// dark enough to produce a visible thermal dot.
    ///
    /// - Parameter imageData: Encoded source or prepared preview image.
    /// - Returns: Whether the image contains visible ink.
    /// - Throws: When the image cannot be decoded.
    ///
    /// - Since: 1.0.0
    ///
    private func containsInk(in imageData: Data) throws -> Bool {
        return try inkBounds(in: imageData) != nil;
    }

    ///
    /// DYMO LetraTag Encoder Tests - Ink Bounds.
    ///
    /// Finds visible pixels after normalizing an encoded image to RGBA.
    ///
    /// - Parameter imageData: Encoded source or prepared preview image.
    /// - Returns: Bounds of visible ink, or nil for an empty raster.
    /// - Throws: When the image cannot be decoded.
    ///
    /// - Since: 1.0.0
    ///
    private func inkBounds(in imageData: Data) throws -> CGRect? {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(imageData as CFData, nil));
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
        let bytesPerPixel = 4;
        let bytesPerRow = image.width * bytesPerPixel;
        var pixels = [UInt8](repeating: 255, count: bytesPerRow * image.height);
        let context = try XCTUnwrap(
            CGContext(
                data: &pixels,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        );
        context.setBlendMode(.copy);
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height));

        var minimumX = image.width;
        var minimumY = image.height;
        var maximumX = -1;
        var maximumY = -1;

        for y in 0..<image.height {
            for x in 0..<image.width {
                let offset = y * bytesPerRow + x * bytesPerPixel;
                let isInk = pixels[offset] < 225
                    || pixels[offset + 1] < 225
                    || pixels[offset + 2] < 225;

                if isInk {
                    minimumX = min(minimumX, x);
                    minimumY = min(minimumY, y);
                    maximumX = max(maximumX, x);
                    maximumY = max(maximumY, y);
                }
            }
        }

        guard maximumX >= minimumX, maximumY >= minimumY else {
            return nil;
        }

        return CGRect(
            x: minimumX,
            y: minimumY,
            width: maximumX - minimumX + 1,
            height: maximumY - minimumY + 1
        );
    }

    ///
    /// DYMO LetraTag Encoder Tests - Make Asymmetric Raster.
    ///
    /// Creates an exact-size high-contrast marker near one edge so a vertical
    /// inversion cannot pass through symmetric text or background fixtures.
    ///
    /// - Returns: Encoded 100 by 30 PNG data.
    /// - Throws: When the fixture image cannot be encoded.
    ///
    /// - Since: 1.0.0
    ///
    private func makeAsymmetricRaster() throws -> Data {
        let width = DYMOLetraTagProfile.logicalWidthPixels;
        let height = DYMOLetraTagProfile.logicalHeightPixels;
        let bytesPerPixel = 4;
        var pixels = [UInt8](repeating: 255, count: width * height * bytesPerPixel);

        for y in 2..<6 {
            for x in 8..<20 {
                let offset = (y * width + x) * bytesPerPixel;
                pixels[offset] = 0;
                pixels[offset + 1] = 0;
                pixels[offset + 2] = 0;
                pixels[offset + 3] = 255;
            }
        }

        let provider = try XCTUnwrap(CGDataProvider(data: Data(pixels) as CFData));
        let image = try XCTUnwrap(
            CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * bytesPerPixel,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGBitmapInfo.byteOrder32Big.rawValue
                        | CGImageAlphaInfo.premultipliedLast.rawValue
                ),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        );
        let output = NSMutableData();
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil)
        );
        CGImageDestinationAddImage(destination, image, nil);
        XCTAssertTrue(CGImageDestinationFinalize(destination));
        return output as Data;
    }
}
