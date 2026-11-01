import CoreGraphics;
import IvratoCore;
import SwiftUI;

///
/// Scan Crop Canvas.
///
/// Draws a zoomable four-corner crop over a scanned image. Crop points remain
/// normalized so the same perspective correction applies at full resolution.
///
/// - Since: 1.0.0
///
internal struct ScanCropCanvas: View {
    private enum Handle: String, CaseIterable, Identifiable {
        case topLeft;
        case topRight;
        case bottomRight;
        case bottomLeft;

        internal var id: String {
            return rawValue;
        }

        internal var accessibilityName: String {
            switch self {
                case .topLeft: do {
                    return String(localized: "Top left crop corner");
                }

                case .topRight: do {
                    return String(localized: "Top right crop corner");
                }

                case .bottomRight: do {
                    return String(localized: "Bottom right crop corner");
                }

                case .bottomLeft: do {
                    return String(localized: "Bottom left crop corner");
                }
            }
        }
    }

    internal let image: CGImage;
    @Binding internal var crop: ScanCropQuadrilateral;
    @State private var zoomScale: CGFloat = 1;
    @State private var storedZoomScale: CGFloat = 1;
    @State private var panOffset: CGSize = .zero;
    @State private var storedPanOffset: CGSize = .zero;

    private static let minimumZoom: CGFloat = 1;
    private static let maximumZoom: CGFloat = 8;
    private static let canvasInset: CGFloat = 22;
    private static let cropCoordinateSpace: String = "ivrato.scan.crop.canvas";

    ///
    /// Scan Crop Canvas - Body.
    ///
    /// Supports pinch or trackpad magnification, image panning, zoom buttons,
    /// and four independently draggable corners for perspective correction.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        GeometryReader { geometry in
            let imageRectangle = transformedImageRectangle(in: geometry.size);

            ZStack {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .frame(
                        width: imageRectangle.width,
                        height: imageRectangle.height
                    )
                    .position(
                        x: imageRectangle.midX,
                        y: imageRectangle.midY
                    )
                    .contentShape(Rectangle())
                    .gesture(panGesture(in: geometry.size))
                    .onTapGesture(count: 2) {
                        resetViewport();
                    }
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8);

                cropShade(imageRectangle: imageRectangle);

                cropGrid(in: imageRectangle)
                    .stroke(.white.opacity(0.55), lineWidth: 0.8);

                cropOutline(in: imageRectangle)
                    .stroke(.white, lineWidth: 2);

                ForEach(Handle.allCases) { handle in
                    cropHandle(
                        handle,
                        position: position(for: handle, in: imageRectangle),
                        imageRectangle: imageRectangle
                    );
                }

