import Foundation;
import ImageIO;
import UniformTypeIdentifiers;
import XCTest;
@testable import IvratoCore;

///
/// Scan Image Processor Tests.
///
/// Exercises the review pipeline with a real encoded simulated scan.
/// The test checks output geometry and preservation of source bytes.
///
/// - Since: 1.0.0
///
internal final class ScanImageProcessorTests: XCTestCase {
    ///
    /// Scan Image Processor Tests - Crops Rotates And Saves Separate Copy.
    ///
    /// Uses the scanner adapter's PNG through processing and local storage.
    /// An edit cycle must retain the exact acquired bytes for original export.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCropsRotatesAndSavesSeparateCopy() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);
        defer {
            try? FileManager.default.removeItem(at: rootURL);
        }

        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let library = JobLibrary(rootURL: rootURL);
        let record = try await library.saveScan(result, title: "Review sample", device: device);
        let settings = ScanEditSettings(
            crop: ScanCropInsets(left: 0.1, right: 0.1, top: 0.1, bottom: 0.1),
            clockwiseQuarterTurns: 1,
            brightness: 0.1,
            contrast: 1.2
        );
        let edited = try ScanImageProcessor.render(result.imageData, settings: settings);
        let editedSource = try XCTUnwrap(CGImageSourceCreateWithData(edited as CFData, nil));
        let editedImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(editedSource, 0, nil));
        let editedURL = try await library.saveScanEdit(
            for: record,
            settings: settings,
            editedImageData: edited
        );
        let reopenedSettings = try await library.scanEditSettings(for: record);
        let reopenedEditedURL = await library.editedScanURL(for: record);
        let reopenedOriginal = try await library.artifactData(for: record);

        XCTAssertEqual(editedImage.width, 320);
        XCTAssertEqual(editedImage.height, 512);
        XCTAssertEqual(reopenedSettings, settings);
        XCTAssertEqual(reopenedEditedURL, editedURL);
        XCTAssertEqual(reopenedOriginal, result.imageData);
        XCTAssertNotEqual(try Data(contentsOf: editedURL), reopenedOriginal);
    }

    ///
    /// Scan Image Processor Tests - Detects Visible Photo Boundary.
    ///
    /// Confirms automatic crop returns a usable suggestion on a scan-like image.
    /// Users can still override its four edges in the review interface.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDetectsVisiblePhotoBoundary() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let perspectiveCrop = try XCTUnwrap(
            ScanImageProcessor.detectPerspectiveCrop(in: result.imageData)
        );
        let crop = perspectiveCrop.boundingInsets;

        XCTAssertTrue(perspectiveCrop.isValid);
        XCTAssertGreaterThan(crop.left + crop.right + crop.top + crop.bottom, 0);
        XCTAssertLessThan(crop.left + crop.right, 1);
        XCTAssertLessThan(crop.top + crop.bottom, 1);
    }

    ///
    /// Scan Image Processor Tests - Corrects Perspective Crop.
    ///
    /// Four independent corners must create a valid rectangular PNG while the
    /// complete source remains untouched.
    ///
    /// - Since: 1.0.0
    ///
    internal func testCorrectsPerspectiveCrop() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let originalData = result.imageData;
        let source = try XCTUnwrap(CGImageSourceCreateWithData(result.imageData as CFData, nil));
        let sourceImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
        let perspectiveCrop = ScanCropQuadrilateral(
            topLeft: ScanCropPoint(x: 0.12, y: 0.08),
            topRight: ScanCropPoint(x: 0.84, y: 0.14),
            bottomRight: ScanCropPoint(x: 0.9, y: 0.88),
            bottomLeft: ScanCropPoint(x: 0.08, y: 0.82)
        );
        let settings = ScanEditSettings(perspectiveCrop: perspectiveCrop);
        let rendered = try ScanImageProcessor.render(result.imageData, settings: settings);
        let renderedSource = try XCTUnwrap(CGImageSourceCreateWithData(rendered as CFData, nil));
        let renderedImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(renderedSource, 0, nil));

        XCTAssertTrue(perspectiveCrop.isValid);
        XCTAssertGreaterThan(renderedImage.width, 1);
        XCTAssertGreaterThan(renderedImage.height, 1);
        XCTAssertLessThan(renderedImage.width, sourceImage.width);
        XCTAssertLessThan(renderedImage.height, sourceImage.height);
        XCTAssertEqual(result.imageData, originalData);
    }

    ///
    /// Scan Image Processor Tests - Rejects Crossed Perspective Crop.
    ///
    /// Invalid corner ordering must fail before Core Image receives it.
    ///
    /// - Since: 1.0.0
    ///
    internal func testRejectsCrossedPerspectiveCrop() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let crossedCrop = ScanCropQuadrilateral(
            topLeft: ScanCropPoint(x: 0.1, y: 0.1),
            topRight: ScanCropPoint(x: 0.9, y: 0.9),
            bottomRight: ScanCropPoint(x: 0.9, y: 0.1),
            bottomLeft: ScanCropPoint(x: 0.1, y: 0.9)
        );

        XCTAssertFalse(crossedCrop.isValid);
        XCTAssertThrowsError(
            try ScanImageProcessor.render(
                result.imageData,
                settings: ScanEditSettings(perspectiveCrop: crossedCrop)
            )
        ) { error in
            XCTAssertEqual(
                error as? ScanImageProcessingError,
                ScanImageProcessingError.invalidCrop
            );
        };
    }

    ///
    /// Scan Image Processor Tests - Decodes Legacy Crop Settings.
    ///
    /// Edit metadata written before perspective crops existed must continue to
    /// reopen through the axis aligned compatibility path.
    ///
    /// - Since: 1.0.0
    ///
    internal func testDecodesLegacyCropSettings() throws {
        let data = try XCTUnwrap(
            """
            {
              "brightness": 0.1,
              "clockwiseQuarterTurns": 1,
              "contrast": 1.2,
              "crop": {
                "bottom": 0.4,
                "left": 0.1,
                "right": 0.2,
                "top": 0.3
              }
            }
            """.data(using: .utf8)
        );
        let settings = try JSONDecoder().decode(ScanEditSettings.self, from: data);

        XCTAssertNil(settings.perspectiveCrop);
        XCTAssertEqual(settings.crop, ScanCropInsets(left: 0.1, right: 0.2, top: 0.3, bottom: 0.4));
        XCTAssertEqual(settings.clockwiseQuarterTurns, 1);
    }

    ///
    /// Scan Image Processor Tests - Matches Preview And Export Orientation.
    ///
    /// Embeds orientation metadata in a JPEG to exercise both render sizes.
    /// Crop and rotation must use the same visual coordinates at either size.
    ///
    /// - Since: 1.0.0
    ///
    internal func testMatchesPreviewAndExportOrientation() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let source = try XCTUnwrap(CGImageSourceCreateWithData(result.imageData as CFData, nil));
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
        let jpegData = NSMutableData();
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(
            jpegData as CFMutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ));
        CGImageDestinationAddImage(
            destination,
            image,
            [kCGImagePropertyOrientation: 6] as CFDictionary
        );
        XCTAssertTrue(CGImageDestinationFinalize(destination));

        let fullData = try ScanImageProcessor.render(jpegData as Data, settings: ScanEditSettings());
        let previewData = try ScanImageProcessor.render(
            jpegData as Data,
            settings: ScanEditSettings(),
            maximumDimension: 1200
        );
        let fullSource = try XCTUnwrap(CGImageSourceCreateWithData(fullData as CFData, nil));
        let previewSource = try XCTUnwrap(CGImageSourceCreateWithData(previewData as CFData, nil));
        let fullImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(fullSource, 0, nil));
        let previewImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(previewSource, 0, nil));

        XCTAssertEqual(fullImage.width, 400);
        XCTAssertEqual(fullImage.height, 640);
        XCTAssertEqual(previewImage.width, fullImage.width);
        XCTAssertEqual(previewImage.height, fullImage.height);
    }

    ///
    /// Scan Image Processor Tests - Preserves Physical Resolution.
    ///
    /// A crop or rotation must keep scanner DPI metadata so other apps retain
    /// the image's measured print size. Quarter turns swap unequal axes.
    ///
    /// - Since: 1.0.0
    ///
    internal func testPreservesPhysicalResolution() async throws {
        let scanner = SimulatedScannerAdapter();
        let devices = try await scanner.discover();
        let device = try XCTUnwrap(devices.first);
        let result = try await scanner.scan(on: device);
        let source = try XCTUnwrap(CGImageSourceCreateWithData(result.imageData as CFData, nil));
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil));
        let sourceData = NSMutableData();
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(
            sourceData as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ));
        CGImageDestinationAddImage(
            destination,
            image,
            [
                kCGImagePropertyDPIWidth: 300,
                kCGImagePropertyDPIHeight: 600,
            ] as CFDictionary
        );
        XCTAssertTrue(CGImageDestinationFinalize(destination));

        let rendered = try ScanImageProcessor.render(
            sourceData as Data,
            settings: ScanEditSettings(clockwiseQuarterTurns: 1)
        );
        let renderedSource = try XCTUnwrap(CGImageSourceCreateWithData(rendered as CFData, nil));
        let properties = try XCTUnwrap(
            CGImageSourceCopyPropertiesAtIndex(renderedSource, 0, nil) as? [CFString: Any]
        );
        let widthDPI = try XCTUnwrap(properties[kCGImagePropertyDPIWidth] as? NSNumber);
        let heightDPI = try XCTUnwrap(properties[kCGImagePropertyDPIHeight] as? NSNumber);

        XCTAssertEqual(widthDPI.doubleValue, 600, accuracy: 1);
        XCTAssertEqual(heightDPI.doubleValue, 300, accuracy: 1);
    }
}
