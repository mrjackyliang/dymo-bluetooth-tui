import CoreGraphics;
import Foundation;
import ImageIO;
import UniformTypeIdentifiers;

///
/// Simulated Scanner Adapter.
///
/// Creates a small PNG to prove scan acquisition and storage.
/// It never reads from a physical scanner.
///
/// - Since: 1.0.0
///
public struct SimulatedScannerAdapter: ScanningDeviceAdapter {
    public let identifier: String = "ivrato.simulated.scanner";

    ///
    /// Simulated Scanner Adapter - Constructor.
    ///
    /// Creates the fixed demonstration scanner.
    /// The app can include it while physical adapters are unfinished.
    ///
    /// - Since: 1.0.0
    ///
    public init() {}

    ///
    /// Simulated Scanner Adapter - Discover.
    ///
    /// Returns one labeled demonstration device.
    /// The descriptor keeps simulation visible to the UI.
    ///
    /// - Returns: A single simulated scanner.
    ///
    /// - Since: 1.0.0
    ///
    public func discover() async throws -> [DeviceDescriptor] {
        return [DeviceDescriptor(
            id: "ivrato.simulated.scanner.one",
            name: "Demo Photo Scanner",
            adapterIdentifier: identifier,
            capabilities: [.scanning],
            isSimulated: true
        )];
    }

    ///
    /// Simulated Scanner Adapter - Scan.
    ///
    /// Draws a simple landscape and encodes it as a PNG.
    /// Its original bytes pass through the same library path as real scans.
    ///
    /// - Parameters:
    ///   - request: Optional acquisition choice. The demo has one fixed mode.
    ///   - device: Demonstration scanner.
    /// - Returns: Encoded PNG data.
    /// - Throws: An invalid destination or image encoding error.
    ///
    /// - Since: 1.0.0
    ///
    public func scan(
        _ request: ScanJobRequest,
        on device: DeviceDescriptor
    ) async throws -> ScanJobResult {
        guard device.id == "ivrato.simulated.scanner.one" else {
            throw DeviceOperationError.unknownDevice;
        }

        guard request.modeIdentifier == nil else {
            throw DeviceOperationError.unsupportedScanMode;
        }

        try await Task.sleep(nanoseconds: 250_000_000);

        guard let context = CGContext(
            data: nil,
            width: 640,
            height: 400,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw DeviceOperationError.scanEncodingFailed;
        }

        context.setFillColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 1.0);
        context.fill(CGRect(x: 0, y: 0, width: 640, height: 400));
        context.setFillColor(red: 0.38, green: 0.67, blue: 0.88, alpha: 1.0);
        context.fill(CGRect(x: 16, y: 16, width: 608, height: 368));
        context.setFillColor(red: 0.98, green: 0.85, blue: 0.36, alpha: 1.0);
        context.fillEllipse(in: CGRect(x: 450, y: 260, width: 100, height: 100));
        context.setFillColor(red: 0.14, green: 0.44, blue: 0.36, alpha: 1.0);
        context.move(to: CGPoint(x: 16, y: 16));
        context.addLine(to: CGPoint(x: 16, y: 225));
        context.addLine(to: CGPoint(x: 225, y: 16));
        context.closePath();
        context.fillPath();
        context.setFillColor(red: 0.08, green: 0.33, blue: 0.29, alpha: 1.0);
        context.move(to: CGPoint(x: 110, y: 16));
        context.addLine(to: CGPoint(x: 400, y: 300));
        context.addLine(to: CGPoint(x: 624, y: 16));
        context.closePath();
        context.fillPath();

        guard let image = context.makeImage() else {
            throw DeviceOperationError.scanEncodingFailed;
        }

        let output = NSMutableData();

        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw DeviceOperationError.scanEncodingFailed;
        }

        CGImageDestinationAddImage(destination, image, nil);

        guard CGImageDestinationFinalize(destination) else {
            throw DeviceOperationError.scanEncodingFailed;
        }

        return ScanJobResult(imageData: output as Data, fileExtension: "png");
    }
}
