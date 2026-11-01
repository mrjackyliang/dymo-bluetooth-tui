import Foundation;

///
/// Scan Save Option.
///
/// Selects which image files a completed scan keeps in the Library.
/// The choice is global to the app and does not belong to a scanner adapter.
///
/// - Since: 1.0.0
///
public enum ScanSaveOption: String, CaseIterable, Codable, Sendable {
    ///
    /// Scan Save Option - Original.
    ///
    /// Keeps only the complete scanner output before crop or correction.
    /// Review settings are discarded when the Library item is committed.
    ///
    /// - Since: 1.0.0
    ///
    case original;

    ///
    /// Scan Save Option - Cropped.
    ///
    /// Keeps only the reviewed crop and discards the complete acquisition.
    /// The resulting PNG becomes the Library item's primary artifact.
    ///
    /// - Since: 1.0.0
    ///
    case cropped;

    ///
    /// Scan Save Option - Both.
    ///
    /// Keeps the complete acquisition and its adjustable reviewed crop.
    /// Library review can render future edits from the retained original.
    ///
    /// - Since: 1.0.0
    ///
    case both;
}

///
/// Scan Crop Insets.
///
/// Stores the fraction trimmed from each side of an acquired image.
/// Fractions make the same edit usable for preview and full resolution output.
///
/// - Since: 1.0.0
///
public struct ScanCropInsets: Codable, Hashable, Sendable {
    public var left: Double;
    public var right: Double;
    public var top: Double;
    public var bottom: Double;

    ///
    /// Scan Crop Insets - Constructor.
    ///
    /// Starts with the entire original image visible.
    /// The review controls or automatic detection can change each edge.
    ///
    /// - Since: 1.0.0
    ///
    public init(left: Double = 0, right: Double = 0, top: Double = 0, bottom: Double = 0) {
        self.left = left;
        self.right = right;
        self.top = top;
        self.bottom = bottom;
    }
}

///
/// Scan Crop Point.
///
/// Stores one crop corner in normalized image coordinates with the origin at
/// the visual top left. Normalized points work at preview and export sizes.
///
/// - Since: 1.0.0
///
public struct ScanCropPoint: Codable, Hashable, Sendable {
    public var x: Double;
    public var y: Double;

    ///
    /// Scan Crop Point - Constructor.
    ///
    /// - Parameters:
    ///   - x: Horizontal fraction from the visual left edge.
    ///   - y: Vertical fraction from the visual top edge.
    ///
    /// - Since: 1.0.0
    ///
    public init(x: Double, y: Double) {
        self.x = x;
        self.y = y;
    }
}

///
/// Scan Crop Quadrilateral.
///
/// Describes four independently adjustable photo corners. The renderer maps
/// this quadrilateral to a rectangle to correct skew and perspective.
///
/// - Since: 1.0.0
///
public struct ScanCropQuadrilateral: Codable, Hashable, Sendable {
    public var topLeft: ScanCropPoint;
    public var topRight: ScanCropPoint;
    public var bottomRight: ScanCropPoint;
    public var bottomLeft: ScanCropPoint;

