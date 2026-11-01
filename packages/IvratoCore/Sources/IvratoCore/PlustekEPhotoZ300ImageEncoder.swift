import CoreGraphics;
import Foundation;
import ImageIO;
import UniformTypeIdentifiers;

///
/// Plustek ePhoto Z300 Raw Scan.
///
/// Keeps scanner RGB bytes with the physical geometry needed for lossless
/// encoding. The original canvas includes transport margins for later cropping.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300RawScan: Sendable {
    internal let pixelWidth: Int;
    internal let pixelHeight: Int;
    internal let dotsPerInch: Int;
    internal let channelLineSeparation: Int;
    internal let imageData: Data;
}

///
/// Plustek ePhoto Z300 Image Encoder Error.
///
/// Rejects inconsistent geometry before image bytes reach the project library.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300ImageEncoderError: LocalizedError, Equatable, Sendable {
    case invalidGeometry;
    case imageCreationFailed;
    case destinationCreationFailed;
    case finalizationFailed;

    ///
    /// Plustek ePhoto Z300 Image Encoder Error - Error Description.
    ///
    /// Gives the app a stable message without exposing Core Graphics internals.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .invalidGeometry: do {
                return String(localized: "The Plustek ePhoto Z300 returned inconsistent image geometry.", bundle: .module);
            }

            case .imageCreationFailed: do {
                return String(localized: "The Plustek ePhoto Z300 image could not be created.", bundle: .module);
            }

            case .destinationCreationFailed: do {
                return String(localized: "The Plustek ePhoto Z300 PNG destination could not be created.", bundle: .module);
            }

            case .finalizationFailed: do {
                return String(localized: "The Plustek ePhoto Z300 PNG could not be finalized.", bundle: .module);
            }
        }
    }
}

///
/// Plustek ePhoto Z300 Image Encoder.
///
/// Registers the M21U's three sensor rows, corrects horizontal byte order, and
/// writes a PNG carrying physical resolution metadata. It never crops or
/// replaces the original scan.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300ImageEncoder {
    ///
    /// Plustek ePhoto Z300 Image Encoder - Encode PNG.
    ///
    /// Registers and mirrors the RGB rows, then encodes the scanner canvas.
    ///
    /// - Parameter scan: Raw interleaved RGB scan.
    /// - Returns: Encoded PNG data.
    /// - Throws: A geometry or image encoding error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func encodePNG(
        _ scan: PlustekEPhotoZ300RawScan
    ) throws -> Data {
        let bytesPerPixel = 3;
        let bytesPerRow = scan.pixelWidth * bytesPerPixel;
        let expectedLength = bytesPerRow * scan.pixelHeight;
        let registeredPixelHeight = scan.pixelHeight - (scan.channelLineSeparation * 2);
        guard scan.pixelWidth > 0,
              scan.pixelHeight > 0,
              scan.dotsPerInch > 0,
              scan.channelLineSeparation >= 0,
              registeredPixelHeight > 0,
              scan.imageData.count == expectedLength else {
            throw PlustekEPhotoZ300ImageEncoderError.invalidGeometry;
        }

        let correctedData = registeredAndHorizontallyMirroredData(
            scan.imageData,
            pixelWidth: scan.pixelWidth,
            pixelHeight: scan.pixelHeight,
            channelLineSeparation: scan.channelLineSeparation
        );
        guard let provider = CGDataProvider(data: correctedData as CFData),
              let image = CGImage(
                  width: scan.pixelWidth,
                  height: registeredPixelHeight,
                  bitsPerComponent: 8,
                  bitsPerPixel: 24,
                  bytesPerRow: bytesPerRow,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent
              ) else {
            throw PlustekEPhotoZ300ImageEncoderError.imageCreationFailed;
        }

        let output = NSMutableData();
        guard let destination = CGImageDestinationCreateWithData(
            output,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw PlustekEPhotoZ300ImageEncoderError.destinationCreationFailed;
        }

        let properties: [CFString: Any] = [
            kCGImagePropertyDPIWidth: scan.dotsPerInch,
            kCGImagePropertyDPIHeight: scan.dotsPerInch,
        ];
        CGImageDestinationAddImage(destination, image, properties as CFDictionary);

        guard CGImageDestinationFinalize(destination) else {
            throw PlustekEPhotoZ300ImageEncoderError.finalizationFailed;
        }

        return output as Data;
    }

    ///
    /// Plustek ePhoto Z300 Image Encoder - Registered And Mirrored Data.
    ///
    /// Aligns the physically separated red, green, and blue CIS rows while
    /// reversing whole pixels into the scanner's visual orientation.
    ///
    /// - Parameters:
    ///   - data: Source RGB bytes.
    ///   - pixelWidth: Pixels in each row.
    ///   - pixelHeight: Row count.
    ///   - channelLineSeparation: Lines between adjacent color sensors.
    /// - Returns: Registered and horizontally corrected RGB bytes.
    ///
    /// - Since: 1.0.0
    ///
    internal static func registeredAndHorizontallyMirroredData(
        _ data: Data,
        pixelWidth: Int,
        pixelHeight: Int,
        channelLineSeparation: Int
    ) -> Data {
        let bytesPerPixel = 3;
        let bytesPerRow = pixelWidth * bytesPerPixel;
        let registeredPixelHeight = pixelHeight - (channelLineSeparation * 2);
        guard pixelWidth > 0,
              pixelHeight > 0,
              channelLineSeparation >= 0,
              registeredPixelHeight > 0,
              data.count == bytesPerRow * pixelHeight else {
            return Data();
        }

        let sourceBytes = [UInt8](data);
        var outputBytes = [UInt8](
            repeating: 0,
            count: bytesPerRow * registeredPixelHeight
        );
        for rowIndex in 0..<registeredPixelHeight {
            let outputRowOffset = rowIndex * bytesPerRow;
            let redRowOffset = (rowIndex + (channelLineSeparation * 2)) * bytesPerRow;
            let greenRowOffset = (rowIndex + channelLineSeparation) * bytesPerRow;
            let blueRowOffset = rowIndex * bytesPerRow;
            for destinationPixelIndex in 0..<pixelWidth {
                let sourcePixelIndex = pixelWidth - destinationPixelIndex - 1;
                let sourcePixelOffset = sourcePixelIndex * bytesPerPixel;
                let destinationOffset = outputRowOffset
                    + (destinationPixelIndex * bytesPerPixel);
                outputBytes[destinationOffset] = sourceBytes[
                    redRowOffset + sourcePixelOffset
                ];
                outputBytes[destinationOffset + 1] = sourceBytes[
                    greenRowOffset + sourcePixelOffset + 1
                ];
                outputBytes[destinationOffset + 2] = sourceBytes[
                    blueRowOffset + sourcePixelOffset + 2
                ];
            }
        }

        return Data(outputBytes);
    }
}
