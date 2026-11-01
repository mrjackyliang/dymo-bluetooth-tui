import Foundation;
import ImageIO;
import XCTest;
@testable import IvratoCore;

///
/// Design Rasterizer Tests.
///
/// Exercises image design output through the shared print job path.
/// The stored artifact must match what the simulated adapter received.
///
/// - Since: 1.0.0
///
internal final class DesignRasterizerTests: XCTestCase {
    ///
    /// Design Rasterizer Tests - Prints Rendered Design.
    ///
    /// Uses a real PNG as the image layer under system-font text.
    /// Preview dimensions and saved bytes must survive routing unchanged.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPrintsRenderedDesign() async throws {
        let scanner = SimulatedScannerAdapter();
        let scanDevices = try await scanner.discover();
        let scanDevice = try XCTUnwrap(scanDevices.first);
        let scanned = try await scanner.scan(on: scanDevice);
        let project = DesignProject(
            title: "Photo label",
            category: .label,
            canvasWidthMillimeters: 90,
            canvasHeightMillimeters: 30,
            text: "Hello",
            fontFamily: "Helvetica",
            textAlignment: .trailing,
            textColor: DesignColor(red: 1, green: 1, blue: 1)
        );
        let rendered = try DesignRasterizer.render(project: project, imageData: scanned.imageData);
        let source = try XCTUnwrap(CGImageSourceCreateWithData(rendered as CFData, nil));
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
        let registry = DeviceRegistry(adapters: [SimulatedPrinterAdapter()]);
        let report = await registry.discover();
        let printer = try XCTUnwrap(report.devices.first);
        let request = PrintJobRequest(
            title: project.title,
            imageData: rendered,
            fileExtension: "png",
            designCategory: project.category,
            canvasWidthMillimeters: project.canvasWidthMillimeters,
            canvasHeightMillimeters: project.canvasHeightMillimeters
        );
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        try await registry.print(request, on: printer);
        let library = JobLibrary(rootURL: rootURL);
        let record = try await library.savePrint(request, device: printer);
        let artifact = try await library.artifactData(for: record);
        let restoredRecords = try await library.records();

