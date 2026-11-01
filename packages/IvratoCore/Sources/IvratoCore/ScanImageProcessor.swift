import CoreGraphics;
import CoreImage;
import CoreImage.CIFilterBuiltins;
import Foundation;
import ImageIO;
import UniformTypeIdentifiers;
import Vision;

///
/// Scan Image Processing Error.
///
/// Gives scan review a clear error when an image cannot be decoded or saved.
/// Acquisition errors remain the responsibility of scanner adapters.
///
/// - Since: 1.0.0
///
public enum ScanImageProcessingError: LocalizedError, Equatable {
    case invalidImage;
    case invalidCrop;
    case outputFailed;

    ///
    /// Scan Image Processing Error - Error Description.
    ///
    /// Turns a processing failure into a message beside the review controls.
    /// The original file remains available even when editing fails.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .invalidImage: do {
                return String(localized: "This scan cannot be opened as an image.", bundle: .module);
            }

            case .invalidCrop: do {
                return String(localized: "The crop corners must form one uncrossed photo boundary.", bundle: .module);
            }

            case .outputFailed: do {
                return String(localized: "The edited scan could not be created.", bundle: .module);
            }
        }
    }
}

///
/// Scan Image Processor.
///
/// Applies the same non-destructive settings to a quick preview or full scan.
/// Rectangle detection is a starting suggestion that users can adjust.
///
/// - Since: 1.0.0
///
public enum ScanImageProcessor {
    ///
    /// Scan Image Processor - Detect Crop.
    ///
    /// Finds a likely rectangular photo border in the acquired image.
    /// A missing observation leaves manual crop controls available.
    ///
    /// - Since: 1.0.0
    ///
    public static func detectCrop(in data: Data) throws -> ScanCropInsets? {
        return try detectPerspectiveCrop(in: data)?.boundingInsets;
    }

    ///
    /// Scan Image Processor - Detect Perspective Crop.
    ///
    /// Preserves Vision's four detected corners instead of collapsing a skewed
    /// photo to its axis aligned bounding box.
    ///
    /// - Parameter data: Encoded scanner output.
    /// - Returns: A four-corner crop suggestion in visual top-left coordinates.
    ///
    /// - Since: 1.0.0
    ///
    public static func detectPerspectiveCrop(
        in data: Data
    ) throws -> ScanCropQuadrilateral? {
        let image = try decode(data, maximumDimension: 1600);
        let request = VNDetectRectanglesRequest();
        request.maximumObservations = 1;
        request.minimumConfidence = 0.5;
        request.minimumSize = 0.2;

        let handler = VNImageRequestHandler(ciImage: image, options: [:]);
        try handler.perform([request]);

        guard let rectangle = request.results?.first else {
            return nil;
        }

        let crop = ScanCropQuadrilateral(
            topLeft: visualPoint(rectangle.topLeft),
            topRight: visualPoint(rectangle.topRight),
            bottomRight: visualPoint(rectangle.bottomRight),
            bottomLeft: visualPoint(rectangle.bottomLeft)
        );
        return crop.isValid ? crop : nil;
    }

    ///
    /// Scan Image Processor - Render.
    ///
    /// Renders a downsampled PNG for preview or a full resolution PNG for export.
    /// The caller stores it separately so the acquired original stays intact.
    ///
    /// - Since: 1.0.0
    ///
    public static func render(
        _ data: Data,
        settings: ScanEditSettings,
        maximumDimension: Int? = nil
    ) throws -> Data {
        let sourceResolution = imageResolution(in: data);
        let image = try decode(data, maximumDimension: maximumDimension);
        let cropped = try croppedImage(image, settings: settings);
        let turns = ((settings.clockwiseQuarterTurns % 4) + 4) % 4;
        let orientations: [Int32] = [1, 6, 3, 8];
        let rotated = cropped.oriented(forExifOrientation: orientations[turns]);
        let controls = CIFilter.colorControls();
        controls.inputImage = rotated;
        controls.brightness = Float(max(-0.5, min(0.5, settings.brightness)));
        controls.contrast = Float(max(0.25, min(2, settings.contrast)));

        guard let output = controls.outputImage,
              let rendered = CIContext().createCGImage(output, from: output.extent) else {
            throw ScanImageProcessingError.outputFailed;
        }

        let destinationData = NSMutableData();

        guard let destination = CGImageDestinationCreateWithData(
            destinationData as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw ScanImageProcessingError.outputFailed;
        }

        var outputProperties: [CFString: Any] = [
            kCGImagePropertyOrientation: 1,
        ];

        if let sourceResolution = sourceResolution {
            let swapsAxes = turns % 2 == 1;
            outputProperties[kCGImagePropertyDPIWidth] = swapsAxes
                ? sourceResolution.height
                : sourceResolution.width;
            outputProperties[kCGImagePropertyDPIHeight] = swapsAxes
                ? sourceResolution.width
                : sourceResolution.height;
        }

        CGImageDestinationAddImage(destination, rendered, outputProperties as CFDictionary);

        guard CGImageDestinationFinalize(destination) else {
            throw ScanImageProcessingError.outputFailed;
        }

        return destinationData as Data;
    }