                VStack {
                    HStack {
                        Spacer();
                        zoomControls(in: geometry.size);
                    }

                    Spacer();
                }
                .padding(10);
            }
            .contentShape(Rectangle())
            .coordinateSpace(name: Self.cropCoordinateSpace)
            .simultaneousGesture(magnificationGesture(in: geometry.size))
            .clipped();
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Zoomable perspective crop preview")
        .accessibilityIdentifier("ivrato.scan-review.crop-canvas");
    }

    ///
    /// Scan Crop Canvas - Crop Shade.
    ///
    /// Darkens source pixels outside the selected four-corner boundary.
    ///
    /// - Since: 1.0.0
    ///
    private func cropShade(imageRectangle: CGRect) -> some View {
        return Path { path in
            path.addRect(imageRectangle);
            path.addPath(cropOutline(in: imageRectangle));
        }
        .fill(
            .black.opacity(0.58),
            style: FillStyle(eoFill: true)
        )
        .allowsHitTesting(false);
    }

    ///
    /// Scan Crop Canvas - Crop Outline.
    ///
    /// - Since: 1.0.0
    ///
    private func cropOutline(in imageRectangle: CGRect) -> Path {
        let topLeft = screenPoint(crop.topLeft, in: imageRectangle);
        let topRight = screenPoint(crop.topRight, in: imageRectangle);
        let bottomRight = screenPoint(crop.bottomRight, in: imageRectangle);
        let bottomLeft = screenPoint(crop.bottomLeft, in: imageRectangle);

        return Path { path in
            path.move(to: topLeft);
            path.addLine(to: topRight);
            path.addLine(to: bottomRight);
            path.addLine(to: bottomLeft);
            path.closeSubpath();
        };
    }

    ///
    /// Scan Crop Canvas - Crop Grid.
    ///
    /// Interpolates the thirds grid between opposite quadrilateral edges so it
    /// follows a skewed photo rather than pretending the crop is rectangular.
    ///
    /// - Since: 1.0.0
    ///
    private func cropGrid(in imageRectangle: CGRect) -> Path {
        let topLeft = screenPoint(crop.topLeft, in: imageRectangle);
        let topRight = screenPoint(crop.topRight, in: imageRectangle);
        let bottomRight = screenPoint(crop.bottomRight, in: imageRectangle);
        let bottomLeft = screenPoint(crop.bottomLeft, in: imageRectangle);

        return Path { path in
            for fraction in [CGFloat(1.0 / 3.0), CGFloat(2.0 / 3.0)] {
                path.move(to: interpolated(topLeft, topRight, fraction: fraction));
                path.addLine(
                    to: interpolated(bottomLeft, bottomRight, fraction: fraction)
                );

                path.move(to: interpolated(topLeft, bottomLeft, fraction: fraction));
                path.addLine(
                    to: interpolated(topRight, bottomRight, fraction: fraction)
                );
            }
        };
    }

    ///
    /// Scan Crop Canvas - Crop Handle.
    ///
    /// Uses a large hit target around a compact visible corner. The handle owns
    /// its drag so moving a corner does not pan the magnified image.
    ///
    /// - Since: 1.0.0
    ///
    private func cropHandle(
        _ handle: Handle,
        position: CGPoint,
        imageRectangle: CGRect
    ) -> some View {
        return ZStack {
            Circle()
                .fill(.white)
                .frame(width: 14, height: 14)
                .overlay {
                    Circle()
                        .stroke(.black.opacity(0.5), lineWidth: 1);
                }
                .shadow(color: .black.opacity(0.5), radius: 3, y: 1);
        }
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .position(position)
        .highPriorityGesture(
            DragGesture(
                minimumDistance: 0,
                coordinateSpace: .named(Self.cropCoordinateSpace)
            )
            .onChanged { value in
                update(
                    handle,
                    location: value.location,
                    imageRectangle: imageRectangle
                );
            }
        )
        .accessibilityLabel(handle.accessibilityName)
        .accessibilityIdentifier("ivrato.scan-review.crop.\(handle.rawValue)");
    }

    ///
    /// Scan Crop Canvas - Zoom Controls.
    ///
    /// Gives mouse and accessibility users the same zoom range as pinch and
    /// trackpad gestures.
    ///
    /// - Since: 1.0.0
    ///
    private func zoomControls(in availableSize: CGSize) -> some View {
        return HStack(spacing: 6) {
            Button {
                setZoom(zoomScale / 1.5, in: availableSize);
            } label: {
                Image(systemName: "minus.magnifyingglass");
            }
            .disabled(zoomScale <= Self.minimumZoom)
            .accessibilityLabel("Zoom out")
            .accessibilityIdentifier("ivrato.scan-review.zoom-out");

            Text("\(Int((zoomScale * 100).rounded()))%")
                .font(.caption.monospacedDigit())
                .frame(minWidth: 42)
                .accessibilityIdentifier("ivrato.scan-review.zoom-level");

            Button {
                resetViewport();
            } label: {
                Image(systemName: "arrow.up.left.and.down.right.magnifyingglass");
            }
            .disabled(zoomScale == Self.minimumZoom && panOffset == .zero)
            .accessibilityLabel("Fit image")
            .accessibilityIdentifier("ivrato.scan-review.zoom-reset");

            Button {
                setZoom(zoomScale * 1.5, in: availableSize);
            } label: {
                Image(systemName: "plus.magnifyingglass");
            }
            .disabled(zoomScale >= Self.maximumZoom)
            .accessibilityLabel("Zoom in")
            .accessibilityIdentifier("ivrato.scan-review.zoom-in");
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .foregroundStyle(.white)
        .padding(6)
        .background(.black.opacity(0.64), in: Capsule());
    }

    ///
    /// Scan Crop Canvas - Magnification Gesture.
    ///
    /// - Since: 1.0.0
    ///
    private func magnificationGesture(in availableSize: CGSize) -> some Gesture {
        return MagnificationGesture()
            .onChanged { value in
                zoomScale = clamped(
                    storedZoomScale * value,
                    minimum: Self.minimumZoom,
                    maximum: Self.maximumZoom
                );
                panOffset = constrainedOffset(
                    storedPanOffset,
                    zoom: zoomScale,
                    in: availableSize
                );
            }
            .onEnded { _ in
                storedZoomScale = zoomScale;
                storedPanOffset = panOffset;
            };
    }

    ///
    /// Scan Crop Canvas - Pan Gesture.
    ///
    /// - Since: 1.0.0
    ///
    private func panGesture(in availableSize: CGSize) -> some Gesture {
        return DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard zoomScale > Self.minimumZoom else {
                    return;
                }

                let proposed = CGSize(
                    width: storedPanOffset.width + value.translation.width,
                    height: storedPanOffset.height + value.translation.height
                );
                panOffset = constrainedOffset(
                    proposed,
                    zoom: zoomScale,
                    in: availableSize
                );
            }
            .onEnded { _ in
                storedPanOffset = panOffset;
            };
    }

    ///
    /// Scan Crop Canvas - Base Image Rectangle.
    ///
    /// Fits the complete image with enough room for corner hit targets.
    ///
    /// - Since: 1.0.0
    ///
    private func baseImageRectangle(in availableSize: CGSize) -> CGRect {
        let imageSize = CGSize(width: image.width, height: image.height);
        let usableWidth = max(1, availableSize.width - (Self.canvasInset * 2));
        let usableHeight = max(1, availableSize.height - (Self.canvasInset * 2));
        guard imageSize.width > 0,
              imageSize.height > 0,
              usableWidth > 0,
              usableHeight > 0 else {
            return .zero;
        }

        let scale = min(
            usableWidth / imageSize.width,
            usableHeight / imageSize.height
        );
        let fittedSize = CGSize(
            width: imageSize.width * scale,
            height: imageSize.height * scale
        );

        return CGRect(
            x: (availableSize.width - fittedSize.width) / 2,
            y: (availableSize.height - fittedSize.height) / 2,
            width: fittedSize.width,
            height: fittedSize.height
        );
    }

    ///
    /// Scan Crop Canvas - Transformed Image Rectangle.
    ///
    /// - Since: 1.0.0
    ///
    private func transformedImageRectangle(in availableSize: CGSize) -> CGRect {
        let base = baseImageRectangle(in: availableSize);
        let size = CGSize(
            width: base.width * zoomScale,
            height: base.height * zoomScale
        );

        return CGRect(
            x: ((availableSize.width - size.width) / 2) + panOffset.width,
            y: ((availableSize.height - size.height) / 2) + panOffset.height,
            width: size.width,
            height: size.height
        );
    }

    ///
    /// Scan Crop Canvas - Handle Position.
    ///
    /// - Since: 1.0.0
    ///
    private func position(
        for handle: Handle,
        in imageRectangle: CGRect
    ) -> CGPoint {
        switch handle {
            case .topLeft: do {
                return screenPoint(crop.topLeft, in: imageRectangle);
            }

            case .topRight: do {
                return screenPoint(crop.topRight, in: imageRectangle);
            }

            case .bottomRight: do {
                return screenPoint(crop.bottomRight, in: imageRectangle);
            }

            case .bottomLeft: do {
                return screenPoint(crop.bottomLeft, in: imageRectangle);
            }
        }
    }

    ///
    /// Scan Crop Canvas - Update Handle.
    ///
    /// Converts a pointer location into one normalized corner and commits it
    /// only while the four points remain an uncrossed convex boundary.
    ///
    /// - Since: 1.0.0
    ///
    private func update(
        _ handle: Handle,
        location: CGPoint,
        imageRectangle: CGRect
    ) {
        guard imageRectangle.width > 0,
              imageRectangle.height > 0 else {
            return;
        }

        let point = ScanCropPoint(
            x: Double(clamped(
                (location.x - imageRectangle.minX) / imageRectangle.width,
                minimum: 0,
                maximum: 1
            )),
            y: Double(clamped(
                (location.y - imageRectangle.minY) / imageRectangle.height,
                minimum: 0,
                maximum: 1
            ))
        );
        var candidate = crop;

        switch handle {
            case .topLeft: do {
                candidate.topLeft = point;
            }

            case .topRight: do {
                candidate.topRight = point;
            }

            case .bottomRight: do {
                candidate.bottomRight = point;
            }

            case .bottomLeft: do {
                candidate.bottomLeft = point;
            }
        }

        guard candidate.isValid else {
            return;
        }

        crop = candidate;
    }

    ///
    /// Scan Crop Canvas - Screen Point.
    ///
    /// - Since: 1.0.0
    ///
    private func screenPoint(
        _ point: ScanCropPoint,
        in imageRectangle: CGRect
    ) -> CGPoint {
        return CGPoint(
            x: imageRectangle.minX + (imageRectangle.width * CGFloat(point.x)),
            y: imageRectangle.minY + (imageRectangle.height * CGFloat(point.y))
        );
    }

    ///
    /// Scan Crop Canvas - Interpolated Point.
    ///
    /// - Since: 1.0.0
    ///
    private func interpolated(
        _ first: CGPoint,
        _ second: CGPoint,
        fraction: CGFloat
    ) -> CGPoint {
        return CGPoint(
            x: first.x + ((second.x - first.x) * fraction),
            y: first.y + ((second.y - first.y) * fraction)
        );
    }

    ///
    /// Scan Crop Canvas - Set Zoom.
    ///
    /// - Since: 1.0.0
    ///
    private func setZoom(_ proposed: CGFloat, in availableSize: CGSize) {
        zoomScale = clamped(
            proposed,
            minimum: Self.minimumZoom,
            maximum: Self.maximumZoom
        );
        storedZoomScale = zoomScale;
        panOffset = constrainedOffset(
            panOffset,
            zoom: zoomScale,
            in: availableSize
        );
        storedPanOffset = panOffset;
    }

    ///
    /// Scan Crop Canvas - Reset Viewport.
    ///
    /// - Since: 1.0.0
    ///
    private func resetViewport() {
        zoomScale = Self.minimumZoom;
        storedZoomScale = Self.minimumZoom;
        panOffset = .zero;
        storedPanOffset = .zero;
    }

    ///
    /// Scan Crop Canvas - Constrained Offset.
    ///
    /// Keeps a magnified image from being panned completely out of the canvas.
    ///
    /// - Since: 1.0.0
    ///
    private func constrainedOffset(
        _ proposed: CGSize,
        zoom: CGFloat,
        in availableSize: CGSize
    ) -> CGSize {
        let base = baseImageRectangle(in: availableSize);
        let scaledWidth = base.width * zoom;
        let scaledHeight = base.height * zoom;
        let maximumX = max(0, (scaledWidth - availableSize.width) / 2);
        let maximumY = max(0, (scaledHeight - availableSize.height) / 2);

        return CGSize(
            width: clamped(proposed.width, minimum: -maximumX, maximum: maximumX),
            height: clamped(proposed.height, minimum: -maximumY, maximum: maximumY)
        );
    }

    ///
    /// Scan Crop Canvas - Clamp.
    ///
    /// - Since: 1.0.0
    ///
    private func clamped<T: Comparable>(
        _ value: T,
        minimum: T,
        maximum: T
    ) -> T {
        return min(max(value, minimum), maximum);
    }
}
