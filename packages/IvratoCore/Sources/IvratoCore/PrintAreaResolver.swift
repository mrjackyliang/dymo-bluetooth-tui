import Foundation;

///
/// Print Area Resolver.
///
/// Resolves device-declared adaptive geometry from design content. The result
/// remains inside the profile's verified range and is aligned to whole output
/// pixels; callers never supply a freeform physical dimension.
///
/// - Since: 1.0.0
///
public enum PrintAreaResolver {
    ///
    /// Print Area Resolver - Resolve.
    ///
    /// Fixed areas pass through unchanged. Adaptive areas choose enough width
    /// for the draft ratio, imported image, or unwrapped text, then clamp that
    /// width to the adapter's declared bounds.
    ///
    /// - Parameters:
    ///   - printArea: Adapter-declared print area.
    ///   - project: Device-neutral design content.
    ///   - imageData: Optional imported image bytes.
    /// - Returns: Temporary output area used for rendering and validation.
    ///
    /// - Since: 1.0.0
    ///
    public static func resolve(
        _ printArea: PrintArea,
        for project: DesignProject,
        imageData: Data?
    ) -> PrintArea {
        guard let widthRange = printArea.widthRange,
              printArea.renderPixelsPerMillimeter.isFinite,
              printArea.renderPixelsPerMillimeter > 0 else {
            return printArea;
        }

        let pixelsPerMillimeter = printArea.renderPixelsPerMillimeter;
        let minimumWidthPixels = Int(
            ceil(widthRange.minimumMillimeters * pixelsPerMillimeter - 0.000_001)
        );
        let maximumWidthPixels = Int(
            floor(widthRange.maximumMillimeters * pixelsPerMillimeter + 0.000_001)
        );
        let defaultWidthPixels = Int(
            (printArea.widthMillimeters * pixelsPerMillimeter).rounded()
        );
        let heightPixels = Int(
            (printArea.heightMillimeters * pixelsPerMillimeter).rounded()
        );

        guard minimumWidthPixels > 0,
              maximumWidthPixels >= minimumWidthPixels,
              heightPixels > 0 else {
            return printArea;
        }

        let preferredWidthPixels = DesignRasterizer.preferredCanvasWidthPixels(
            project: project,
            imageData: imageData,
            pixelsPerMillimeter: pixelsPerMillimeter,
            canvasHeightPixels: heightPixels,
            defaultWidthPixels: defaultWidthPixels
        );
        let resolvedWidthPixels = max(
            minimumWidthPixels,
            min(maximumWidthPixels, preferredWidthPixels)
        );
        let resolvedWidthMillimeters = Double(resolvedWidthPixels) / pixelsPerMillimeter;

        return printArea.resolvingWidth(resolvedWidthMillimeters) ?? printArea;
    }
}
