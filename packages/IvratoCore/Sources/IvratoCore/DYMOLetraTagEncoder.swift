import CoreGraphics;
import Foundation;
import ImageIO;
import UniformTypeIdentifiers;

///
/// DYMO LetraTag Prepared Job.
///
/// Keeps the exact monochrome preview beside the body sent through Bluetooth.
/// The adapter uses both products from one deterministic preparation pass.
///
/// - Since: 1.0.0
///
internal struct DYMOLetraTagPreparedJob: Sendable {
    internal let previewImageData: Data;
    internal let bodyData: Data;
}

///
/// DYMO LetraTag Encoder.
///
/// Converts a calibrated variable-width by 30 image into the LT-200B wire
/// raster, directive body, checksum header, and negotiated Bluetooth writes.
///
/// - Since: 1.0.0
///
internal enum DYMOLetraTagEncoder {
    private static let wireHeightPixels: UInt32 = 32;
    private static let maximumProtocolChunkBytes: Int = 500;
    private static let magicBytes: [UInt8] = [0x12, 0x34];
    private static let bayerMatrix: [[Double]] = [
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ];

    ///
    /// DYMO LetraTag Encoder - Prepare.
    ///
    /// Validates the calibrated logical raster, applies ordered monochrome
    /// dithering, and creates preview and transport representations together.
    ///
    /// - Parameter imageData: Rendered source image inside the verified range.
    /// - Returns: Exact preview PNG and unchunked directive body.
    /// - Throws: An image decoding, size, or encoding error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func prepare(imageData: Data) throws -> DYMOLetraTagPreparedJob {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw DYMOLetraTagError.invalidRaster;
        }

        guard image.width >= DYMOLetraTagProfile.minimumLogicalWidthPixels,
              image.width <= DYMOLetraTagProfile.maximumLogicalWidthPixels,
              image.height == DYMOLetraTagProfile.logicalHeightPixels else {
            throw DYMOLetraTagError.invalidRaster;
        }

        let monochromePixels = try monochromePixels(from: image);
        let previewImageData = try encodePreviewPNG(
            pixels: monochromePixels,
            width: image.width
        );
        let rasterData = packWireRaster(
            pixels: monochromePixels,
            width: image.width
        );
        let bodyData = makeBody(
            rasterData: rasterData,
            logicalWidth: image.width
        );

        return DYMOLetraTagPreparedJob(
            previewImageData: previewImageData,
            bodyData: bodyData
        );
    }

    ///
    /// DYMO LetraTag Encoder - Make Writes.
    ///
    /// Splits the prepared directive body into indexed protocol chunks that
    /// also fit the current Core Bluetooth write-with-response limit.
    ///
    /// - Parameters:
    ///   - bodyData: Prepared directive body.
    ///   - maximumWriteLength: Negotiated Core Bluetooth write limit.
    /// - Returns: Header followed by indexed body chunks.
    /// - Throws: A write-limit error when no useful chunk can fit.
    ///
    /// - Since: 1.0.0
    ///
    internal static func makeWrites(
        bodyData: Data,
        maximumWriteLength: Int
    ) throws -> [Data] {
        let maximumBodyBytes = min(maximumProtocolChunkBytes, maximumWriteLength - 3);

        guard maximumBodyBytes > 0 else {
            throw DYMOLetraTagError.writeLimitTooSmall;
        }

        var headerBytes: [UInt8] = [
            0xFF,
            0xF0,
        ];
        headerBytes.append(contentsOf: magicBytes);
        headerBytes.append(contentsOf: littleEndianBytes(UInt32(bodyData.count)));
        let checksum = headerBytes.reduce(0) { partialResult, byte in
            partialResult + Int(byte)
        } & 0xFF;
        headerBytes.append(UInt8(checksum));

        var writes: [Data] = [Data(headerBytes)];
        var offset = 0;
        var chunkIndex = 0;

        while offset < bodyData.count {
            let remainingBytes = bodyData.count - offset;
            let currentByteCount = min(maximumBodyBytes, remainingBytes);
            let endOffset = offset + currentByteCount;
            let protocolIndex = (chunkIndex >= 27) ? chunkIndex + 1 : chunkIndex;

            guard protocolIndex <= Int(UInt8.max) else {
                throw DYMOLetraTagError.writeFailed;
            }

            var chunk = Data([UInt8(protocolIndex)]);
            chunk.append(bodyData.subdata(in: offset..<endOffset));

            if endOffset == bodyData.count {
                chunk.append(contentsOf: magicBytes);
            }

            writes.append(chunk);
            offset = endOffset;
            chunkIndex += 1;
        }

        return writes;
    }

    ///
    /// DYMO LetraTag Encoder - Monochrome Pixels.
    ///
    /// Composites transparent input over unprinted white material and applies
    /// a deterministic four-by-four ordered dither for images and text edges.
    ///
    /// - Parameter image: Decoded source image.
    /// - Returns: Top-to-bottom monochrome logical pixels.
    /// - Throws: A bitmap context allocation error.
    ///
    /// - Since: 1.0.0
    ///
    private static func monochromePixels(from image: CGImage) throws -> [Bool] {
        let width = image.width;
        let height = image.height;
        let colorSpace = CGColorSpaceCreateDeviceRGB();
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue
            | CGImageAlphaInfo.premultipliedLast.rawValue;

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw DYMOLetraTagError.encodingFailed;
        }

        context.setFillColor(gray: 1, alpha: 1);
        context.fill(CGRect(x: 0, y: 0, width: width, height: height));
        context.interpolationQuality = .none;
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height));

        guard let contextData = context.data else {
            throw DYMOLetraTagError.encodingFailed;
        }

        let byteCount = width * height * 4;
        let bytes = contextData.bindMemory(to: UInt8.self, capacity: byteCount);
        var pixels = [Bool](repeating: false, count: width * height);

        for y in 0..<height {
            for x in 0..<width {
                let byteOffset = (y * width + x) * 4;
                let red = Double(bytes[byteOffset]);
                let green = Double(bytes[byteOffset + 1]);
                let blue = Double(bytes[byteOffset + 2]);
                let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue;
                let matrixValue = bayerMatrix[y % 4][x % 4];
                let threshold = (matrixValue + 0.5) * 255 / 16;
                pixels[y * width + x] = luminance < threshold;
            }
        }

        return pixels;
    }

    ///
    /// DYMO LetraTag Encoder - Pack Wire Raster.
    ///
    /// Duplicates each logical column for the measured 320-DPI feed axis and
    /// places 30 printable rows inside the device's 32-bit column frame.
    ///
    /// - Parameters:
    ///   - pixels: Top-to-bottom logical monochrome pixels.
    ///   - width: Logical source width.
    /// - Returns: Column-major LT-200B raster bytes.
    ///
    /// - Since: 1.0.0
    ///
    private static func packWireRaster(
        pixels: [Bool],
        width: Int
    ) -> Data {
        var rasterBytes: [UInt8] = [];
        rasterBytes.reserveCapacity(
            width
                * DYMOLetraTagProfile.feedColumnsPerLogicalPixel
                * 4
        );

        for x in 0..<width {
            var columnBytes = [UInt8](repeating: 0, count: 4);

            for y in 0..<DYMOLetraTagProfile.logicalHeightPixels {
                guard pixels[y * width + x] else {
                    continue;
                }

                let adjustedRow = y + 1;
                let byteIndex = 3 - adjustedRow / 8;
                let bitIndex = 7 - adjustedRow % 8;
                columnBytes[byteIndex] |= UInt8(1 << bitIndex);
            }

            for _ in 0..<DYMOLetraTagProfile.feedColumnsPerLogicalPixel {
                rasterBytes.append(contentsOf: columnBytes);
            }
        }

        return Data(rasterBytes);
    }

    ///
    /// DYMO LetraTag Encoder - Make Body.
    ///
    /// Wraps raster bytes in the start, print, feed, status, and end directives
    /// accepted by the physically verified LT-200B firmware.
    ///
    /// - Parameters:
    ///   - rasterData: Packed column-major printer raster.
    ///   - logicalWidth: Logical source width.
    /// - Returns: Unchunked print directive body.
    ///
    /// - Since: 1.0.0
    ///
    private static func makeBody(
        rasterData: Data,
        logicalWidth: Int
    ) -> Data {
        let wireWidth = UInt32(
            logicalWidth
                * DYMOLetraTagProfile.feedColumnsPerLogicalPixel
        );
        var bodyBytes: [UInt8] = [
            0x1B, 0x73, 0x9A, 0x02, 0x00, 0x00,
            0x1B, 0x44, 0x01, 0x02,
        ];
        bodyBytes.append(contentsOf: littleEndianBytes(wireWidth));
        bodyBytes.append(contentsOf: littleEndianBytes(wireHeightPixels));

        var bodyData = Data(bodyBytes);
        bodyData.append(rasterData);
        bodyData.append(contentsOf: [
            0x1B, 0x45,
            0x1B, 0x41,
            0x1B, 0x51,
        ]);

        return bodyData;
    }

    ///
    /// DYMO LetraTag Encoder - Encode Preview PNG.
    ///
    /// Creates a one-to-one black-and-white image of the logical print dots.
    /// Preview and library pixels therefore match adapter preparation exactly.
    ///
    /// - Parameters:
    ///   - pixels: Top-to-bottom monochrome logical pixels.
    ///   - width: Logical source width.
    /// - Returns: Encoded PNG bytes.
    /// - Throws: A Core Graphics or Image I/O encoding error.
    ///
    /// - Since: 1.0.0
    ///
    private static func encodePreviewPNG(
        pixels: [Bool],
        width: Int
    ) throws -> Data {
        let height = DYMOLetraTagProfile.logicalHeightPixels;
        var imageBytes = [UInt8](repeating: 255, count: width * height * 4);

        for y in 0..<height {
            for x in 0..<width {
                let value: UInt8 = pixels[y * width + x] ? 0 : 255;
                let byteOffset = (y * width + x) * 4;
                imageBytes[byteOffset] = value;
                imageBytes[byteOffset + 1] = value;
                imageBytes[byteOffset + 2] = value;
                imageBytes[byteOffset + 3] = 255;
            }
        }

        let providerData = Data(imageBytes) as CFData;

        guard let provider = CGDataProvider(data: providerData),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGBitmapInfo.byteOrder32Big.rawValue
                        | CGImageAlphaInfo.premultipliedLast.rawValue
                ),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ) else {
            throw DYMOLetraTagError.encodingFailed;
        }

        let output = NSMutableData();

        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw DYMOLetraTagError.encodingFailed;
        }

        CGImageDestinationAddImage(destination, image, nil);

        guard CGImageDestinationFinalize(destination) else {
            throw DYMOLetraTagError.encodingFailed;
        }

        return output as Data;
    }

    ///
    /// DYMO LetraTag Encoder - Little Endian Bytes.
    ///
    /// Serializes protocol integers without relying on host alignment.
    /// The LT-200B directive format uses four-byte little-endian values.
    ///
    /// - Parameter value: Unsigned integer to serialize.
    /// - Returns: Four little-endian bytes.
    ///
    /// - Since: 1.0.0
    ///
    private static func littleEndianBytes(_ value: UInt32) -> [UInt8] {
        return [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF),
        ];
    }
}