    ///
    /// Scan Image Processor - Cropped Image.
    ///
    /// Applies perspective correction when four corners are available and
    /// preserves legacy inset cropping for older saved edit settings.
    ///
    /// - Parameters:
    ///   - image: Oriented source image.
    ///   - settings: Non-destructive scan edits.
    /// - Returns: Cropped or perspective-corrected image.
    ///
    /// - Since: 1.0.0
    ///
    private static func croppedImage(
        _ image: CIImage,
        settings: ScanEditSettings
    ) throws -> CIImage {
        if let crop = settings.perspectiveCrop {
            guard crop.isValid else {
                throw ScanImageProcessingError.invalidCrop;
            }

            let filter = CIFilter.perspectiveCorrection();
            filter.inputImage = image;
            filter.topLeft = imagePoint(crop.topLeft, in: image.extent);
            filter.topRight = imagePoint(crop.topRight, in: image.extent);
            filter.bottomRight = imagePoint(crop.bottomRight, in: image.extent);
            filter.bottomLeft = imagePoint(crop.bottomLeft, in: image.extent);
            filter.crop = true;

            guard let output = filter.outputImage else {
                throw ScanImageProcessingError.outputFailed;
            }

            return output;
        }

        let width = image.extent.width;
        let height = image.extent.height;
        let crop = settings.crop;
        let left = max(0, min(0.9, crop.left));
        let right = max(0, min(0.9, crop.right));
        let top = max(0, min(0.9, crop.top));
        let bottom = max(0, min(0.9, crop.bottom));
        let cropRectangle = CGRect(
            x: image.extent.minX + width * left,
            y: image.extent.minY + height * bottom,
            width: max(1, width * (1 - left - right)),
            height: max(1, height * (1 - top - bottom))
        );
        return image.cropped(to: cropRectangle);
    }

    ///
    /// Scan Image Processor - Visual Point.
    ///
    /// Converts Vision's lower-left normalized coordinates to Ivrato's visual
    /// top-left coordinate system.
    ///
    /// - Since: 1.0.0
    ///
    private static func visualPoint(_ point: CGPoint) -> ScanCropPoint {
        return ScanCropPoint(
            x: max(0, min(1, Double(point.x))),
            y: max(0, min(1, 1 - Double(point.y)))
        );
    }

    ///
    /// Scan Image Processor - Image Point.
    ///
    /// Converts a normalized visual point to Core Image coordinates.
    ///
    /// - Since: 1.0.0
    ///
    private static func imagePoint(
        _ point: ScanCropPoint,
        in extent: CGRect
    ) -> CGPoint {
        return CGPoint(
            x: extent.minX + (extent.width * CGFloat(point.x)),
            y: extent.minY + (extent.height * CGFloat(1 - point.y))
        );
    }

    ///
    /// Scan Image Processor - Image Resolution.
    ///
    /// Reads physical resolution separately from orientation so rendered scans
    /// keep their measured size after crop, rotation, and tone adjustments.
    ///
    /// - Since: 1.0.0
    ///
    private static func imageResolution(in data: Data) -> (width: Double, height: Double)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyDPIWidth] as? NSNumber,
              let height = properties[kCGImagePropertyDPIHeight] as? NSNumber else {
            return nil;
        }

        return (width.doubleValue, height.doubleValue);
    }

    ///
    /// Scan Image Processor - Decode.
    ///
    /// Opens the original and optionally reduces it before interactive work.
    /// Full resolution rendering omits the thumbnail size.
    ///
    /// - Since: 1.0.0
    ///
    private static func decode(_ data: Data, maximumDimension: Int?) throws -> CIImage {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw ScanImageProcessingError.invalidImage;
        }

        let image: CGImage;

        if let maximumDimension = maximumDimension {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: maximumDimension,
            ];

            guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                throw ScanImageProcessingError.invalidImage;
            }

            image = thumbnail;
        } else {
            guard let original = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw ScanImageProcessingError.invalidImage;
            }

            image = original;
        }

        var orientation: Int32 = 1;

        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let orientationValue = properties[kCGImagePropertyOrientation] as? NSNumber {
            orientation = orientationValue.int32Value;
        }

        return CIImage(cgImage: image).oriented(forExifOrientation: orientation);
    }
}
