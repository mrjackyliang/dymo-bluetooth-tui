import Foundation;

///
/// Job Kind.
///
/// Distinguishes saved print content from acquired scans.
/// The library uses the same record format for both workflows.
///
/// - Since: 1.0.0
///
public enum JobKind: String, Codable, Sendable {
    case printing;
    case scanning;
}

///
/// Job Record.
///
/// Describes a completed job and its preserved artifact.
/// The artifact stays in the app's local library until exported.
///
/// - Since: 1.0.0
///
public struct JobRecord: Codable, Identifiable, Sendable {
    public let id: UUID;
    public let kind: JobKind;
    public let title: String;
    public let deviceName: String;
    public let createdAt: Date;
    public let artifactFilename: String;
    public let isSimulated: Bool;
    public let designCategory: DesignCategory?;
    public let canvasWidthMillimeters: Double?;
    public let canvasHeightMillimeters: Double?;
    public let sourceProject: DesignProject?;
    public let sourceImageFilename: String?;
    public let scanSaveOption: ScanSaveOption?;
    public let scanCategory: String?;

    ///
    /// Job Record - Constructor.
    ///
    /// Captures the metadata needed to show and export a saved job.
    /// The library assigns IDs and timestamps when creating records.
    ///
    /// - Parameters:
    ///   - id: Unique job identifier.
    ///   - kind: Print or scan workflow.
    ///   - title: Name shown in the library.
    ///   - deviceName: Device used for the job.
    ///   - createdAt: Completion time.
    ///   - artifactFilename: Saved file name.
    ///   - isSimulated: Whether the job used a demonstration adapter.
    ///   - designCategory: Label, image, or custom design intent when known.
    ///   - canvasWidthMillimeters: Design canvas width when known.
    ///   - canvasHeightMillimeters: Design canvas height when known.
    ///   - sourceProject: Editable design values captured at print time.
    ///   - sourceImageFilename: Captured imported image, when the design used one.
    ///   - scanSaveOption: Original, cropped, or both for a saved scan.
    ///   - scanCategory: User-managed Library category for a saved scan.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: UUID,
        kind: JobKind,
        title: String,
        deviceName: String,
        createdAt: Date,
        artifactFilename: String,
        isSimulated: Bool,
        designCategory: DesignCategory? = nil,
        canvasWidthMillimeters: Double? = nil,
        canvasHeightMillimeters: Double? = nil,
        sourceProject: DesignProject? = nil,
        sourceImageFilename: String? = nil,
        scanSaveOption: ScanSaveOption? = nil,
        scanCategory: String? = nil
    ) {
        self.id = id;
        self.kind = kind;
        self.title = title;
        self.deviceName = deviceName;
        self.createdAt = createdAt;
        self.artifactFilename = artifactFilename;
        self.isSimulated = isSimulated;
        self.designCategory = designCategory;
        self.canvasWidthMillimeters = canvasWidthMillimeters;
        self.canvasHeightMillimeters = canvasHeightMillimeters;
        self.sourceProject = sourceProject;
        self.sourceImageFilename = sourceImageFilename;
        self.scanSaveOption = scanSaveOption;
        self.scanCategory = scanCategory;
    }
}
