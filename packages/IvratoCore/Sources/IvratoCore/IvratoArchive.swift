import Foundation;

///
/// Ivrato Archive Asset.
///
/// Stores one named binary file inside a portable JSON archive. Foundation
/// encodes the data as Base64 so Android can decode the same representation.
///
/// - Since: 1.0.0
///
public struct IvratoArchiveAsset: Codable, Equatable, Sendable {
    public let filename: String;
    public let data: Data;

    ///
    /// Ivrato Archive Asset - Constructor.
    ///
    /// Keeps the original file name beside its exact bytes. Import validates
    /// the name before resolving it inside app-managed storage.
    ///
    /// - Since: 1.0.0
    ///
    public init(filename: String, data: Data) {
        self.filename = filename;
        self.data = data;
    }
}

///
/// Ivrato Archived Project.
///
/// Combines editable design metadata with its optional original image.
/// The project remains bound to its adapter-provided print area.
///
/// - Since: 1.0.0
///
public struct IvratoArchivedProject: Codable, Equatable, Sendable {
    public let project: DesignProject;
    public let image: IvratoArchiveAsset?;

    ///
    /// Ivrato Archived Project - Constructor.
    ///
    /// Packages one design and the image referenced by its metadata.
    /// Text-only designs keep the image value empty.
    ///
    /// - Since: 1.0.0
    ///
    public init(project: DesignProject, image: IvratoArchiveAsset?) {
        self.project = project;
        self.image = image;
    }
}

///
/// Ivrato Archived Job.
///
/// Preserves a completed job, its original artifact, and optional editable or
/// non-destructive source files without changing their bytes.
///
/// - Since: 1.0.0
///
public struct IvratoArchivedJob: Codable, Sendable {
    public let record: JobRecord;
    public let artifact: IvratoArchiveAsset;
    public let sourceImage: IvratoArchiveAsset?;
    public let editedScan: IvratoArchiveAsset?;
    public let scanEditSettings: IvratoArchiveAsset?;

    ///
    /// Ivrato Archived Job - Constructor.
    ///
    /// Packages all files that belong to one immutable completed job.
    /// Optional values stay absent for text prints and unedited scans.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        record: JobRecord,
        artifact: IvratoArchiveAsset,
        sourceImage: IvratoArchiveAsset?,
        editedScan: IvratoArchiveAsset?,
        scanEditSettings: IvratoArchiveAsset?
    ) {
        self.record = record;
        self.artifact = artifact;
        self.sourceImage = sourceImage;
        self.editedScan = editedScan;
        self.scanEditSettings = scanEditSettings;
    }
}

///
/// Ivrato Archive.
///
/// Defines the versioned cross-platform envelope used for manual transfer and
/// platform cloud snapshots. Paired hardware is intentionally device-local.
///
/// - Since: 1.0.0
///
public struct IvratoArchive: Codable, Sendable {
    public static let currentFormatVersion = 1;
    public let formatVersion: Int;
    public let exportedAt: Date;
    public let projects: [IvratoArchivedProject];
    public let jobs: [IvratoArchivedJob];

    ///
    /// Ivrato Archive - Constructor.
    ///
    /// Captures one complete transferable Library snapshot.
    /// Callers normally use the current format version.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        formatVersion: Int = IvratoArchive.currentFormatVersion,
        exportedAt: Date = Date(),
        projects: [IvratoArchivedProject],
        jobs: [IvratoArchivedJob]
    ) {
        self.formatVersion = formatVersion;
        self.exportedAt = exportedAt;
        self.projects = projects;
        self.jobs = jobs;
    }
}

///
/// Ivrato Archive Import Mode.
///
/// Distinguishes user-initiated additions from an authoritative cloud snapshot.
/// Both modes retain device-defined dimensions stored in project metadata.
///
/// - Since: 1.0.0
///
public enum IvratoArchiveImportMode: Sendable {
    case merge;
    case replace;
}

///
/// Ivrato Archive Error.
///
/// Reports format and asset validation failures before untrusted archive paths
/// can reach app-managed files.
///
/// - Since: 1.0.0
///
public enum IvratoArchiveError: LocalizedError {
    case unsupportedVersion(Int);
    case invalidAssetFilename(String);
    case missingAsset(String);

