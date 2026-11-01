import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Design Canvas View.
///
/// Shows the same saved design values inside adapter-defined output media.
/// Device resolution and physical margins remain owned by the print area.
///
/// - Since: 1.0.0
///
internal struct DesignCanvasView: View {
    internal let project: DesignProject;
    internal let imageData: Data?;
    internal let printArea: PrintArea?;
    @State private var renderedImage: CGImage?;
    @State private var renderErrorMessage: String?;

    ///
    /// Design Canvas View - Preview Height.
    ///
    /// Lets the Mac canvas use more space than the compact iOS preview.
    /// The project's physical dimensions stay independent of view size.
    ///
    /// - Since: 1.0.0
    ///
    internal let previewHeight: CGFloat;

    ///
    /// Design Canvas View - Constructor.
    ///
    /// Accepts an optional print area so legacy designs can still be previewed.
    /// Device-bound designs use exact raster resolution and material geometry.
    ///
    /// - Parameters:
    ///   - project: Editable design values.
    ///   - imageData: Optional imported source image.
    ///   - printArea: Selected adapter-defined print area.
    ///   - previewHeight: Height reserved for the preview stage.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        project: DesignProject,
        imageData: Data?,
        printArea: PrintArea? = nil,
        previewHeight: CGFloat = 320
    ) {
        self.project = project;
        self.imageData = imageData;
        self.printArea = printArea;
        self.previewHeight = previewHeight;
    }

    ///
    /// Design Canvas View - Body.
    ///
    /// Fits the exact rendered output inside the editor panel.
    /// The same rasterizer creates the demo print and Library artifact.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        ZStack {
            if let renderedImage = renderedImage {
                PrintMediaPreviewView(
                    image: renderedImage,
                    printArea: printArea,
                    mediaOptionID: project.mediaOptionID,
                    previewHeight: previewHeight
                );
            } else if let renderErrorMessage = renderErrorMessage {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle");
                    Text(renderErrorMessage)
                        .font(.caption)
                        .multilineTextAlignment(.center);
                }
                .foregroundStyle(.secondary)
                .padding(8);
            } else {
                ProgressView();
            }
        }
        .frame(height: previewHeight)
        .accessibilityLabel("Rendered design canvas")
        .task(id: renderInput) {
            await render();
        };
    }

    ///
    /// Design Canvas View - Render Input.
    ///
    /// Restarts rendering whenever a design value or imported image changes.
    /// Equatable input cancels older render tasks during rapid editing.
    ///
    /// - Since: 1.0.0
    ///
    private var renderInput: RenderInput {
        return RenderInput(
            project: project,
            imageData: imageData,
            pixelsPerMillimeter: renderPixelsPerMillimeter
        );
    }

    ///
    /// Design Canvas View - Render.
    ///
    /// Uses the print rasterizer off the main thread after edits settle.
    /// A cancelled task cannot replace a newer canvas preview.
    ///
    /// - Since: 1.0.0
    ///
    private func render() async {
        renderedImage = nil;
        renderErrorMessage = nil;

        do {
            try await Task.sleep(nanoseconds: 120_000_000);

            let project = project;
            let imageData = imageData;
            let pixelsPerMillimeter = renderPixelsPerMillimeter;
            let image = try await Task.detached(priority: .userInitiated) { () throws -> CGImage in
                let data = try DesignRasterizer.render(
                    project: project,
                    imageData: imageData,
                    pixelsPerMillimeter: pixelsPerMillimeter
                );

                guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                    throw DesignRasterizerError.encodingFailed;
                }

                return image;
            }.value;

            if !Task.isCancelled {
                renderedImage = image;
            }
        } catch is CancellationError {
            return;
        } catch {
            if !Task.isCancelled {
                renderErrorMessage = error.localizedDescription;
            }
        }
    }

    ///
    /// Design Canvas View - Render Pixels Per Millimeter.
    ///
    /// Uses adapter resolution for device-bound work and the legacy preview
    /// density for designs that have not accepted an available print area.
    ///
    /// - Since: 1.0.0
    ///
    private var renderPixelsPerMillimeter: Double {
        guard let printArea = printArea else {
            return 4;
        }

        return printArea.renderPixelsPerMillimeter;
    }

    ///
    /// Design Canvas View.Render Input.
    ///
    /// Couples a design and its imported image for task change detection.
    /// Image bytes are compared only when the editor's input changes.
    ///
    /// - Since: 1.0.0
    ///
    private struct RenderInput: Equatable {
        internal let project: DesignProject;
        internal let imageData: Data?;
        internal let pixelsPerMillimeter: Double;
    }
}
