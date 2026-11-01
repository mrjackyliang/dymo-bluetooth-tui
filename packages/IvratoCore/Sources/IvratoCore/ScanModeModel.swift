///
/// Scan Mode.
///
/// Describes one acquisition mode declared by a scanner adapter. The shared
/// application can present these choices without knowing a device protocol.
///
/// - Since: 1.0.0
///
public struct ScanMode: Codable, Identifiable, Hashable, Sendable {
    public let id: String;
    public let name: String;
    public let horizontalDotsPerInch: Int;
    public let verticalDotsPerInch: Int;

    ///
    /// Scan Mode - Constructor.
    ///
    /// - Parameters:
    ///   - id: Adapter-stable mode identifier.
    ///   - name: Human-readable mode name.
    ///   - horizontalDotsPerInch: Horizontal acquisition resolution.
    ///   - verticalDotsPerInch: Vertical acquisition resolution.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: String,
        name: String,
        horizontalDotsPerInch: Int,
        verticalDotsPerInch: Int
    ) {
        self.id = id;
        self.name = name;
        self.horizontalDotsPerInch = horizontalDotsPerInch;
        self.verticalDotsPerInch = verticalDotsPerInch;
    }
}

///
/// Scan Job Request.
///
/// Carries the user's device-declared acquisition choice to a scanner adapter.
/// A missing identifier asks the adapter to use its default mode.
///
/// - Since: 1.0.0
///
public struct ScanJobRequest: Sendable {
    public let modeIdentifier: String?;

    ///
    /// Scan Job Request - Constructor.
    ///
    /// - Parameter modeIdentifier: Identifier from the device's scan modes.
    ///
    /// - Since: 1.0.0
    ///
    public init(modeIdentifier: String? = nil) {
        self.modeIdentifier = modeIdentifier;
    }
}