    ///
    /// Ivrato Archive Error - Error Description.
    ///
    /// Gives import and sync interfaces a concise user-facing failure reason.
    /// File system errors continue to use Foundation descriptions.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .unsupportedVersion(let version): do {
                return String(localized: "This Ivrato archive uses unsupported format version \(version).", bundle: .module);
            }

            case .invalidAssetFilename(let filename): do {
                return String(
                    localized: "The Ivrato archive contains an invalid file name: \(filename).",
                    bundle: .module,
                    comment: "The placeholder is a file name read from the archive."
                );
            }

            case .missingAsset(let filename): do {
                return String(
                    localized: "The Ivrato archive is missing required file data for \(filename).",
                    bundle: .module,
                    comment: "The placeholder is a file name read from the archive."
                );
            }
        }
    }
}

///
/// Ivrato Archive Codec.
///
/// Keeps JSON and date behavior stable across Apple and Android implementations.
/// The `.ivrato` extension contains readable, versioned JSON with Base64 assets.
///
/// - Since: 1.0.0
///
public enum IvratoArchiveCodec {
    ///
    /// Ivrato Archive Codec - Encode.
    ///
    /// Produces deterministic JSON suitable for documents and cloud assets.
    /// ISO dates and sorted keys make the representation portable and inspectable.
    ///
    /// - Since: 1.0.0
    ///
    public static func encode(_ archive: IvratoArchive) throws -> Data {
        let encoder = JSONEncoder();
        encoder.dateEncodingStrategy = .iso8601;
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes];

        return try encoder.encode(archive);
    }

    ///
    /// Ivrato Archive Codec - Decode.
    ///
    /// Validates the top-level version before any library files are changed.
    /// Newer formats remain unopened until the app explicitly supports them.
    ///
    /// - Since: 1.0.0
    ///
    public static func decode(_ data: Data) throws -> IvratoArchive {
        let decoder = JSONDecoder();
        decoder.dateDecodingStrategy = .iso8601;
        let archive = try decoder.decode(IvratoArchive.self, from: data);

        guard archive.formatVersion == IvratoArchive.currentFormatVersion else {
            throw IvratoArchiveError.unsupportedVersion(archive.formatVersion);
        }

        return archive;
    }
}

///
/// Ivrato Archive Store.
///
/// Coordinates project and completed-job actors into one portable snapshot.
/// UI exports and platform cloud providers share this exact boundary.
///
/// - Since: 1.0.0
///
public actor IvratoArchiveStore {
    private let projectLibrary: ProjectLibrary;
    private let jobLibrary: JobLibrary;

    ///
    /// Ivrato Archive Store - Constructor.
    ///
    /// Reuses the application's existing local libraries instead of creating a
    /// second source of truth for sync or document transfer.
    ///
    /// - Since: 1.0.0
    ///
    public init(projectLibrary: ProjectLibrary, jobLibrary: JobLibrary) {
        self.projectLibrary = projectLibrary;
        self.jobLibrary = jobLibrary;
    }

    ///
    /// Ivrato Archive Store - Export Data.
    ///
    /// Reads metadata and exact asset bytes into one versioned document.
    /// Paired devices stay local because their availability is device-specific.
    ///
    /// - Since: 1.0.0
    ///
    public func exportData() async throws -> Data {
        let projects = try await projectLibrary.archivedProjects();
        let jobs = try await jobLibrary.archivedJobs();
        let archive = IvratoArchive(projects: projects, jobs: jobs);

        return try IvratoArchiveCodec.encode(archive);
    }

    ///
    /// Ivrato Archive Store - Import Data.
    ///
    /// Decodes the entire envelope before applying either merge or replacement
    /// semantics to both local libraries.
    ///
    /// - Since: 1.0.0
    ///
    public func importData(
        _ data: Data,
        mode: IvratoArchiveImportMode = .merge
    ) async throws {
        let archive = try IvratoArchiveCodec.decode(data);

        try await projectLibrary.restore(archive.projects, mode: mode);
        try await jobLibrary.restore(archive.jobs, mode: mode);
    }
}
