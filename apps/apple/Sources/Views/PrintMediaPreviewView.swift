import CoreGraphics;
import IvratoCore;
import SwiftUI;

///
/// Print Media Preview View.
///
/// Places prepared print pixels inside an adapter-defined physical material.
/// Editors and confirmation screens use it for the same WYSIWYG geometry.
///
/// - Since: 1.0.0
///
internal struct PrintMediaPreviewView: View {
    internal let image: CGImage;
    internal let printArea: PrintArea?;
    internal let mediaOptionID: String?;
    internal var previewHeight: CGFloat = 320;

    ///
    /// Print Media Preview View - Body.
    ///
    /// Fits the complete output material inside the available preview stage.
    /// The printable raster remains centered vertically within physical media.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        GeometryReader { geometry in
            preview(in: geometry.size);
        }
        .frame(height: previewHeight)
        .accessibilityLabel("Physical print preview");
    }

    ///
    /// Print Media Preview View - Preview.
    ///
    /// Computes one scale from physical output dimensions, then positions the
    /// prepared raster using the adapter's measured leading and trailing space.
    ///
    /// - Parameter size: Available preview size.
    /// - Returns: Scaled physical material and printable raster.
    ///
    /// - Since: 1.0.0
    ///
    private func preview(in size: CGSize) -> some View {
        let availableWidth = max(1, size.width);
        let availableHeight = max(1, size.height);
        let width = min(availableWidth, availableHeight * outputAspectRatio);
        let height = width / outputAspectRatio;
        let frame = printableFrame(outputWidth: width, outputHeight: height);
        let cornerRadius = max(4, min(12, height * 0.16));

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(materialColor.opacity(isTransparentMaterial ? 0.32 : 1));

            if isTransparentMaterial {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.thinMaterial)
                    .opacity(0.45);
            }

            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .interpolation(.none)
                .blendMode(imageBlendMode)
                .frame(width: frame.width, height: frame.height)
                .position(x: frame.midX, y: frame.midY);
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.secondary.opacity(0.28));
        }
        .shadow(color: .black.opacity(0.11), radius: 14, y: 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }

    ///
    /// Print Media Preview View - Output Aspect Ratio.
    ///
    /// Uses adapter media dimensions when available and falls back to image
    /// pixels for older designs without a physical media layout.
    ///
    /// - Since: 1.0.0
    ///
    private var outputAspectRatio: CGFloat {
        if let printArea = printArea {
            let ratio = printArea.outputWidthMillimeters / printArea.outputHeightMillimeters;

            if ratio.isFinite && ratio > 0 {
                return CGFloat(ratio);
            }
        }

        return max(1, CGFloat(image.width)) / max(1, CGFloat(image.height));
    }

    ///
    /// Print Media Preview View - Printable Frame.
    ///
    /// Maps the editable print band into the complete material rectangle.
    /// Plain print areas occupy the whole preview without synthetic margins.
    ///
    /// - Parameters:
    ///   - outputWidth: Output width.
    ///   - outputHeight: Output height.
    /// - Returns: Printable frame in preview coordinates.
    ///
    /// - Since: 1.0.0
    ///
    private func printableFrame(
        outputWidth: CGFloat,
        outputHeight: CGFloat
    ) -> CGRect {
        guard let printArea = printArea,
              let mediaLayout = printArea.mediaLayout else {
            return CGRect(x: 0, y: 0, width: outputWidth, height: outputHeight);
        }

        let scale = outputWidth / CGFloat(mediaLayout.widthMillimeters);
        let printableWidth = CGFloat(printArea.widthMillimeters) * scale;
        let printableHeight = CGFloat(printArea.heightMillimeters) * scale;
        let leadingMargin = CGFloat(mediaLayout.leadingMarginMillimeters) * scale;

        return CGRect(
            x: leadingMargin,
            y: (outputHeight - printableHeight) / 2,
            width: printableWidth,
            height: printableHeight
        );
    }

    ///
    /// Print Media Preview View - Selected Media Option.
    ///
    /// Resolves saved material appearance through the adapter's fallback rule.
    /// Designs created before this field existed use the profile default.
    ///
    /// - Since: 1.0.0
    ///
    private var selectedMediaOption: PrintMediaOption? {
        guard let printArea = printArea,
              let mediaLayout = printArea.mediaLayout else {
            return nil;
        }

        return mediaLayout.option(id: mediaOptionID);
    }

    ///
    /// Print Media Preview View - Is Transparent Material.
    ///
    /// Keeps optional media lookup outside the view builder's drawing code.
    /// Clear tape receives a material treatment that reveals its backdrop.
    ///
    /// - Since: 1.0.0
    ///
    private var isTransparentMaterial: Bool {
        guard let selectedMediaOption = selectedMediaOption else {
            return false;
        }

        return selectedMediaOption.isTransparent;
    }

    ///
    /// Print Media Preview View - Image Blend Mode.
    ///
    /// White monochrome preview pixels reveal tape while black dots stay black.
    /// Color profiles retain their adapter-prepared image colors unchanged.
    ///
    /// - Since: 1.0.0
    ///
    private var imageBlendMode: BlendMode {
        guard let printArea = printArea,
              printArea.colorMode == .monochrome else {
            return .normal;
        }

        return .multiply;
    }

    ///
    /// Print Media Preview View - Material Color.
    ///
    /// Converts portable RGB channels into a native SwiftUI preview color.
    /// Unspecified material stays white for legacy full-canvas output.
    ///
    /// - Since: 1.0.0
    ///
    private var materialColor: Color {
        guard let selectedMediaOption = selectedMediaOption else {
            return .white;
        }

        return Color(
            red: selectedMediaOption.previewColor.red,
            green: selectedMediaOption.previewColor.green,
            blue: selectedMediaOption.previewColor.blue
        );
    }
}