    ///
    /// Scan Crop Quadrilateral - Constructor.
    ///
    /// Starts with the complete image selected.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        topLeft: ScanCropPoint = ScanCropPoint(x: 0, y: 0),
        topRight: ScanCropPoint = ScanCropPoint(x: 1, y: 0),
        bottomRight: ScanCropPoint = ScanCropPoint(x: 1, y: 1),
        bottomLeft: ScanCropPoint = ScanCropPoint(x: 0, y: 1)
    ) {
        self.topLeft = topLeft;
        self.topRight = topRight;
        self.bottomRight = bottomRight;
        self.bottomLeft = bottomLeft;
    }

    ///
    /// Scan Crop Quadrilateral - Insets Constructor.
    ///
    /// Converts a legacy axis aligned crop into four corner points.
    ///
    /// - Parameter insets: Fractions removed from the source edges.
    ///
    /// - Since: 1.0.0
    ///
    public init(insets: ScanCropInsets) {
        let left = max(0, min(0.95, insets.left));
        let right = max(left + 0.05, min(1, 1 - insets.right));
        let top = max(0, min(0.95, insets.top));
        let bottom = max(top + 0.05, min(1, 1 - insets.bottom));

        self.init(
            topLeft: ScanCropPoint(x: left, y: top),
            topRight: ScanCropPoint(x: right, y: top),
            bottomRight: ScanCropPoint(x: right, y: bottom),
            bottomLeft: ScanCropPoint(x: left, y: bottom)
        );
    }

    ///
    /// Scan Crop Quadrilateral - Bounding Insets.
    ///
    /// Supplies an axis aligned fallback for older Ivrato versions.
    ///
    /// - Since: 1.0.0
    ///
    public var boundingInsets: ScanCropInsets {
        let points = [topLeft, topRight, bottomRight, bottomLeft];
        let minimumX = points.map(\.x).min() ?? 0;
        let maximumX = points.map(\.x).max() ?? 1;
        let minimumY = points.map(\.y).min() ?? 0;
        let maximumY = points.map(\.y).max() ?? 1;

        return ScanCropInsets(
            left: max(0, minimumX),
            right: max(0, 1 - maximumX),
            top: max(0, minimumY),
            bottom: max(0, 1 - maximumY)
        );
    }

    ///
    /// Scan Crop Quadrilateral - Is Valid.
    ///
    /// Rejects crossed, concave, collapsed, or out of bounds selections before
    /// Core Image attempts perspective correction.
    ///
    /// - Since: 1.0.0
    ///
    public var isValid: Bool {
        let points = [topLeft, topRight, bottomRight, bottomLeft];
        guard points.allSatisfy({ point in
            point.x.isFinite
                && point.y.isFinite
                && point.x >= 0
                && point.x <= 1
                && point.y >= 0
                && point.y <= 1
        }) else {
            return false;
        }

        let minimumEdgeLength = 0.02;
        for index in points.indices {
            let first = points[index];
            let second = points[(index + 1) % points.count];
            let distance = hypot(second.x - first.x, second.y - first.y);
            guard distance >= minimumEdgeLength else {
                return false;
            }
        }

        let crossProducts = points.indices.map { index in
            let first = points[index];
            let second = points[(index + 1) % points.count];
            let third = points[(index + 2) % points.count];
            return ((second.x - first.x) * (third.y - second.y))
                - ((second.y - first.y) * (third.x - second.x));
        };
        let hasPositive = crossProducts.contains(where: { $0 > 0.0001 });
        let hasNegative = crossProducts.contains(where: { $0 < -0.0001 });

        guard !(hasPositive && hasNegative) else {
            return false;
        }

        let doubledArea = zip(points, points.dropFirst() + [points[0]])
            .reduce(0.0) { area, pair in
                return area + (pair.0.x * pair.1.y) - (pair.1.x * pair.0.y);
            };
        return abs(doubledArea) >= 0.01;
    }

    ///
    /// Scan Crop Quadrilateral - Is Full Image.
    ///
    /// - Since: 1.0.0
    ///
    public var isFullImage: Bool {
        let full = ScanCropQuadrilateral();
        let tolerance = 0.0001;
        return abs(topLeft.x - full.topLeft.x) < tolerance
            && abs(topLeft.y - full.topLeft.y) < tolerance
            && abs(topRight.x - full.topRight.x) < tolerance
            && abs(topRight.y - full.topRight.y) < tolerance
            && abs(bottomRight.x - full.bottomRight.x) < tolerance
            && abs(bottomRight.y - full.bottomRight.y) < tolerance
            && abs(bottomLeft.x - full.bottomLeft.x) < tolerance
            && abs(bottomLeft.y - full.bottomLeft.y) < tolerance;
    }
}

///
/// Scan Edit Settings.
///
/// Keeps crop, rotation, and tone adjustments separate from the original scan.
/// The review screen can reopen these values without changing acquisition data.
///
/// - Since: 1.0.0
///
public struct ScanEditSettings: Codable, Hashable, Sendable {
    public var crop: ScanCropInsets;
    public var perspectiveCrop: ScanCropQuadrilateral?;
    public var clockwiseQuarterTurns: Int;
    public var brightness: Double;
    public var contrast: Double;

    ///
    /// Scan Edit Settings - Constructor.
    ///
    /// Creates an unchanged review state by default.
    /// Saved settings can later be applied to full resolution originals.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        crop: ScanCropInsets = ScanCropInsets(),
        perspectiveCrop: ScanCropQuadrilateral? = nil,
        clockwiseQuarterTurns: Int = 0,
        brightness: Double = 0,
        contrast: Double = 1
    ) {
        self.crop = crop;
        self.perspectiveCrop = perspectiveCrop;
        self.clockwiseQuarterTurns = clockwiseQuarterTurns;
        self.brightness = brightness;
        self.contrast = contrast;
    }
}