        XCTAssertEqual(image.width, 360);
        XCTAssertEqual(image.height, 120);
        XCTAssertEqual(record.artifactFilename.split(separator: ".").last, "png");
        XCTAssertEqual(record.designCategory, .label);
        XCTAssertEqual(record.canvasWidthMillimeters, 90);
        XCTAssertEqual(record.canvasHeightMillimeters, 30);
        XCTAssertEqual(restoredRecords.first?.designCategory, .label);
        XCTAssertEqual(restoredRecords.first?.canvasWidthMillimeters, 90);
        XCTAssertEqual(artifact, rendered);
    }

    ///
    /// Design Rasterizer Tests - Decodes Legacy Job Metadata.
    ///
    /// Existing library records predate typed design and canvas fields.
    /// They must remain readable after the preview metadata is added.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDecodesLegacyJobMetadata() throws {
        let record = JobRecord(
            id: UUID(),
            kind: .printing,
            title: "Older print",
            deviceName: "Demo printer",
            createdAt: Date(),
            artifactFilename: "older.png",
            isSimulated: true
        );
        let encoded = try JSONEncoder().encode(record);
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any]);
        object.removeValue(forKey: "designCategory");
        object.removeValue(forKey: "canvasWidthMillimeters");
        object.removeValue(forKey: "canvasHeightMillimeters");
        let legacyData = try JSONSerialization.data(withJSONObject: object);
        let restored = try JSONDecoder().decode(JobRecord.self, from: legacyData);

        XCTAssertNil(restored.designCategory);
        XCTAssertNil(restored.canvasWidthMillimeters);
        XCTAssertNil(restored.canvasHeightMillimeters);
        XCTAssertNil(restored.scanSaveOption);
    }

    ///
    /// Design Rasterizer Tests - Rejects Unsupported Demo Print Area.
    ///
    /// An image job cannot use arbitrary dimensions even if the caller
    /// bypasses the editor and submits it directly to the adapter.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsUnsupportedDemoPrintArea() async throws {
        let printer = SimulatedPrinterAdapter();
        let devices = try await printer.discover();
        let device = try XCTUnwrap(devices.first);
        let scanner = SimulatedScannerAdapter();
        let scanDevices = try await scanner.discover();
        let scanDevice = try XCTUnwrap(scanDevices.first);
        let scanned = try await scanner.scan(on: scanDevice);
        let imageData = scanned.imageData;
        let request = PrintJobRequest(
            title: "Wrong size",
            imageData: imageData,
            fileExtension: "png",
            canvasWidthMillimeters: 100,
            canvasHeightMillimeters: 100
        );

        do {
            try await printer.print(request, on: device);
            XCTFail("Unsupported print area was accepted");
        } catch DeviceOperationError.unsupportedPrintArea {
            // Expected: the adapter's own area list is authoritative.
        }
    }

    ///
    /// Design Rasterizer Tests - Wraps Label Text To Canvas Width.
    ///
    /// A long label must occupy multiple rendered lines instead of continuing
    /// beyond the printable canvas width.
    ///
    /// - Since: 1.0.0
    ///
    internal func testWrapsLabelTextToCanvasWidth() throws {
        let singleLine = DesignProject(
            title: "Single line",
            category: .label,
            canvasWidthMillimeters: 100,
            canvasHeightMillimeters: 30,
            text: "Label",
            fontSize: 20,
            fontFamily: "Helvetica"
        );
        var wrapped = singleLine;
        wrapped.title = "Wrapped";
        wrapped.text = "Label text wraps across the printable width";

        let singleImage = try decodedImage(
            from: DesignRasterizer.render(project: singleLine, imageData: nil)
        );
        let wrappedImage = try decodedImage(
            from: DesignRasterizer.render(project: wrapped, imageData: nil)
        );
        let singleBounds = try XCTUnwrap(inkBounds(in: singleImage));
        let wrappedBounds = try XCTUnwrap(inkBounds(in: wrappedImage));

        XCTAssertGreaterThan(wrappedBounds.height, singleBounds.height * 1.5);
        XCTAssertLessThanOrEqual(wrappedBounds.maxX, CGFloat(wrappedImage.width));
    }

    ///
    /// Design Rasterizer Tests - Applies Image Placement.
    ///
    /// Non-destructive fit, scale, offset, rotation, and opacity values must
    /// change the raster while keeping the requested canvas dimensions.
    ///
    /// - Since: 1.0.0
    ///
    internal func testAppliesImagePlacement() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let source = try await scanner.scan(on: device);
        let base = DesignProject(
            title: "Image placement",
            category: .image,
            canvasWidthMillimeters: 100,
            canvasHeightMillimeters: 100,
            imagePlacement: DesignImagePlacement(contentMode: .fit)
        );
        var transformed = base;
        transformed.imagePlacement = DesignImagePlacement(
            contentMode: .fill,
            scale: 1.35,
            horizontalOffset: 0.3,
            verticalOffset: -0.2,
            rotationDegrees: 18,
            opacity: 0.7
        );

        let baseData = try DesignRasterizer.render(project: base, imageData: source.imageData);
        let transformedData = try DesignRasterizer.render(
            project: transformed,
            imageData: source.imageData
        );
        let baseImage = try decodedImage(from: baseData);
        let transformedImage = try decodedImage(from: transformedData);

        XCTAssertNotEqual(baseData, transformedData);
        XCTAssertEqual(baseImage.width, transformedImage.width);
        XCTAssertEqual(baseImage.height, transformedImage.height);
    }

    ///
    /// Design Rasterizer Tests - Decodes Legacy Paired Device.
    ///
    /// Existing pairings had no printAreas key and must still load so fresh
    /// adapter discovery can supply supported sizes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDecodesLegacyPairedDevice() throws {
        let descriptor = DeviceDescriptor(
            id: "legacy-printer",
            name: "Legacy Printer",
            adapterIdentifier: "legacy.adapter",
            capabilities: [.printing]
        );
        let encoded = try JSONEncoder().encode(descriptor);
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any]);
        object.removeValue(forKey: "printAreas");
        let restored = try JSONDecoder().decode(
            DeviceDescriptor.self,
            from: JSONSerialization.data(withJSONObject: object)
        );

        XCTAssertTrue(restored.printAreas.isEmpty);
        XCTAssertEqual(restored.id, descriptor.id);
    }

    ///
    /// Design Rasterizer Tests - Decodes Print Area Without Category.
    ///
    /// An older paired demo device can still decode after the print area
    /// gained an optional starting content category.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDecodesPrintAreaWithoutCategory() throws {
        let area = PrintArea(id: "old", name: "Old area", widthMillimeters: 90, heightMillimeters: 30);
        let encoded = try JSONEncoder().encode(area);
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any]);
        object.removeValue(forKey: "defaultDesignCategory");
        let restored = try JSONDecoder().decode(
            PrintArea.self,
            from: JSONSerialization.data(withJSONObject: object)
        );

        XCTAssertEqual(restored.defaultDesignCategory, .custom);
    }

    ///
    /// Design Rasterizer Tests - Decoded Image.
    ///
    /// - Parameter data: Encoded PNG bytes.
    /// - Returns: Decoded image.
    ///
    /// - Since: 1.0.0
    ///
    private func decodedImage(from data: Data) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil));
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
    }

    ///
    /// Design Rasterizer Tests - Ink Bounds.
    ///
    /// Finds non-white pixels in a normalized RGBA copy of a rendered label.
    ///
    /// - Parameter image: Rendered label image.
    /// - Returns: Bounds of visible text, or nil when the canvas is blank.
    ///
    /// - Since: 1.0.0
    ///
    private func inkBounds(in image: CGImage) -> CGRect? {
        let bytesPerPixel = 4;
        let bytesPerRow = image.width * bytesPerPixel;
        var pixels = [UInt8](repeating: 255, count: bytesPerRow * image.height);
        guard let context = CGContext(
            data: &pixels,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil;
        }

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
            x: CGFloat(minimumX),
            y: CGFloat(minimumY),
            width: CGFloat(maximumX - minimumX + 1),
            height: CGFloat(maximumY - minimumY + 1)
        );
    }
}
