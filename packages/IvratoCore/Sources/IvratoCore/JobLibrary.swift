import Foundation;

///
/// Job Library Error.
///
/// Names invalid metadata changes before they reach local storage.
/// The app presents these messages beside Library actions.
///
/// - Since: 1.0.0
///
public enum JobLibraryError: LocalizedError {
    case invalidTitle;
    case missingCroppedScan;

    ///
    /// Job Library Error - Error Description.
    ///
    /// Gives the user a direct correction for an empty Library name.
    /// File system errors continue to use Foundation descriptions.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .invalidTitle: do {
                return String(localized: "Enter a name for this Library item.", bundle: .module);
            }

            case .missingCroppedScan: do {
                return String(localized: "Review and adjust the detected photo edges before saving this scan.", bundle: .module);
            }
        }
    }
}

///
/// Job Library.
///
/// Persists completed job metadata and original artifacts locally.
/// Its actor boundary serializes writes from print and scan workflows.
///
/// - Since: 1.0.0
///
public actor JobLibrary {
    private let rootURL: URL;
    private let fileManager: FileManager;

    ///
    /// Job Library - Constructor.
    ///
    /// Accepts a caller-chosen folder so tests and app storage stay separate.
    /// The app places this folder under Application Support.
    ///
    /// - Parameter rootURL: Folder for records and artifacts.
    ///
    /// - Since: 1.0.0
    ///
    public init(rootURL: URL) {
        self.rootURL = rootURL;
        self.fileManager = FileManager.default;
    }

    ///
    /// Job Library - Save Print.
    ///
    /// Preserves the submitted text or rendered image after printing.
    /// Simulated jobs therefore have an exportable source artifact.
    ///
    /// - Parameters:
    ///   - request: Printed content and title.
    ///   - device: Destination device.
    ///   - sourceProject: Editable design snapshot for a rendered print.
    ///   - sourceImageData: Imported image bytes used by that design.
    ///   - sourceImageExtension: File type for the imported image.
    /// - Returns: Saved library record.
    /// - Throws: A local file error.
    ///
    /// - Since: 1.0.0
    ///
    public func savePrint(
        _ request: PrintJobRequest,
        device: DeviceDescriptor,
        sourceProject: DesignProject? = nil,
        sourceImageData: Data? = nil,
        sourceImageExtension: String? = nil
    ) throws -> JobRecord {
        switch request.content {
            case .text(let text): do {
                return try save(
                    kind: .printing,
                    title: request.title,
                    device: device,
                    artifactData: Data(text.utf8),
                    fileExtension: "txt"
                );
            }

            case .image(let imageData, let fileExtension): do {
                return try save(
                    kind: .printing,
                    title: request.title,
                    device: device,
                    artifactData: imageData,
                    fileExtension: fileExtension,
                    designCategory: request.designCategory,
                    canvasWidthMillimeters: request.canvasWidthMillimeters,
                    canvasHeightMillimeters: request.canvasHeightMillimeters,
                    sourceProject: sourceProject,
                    sourceImageData: sourceImageData,
                    sourceImageExtension: sourceImageExtension
                );
            }
        }
    }

    ///
    /// Job Library - Save Scan.
    ///
    /// Keeps the original, a reviewed crop, or both according to one app-wide
    /// choice. Scanner adapters only acquire pixels and never decide storage.
    ///
    /// - Parameters:
    ///   - result: Acquired image bytes.
    ///   - title: Name shown in the library.
    ///   - device: Source device.
    ///   - saveOption: Files the user chose to retain.
    ///   - croppedImageData: Reviewed full-resolution crop when required.
    ///   - editSettings: Adjustable crop and correction settings when both files are kept.
    ///   - category: User-managed Library category for this acquisition.
    /// - Returns: Saved library record.
    /// - Throws: A local file or invalid extension error.
    ///
    /// - Since: 1.0.0
    ///
    public func saveScan(
        _ result: ScanJobResult,
        title: String,
        device: DeviceDescriptor,
        saveOption: ScanSaveOption = .original,
        croppedImageData: Data? = nil,
        editSettings: ScanEditSettings? = nil,
        category: String? = nil
    ) throws -> JobRecord {
        switch saveOption {
            case .original: do {
                return try save(
                    kind: .scanning,
                    title: title,
                    device: device,
                    artifactData: result.imageData,
                    fileExtension: result.fileExtension,
                    scanSaveOption: .original,
                    scanCategory: category
                );
            }

            case .cropped: do {
                guard let croppedImageData = croppedImageData else {
                    throw JobLibraryError.missingCroppedScan;
                }

                return try save(
                    kind: .scanning,
                    title: title,
                    device: device,
                    artifactData: croppedImageData,
                    fileExtension: "png",
                    scanSaveOption: .cropped,
                    scanCategory: category
                );
            }

            case .both: do {
                guard let croppedImageData = croppedImageData,
                      let editSettings = editSettings else {
                    throw JobLibraryError.missingCroppedScan;
                }

                let record = try save(
                    kind: .scanning,
                    title: title,
                    device: device,
                    artifactData: result.imageData,
                    fileExtension: result.fileExtension,
                    scanSaveOption: .both,
                    scanCategory: category
                );

                do {
                    _ = try saveScanEdit(
                        for: record,
                        settings: editSettings,
                        editedImageData: croppedImageData
                    );
                } catch {
                    try? delete(record);
                    throw error;
                }

                return record;
            }
        }
    }

    ///
    /// Job Library - Records.
    ///
    /// Loads saved jobs in reverse completion order.
    /// A missing library folder represents an empty library.
    ///
    /// - Returns: Completed job records.
    /// - Throws: A file or decoding error.
    ///
    /// - Since: 1.0.0
    ///
    public func records() throws -> [JobRecord] {
        let recordsURL = rootURL.appendingPathComponent("records", isDirectory: true);

        guard fileManager.fileExists(atPath: recordsURL.path) else {
            return [];
        }

        let files = try fileManager.contentsOfDirectory(
            at: recordsURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        );
        var records: [JobRecord] = [];

        for file in files where file.pathExtension == "json" {
            let data = try Data(contentsOf: file);
            records.append(try JSONDecoder().decode(JobRecord.self, from: data));
        }

        return records.sorted { left, right in
            return left.createdAt > right.createdAt;
        };
    }

    ///
    /// Job Library - Rename.
    ///
    /// Updates only a completed job's display name. Its timestamp, device,
    /// and original artifact remain unchanged.
    ///
    /// - Since: 1.0.0
    ///
    public func rename(_ record: JobRecord, to title: String) throws -> JobRecord {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines);

        guard !trimmedTitle.isEmpty else {
            throw JobLibraryError.invalidTitle;
        }

        let metadataURL = recordURL(for: record);
        let metadata = try Data(contentsOf: metadataURL);
        let savedRecord = try JSONDecoder().decode(JobRecord.self, from: metadata);
        let renamedRecord = JobRecord(
            id: savedRecord.id,
            kind: savedRecord.kind,
            title: trimmedTitle,
            deviceName: savedRecord.deviceName,
            createdAt: savedRecord.createdAt,
            artifactFilename: savedRecord.artifactFilename,
            isSimulated: savedRecord.isSimulated,
            designCategory: savedRecord.designCategory,
            canvasWidthMillimeters: savedRecord.canvasWidthMillimeters,
            canvasHeightMillimeters: savedRecord.canvasHeightMillimeters,
            sourceProject: savedRecord.sourceProject,
            sourceImageFilename: savedRecord.sourceImageFilename,
            scanSaveOption: savedRecord.scanSaveOption,
            scanCategory: savedRecord.scanCategory
        );
        let renamedMetadata = try JSONEncoder().encode(renamedRecord);
        try renamedMetadata.write(to: metadataURL, options: .atomic);

        return renamedRecord;
    }

    ///
    /// Job Library - Delete.
    ///
    /// Moves a job's metadata, original, and derived scan files together
    /// before removing them. A move failure restores files already moved.
    ///
    /// - Since: 1.0.0
    ///
    public func delete(_ record: JobRecord) throws {
        let metadataURL = recordURL(for: record);
        let metadata = try Data(contentsOf: metadataURL);
        let savedRecord = try JSONDecoder().decode(JobRecord.self, from: metadata);
        let artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true);
        let editsURL = rootURL.appendingPathComponent("scan-edits", isDirectory: true);
        let stagingURL = rootURL
            .appendingPathComponent("deleting", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true);
        try fileManager.createDirectory(at: stagingURL, withIntermediateDirectories: true);

        var files: [(source: URL, destination: URL)] = [
            (metadataURL, stagingURL.appendingPathComponent("record.json")),
            (artifactsURL.appendingPathComponent(savedRecord.artifactFilename), stagingURL.appendingPathComponent("original.\(URL(fileURLWithPath: savedRecord.artifactFilename).pathExtension)")),
            (artifactsURL.appendingPathComponent("\(savedRecord.id.uuidString)-edited.png"), stagingURL.appendingPathComponent("edited.png")),
            (editsURL.appendingPathComponent("\(savedRecord.id.uuidString).json"), stagingURL.appendingPathComponent("settings.json")),
        ];

        if let sourceImageFilename = savedRecord.sourceImageFilename {
            files.append((
                artifactsURL.appendingPathComponent(sourceImageFilename),
                stagingURL.appendingPathComponent("source.\(URL(fileURLWithPath: sourceImageFilename).pathExtension)")
            ));
        }

        var movedFiles: [(source: URL, destination: URL)] = [];

        do {
            for file in files where fileManager.fileExists(atPath: file.source.path) {
                try fileManager.moveItem(at: file.source, to: file.destination);
                movedFiles.append(file);
            }
        } catch {
            for file in movedFiles.reversed() {
                try? fileManager.moveItem(at: file.destination, to: file.source);
            }

            try? fileManager.removeItem(at: stagingURL);
            throw error;
        }

        try fileManager.removeItem(at: stagingURL);
    }

    ///
    /// Job Library - Artifact URL.
    ///
    /// Resolves a saved artifact for sharing or preview.
    /// The caller should use a record returned by this library.
    ///
    /// - Parameter record: Saved job metadata.
    /// - Returns: Local artifact URL.
    ///
    /// - Since: 1.0.0
    ///
    public func artifactURL(for record: JobRecord) -> URL {
        return rootURL
            .appendingPathComponent("artifacts", isDirectory: true)
            .appendingPathComponent(record.artifactFilename);
    }

    ///
    /// Job Library - Artifact Data.
    ///
    /// Loads saved bytes for previews and export checks.
    /// Reading happens behind the library actor boundary.
    ///
    /// - Parameter record: Saved job metadata.
    /// - Returns: Stored artifact bytes.
    /// - Throws: A local file error.
    ///
    /// - Since: 1.0.0
    ///
    public func artifactData(for record: JobRecord) throws -> Data {
        return try Data(contentsOf: artifactURL(for: record));
    }

    ///
    /// Job Library - Preview Artifact Data.
    ///
    /// Uses the reviewed crop as the Library-facing image when both scan files
    /// were retained. The complete acquisition remains the primary stored
    /// artifact for export and future non-destructive edits.
    ///
    /// - Parameter record: Saved job metadata.
    /// - Returns: Bytes that should represent the item in Library.
    /// - Throws: A local file error.
    ///
    /// - Since: 1.0.0
    ///
    public func previewArtifactData(for record: JobRecord) throws -> Data {
        if record.kind == .scanning,
           record.scanSaveOption == .both,
           let editedURL = editedScanURL(for: record) {
            return try Data(contentsOf: editedURL);
        }

        return try artifactData(for: record);
    }

    ///
    /// Job Library - Source Image Data.
    ///
    /// Restores the imported image captured with a rendered print design.
    /// Older jobs and text-only prints do not have one.
    ///
    /// - Since: 1.0.0
    ///
    public func sourceImageData(for record: JobRecord) throws -> Data? {
        guard let sourceImageFilename = record.sourceImageFilename else {
            return nil;
        }

        let sourceImageURL = rootURL
            .appendingPathComponent("artifacts", isDirectory: true)
            .appendingPathComponent(sourceImageFilename);

        return try Data(contentsOf: sourceImageURL);
    }

    ///
    /// Job Library - Archived Jobs.
    ///
    /// Captures every original artifact and optional non-destructive companion
    /// file without rerendering or recompressing content.
    ///
    /// - Since: 1.0.0
    ///
    public func archivedJobs() throws -> [IvratoArchivedJob] {
        let records = try records();
        let artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true);
        let editsURL = rootURL.appendingPathComponent("scan-edits", isDirectory: true);

        return try records.map { record in
            let artifact = IvratoArchiveAsset(
                filename: record.artifactFilename,
                data: try artifactData(for: record)
            );
            let sourceImage = try record.sourceImageFilename.map { sourceImageFilename in
                let sourceImageURL = artifactsURL.appendingPathComponent(sourceImageFilename);

                return IvratoArchiveAsset(
                    filename: sourceImageFilename,
                    data: try Data(contentsOf: sourceImageURL)
                );
            };
            let editedScanFilename = "\(record.id.uuidString)-edited.png";
            let editedScanURL = artifactsURL.appendingPathComponent(editedScanFilename);
            let editedScan = fileManager.fileExists(atPath: editedScanURL.path)
                ? IvratoArchiveAsset(
                    filename: editedScanFilename,
                    data: try Data(contentsOf: editedScanURL)
                )
                : nil;
            let settingsFilename = "\(record.id.uuidString).json";
            let settingsURL = editsURL.appendingPathComponent(settingsFilename);
            let scanEditSettings = fileManager.fileExists(atPath: settingsURL.path)
                ? IvratoArchiveAsset(
                    filename: settingsFilename,
                    data: try Data(contentsOf: settingsURL)
                )
                : nil;

            return IvratoArchivedJob(
                record: record,
                artifact: artifact,
                sourceImage: sourceImage,
                editedScan: editedScan,
                scanEditSettings: scanEditSettings
            );
        };
    }

    ///
    /// Job Library - Restore.
    ///
    /// Adds missing completed jobs during document import or replaces all jobs
    /// when applying a newer cloud snapshot.
    ///
    /// - Since: 1.0.0
    ///
    public func restore(
        _ archivedJobs: [IvratoArchivedJob],
        mode: IvratoArchiveImportMode
    ) throws {
        let recordsURL = rootURL.appendingPathComponent("records", isDirectory: true);
        let artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true);
        let editsURL = rootURL.appendingPathComponent("scan-edits", isDirectory: true);

        if mode == .replace {
            for folderURL in [recordsURL, artifactsURL, editsURL] {
                if fileManager.fileExists(atPath: folderURL.path) {
                    try fileManager.removeItem(at: folderURL);
                }
            }
        }

        try fileManager.createDirectory(at: recordsURL, withIntermediateDirectories: true);
        try fileManager.createDirectory(at: artifactsURL, withIntermediateDirectories: true);
        try fileManager.createDirectory(at: editsURL, withIntermediateDirectories: true);

        for archivedJob in archivedJobs {
            let record = archivedJob.record;
            let metadataURL = recordsURL.appendingPathComponent("\(record.id.uuidString).json");

            if mode == .merge && fileManager.fileExists(atPath: metadataURL.path) {
                continue;
            }

            guard isSafeArchiveFilename(record.artifactFilename),
                  archivedJob.artifact.filename == record.artifactFilename else {
                throw IvratoArchiveError.invalidAssetFilename(record.artifactFilename);
            }

            let artifactURL = artifactsURL.appendingPathComponent(record.artifactFilename);
            try archivedJob.artifact.data.write(to: artifactURL, options: .atomic);

            if let sourceImageFilename = record.sourceImageFilename {
                guard isSafeArchiveFilename(sourceImageFilename) else {
                    throw IvratoArchiveError.invalidAssetFilename(sourceImageFilename);
                }

                guard let sourceImage = archivedJob.sourceImage,
                      sourceImage.filename == sourceImageFilename else {
                    throw IvratoArchiveError.missingAsset(sourceImageFilename);
                }

                let sourceImageURL = artifactsURL.appendingPathComponent(sourceImageFilename);
                try sourceImage.data.write(to: sourceImageURL, options: .atomic);
            }

            if let editedScan = archivedJob.editedScan {
                guard isSafeArchiveFilename(editedScan.filename) else {
                    throw IvratoArchiveError.invalidAssetFilename(editedScan.filename);
                }

                let editedScanURL = artifactsURL.appendingPathComponent(editedScan.filename);
                try editedScan.data.write(to: editedScanURL, options: .atomic);
            }

            if let scanEditSettings = archivedJob.scanEditSettings {
                guard isSafeArchiveFilename(scanEditSettings.filename) else {
                    throw IvratoArchiveError.invalidAssetFilename(scanEditSettings.filename);
                }

                let settingsURL = editsURL.appendingPathComponent(scanEditSettings.filename);
                try scanEditSettings.data.write(to: settingsURL, options: .atomic);
            }

            let metadata = try JSONEncoder().encode(record);
            try metadata.write(to: metadataURL, options: .atomic);
        }
    }

    ///
    /// Job Library - Scan Edit Settings.
    ///
    /// Restores non-destructive adjustments for a completed scan.
    /// A scan without edits starts with its untouched original image.
    ///
    /// - Since: 1.0.0
    ///
    public func scanEditSettings(for record: JobRecord) throws -> ScanEditSettings {
        guard record.kind == .scanning else {
            throw DeviceOperationError.unsupportedCapability;
        }

        let settingsURL = rootURL
            .appendingPathComponent("scan-edits", isDirectory: true)
            .appendingPathComponent("\(record.id.uuidString).json");

        guard fileManager.fileExists(atPath: settingsURL.path) else {
            return ScanEditSettings();
        }

        return try JSONDecoder().decode(ScanEditSettings.self, from: Data(contentsOf: settingsURL));
    }

    ///
    /// Job Library - Edited Scan URL.
    ///
    /// Finds the rendered copy only after it has been saved successfully.
    /// The original artifact URL always continues to point to the acquisition.
    ///
    /// - Since: 1.0.0
    ///
    public func editedScanURL(for record: JobRecord) -> URL? {
        guard record.kind == .scanning else {
            return nil;
        }

        let url = rootURL
            .appendingPathComponent("artifacts", isDirectory: true)
            .appendingPathComponent("\(record.id.uuidString)-edited.png");

        return fileManager.fileExists(atPath: url.path) ? url : nil;
    }

    ///
    /// Job Library - Save Scan Edit.
    ///
    /// Writes a rendered PNG and its edit settings beside the original scan.
    /// Reediting replaces only the derived copy, never the acquisition data.
    ///
    /// - Since: 1.0.0
    ///
    public func saveScanEdit(
        for record: JobRecord,
        settings: ScanEditSettings,
        editedImageData: Data
    ) throws -> URL {
        guard record.kind == .scanning else {
            throw DeviceOperationError.unsupportedCapability;
        }

        let originalURL = artifactURL(for: record);

        guard fileManager.fileExists(atPath: originalURL.path) else {
            throw CocoaError(.fileNoSuchFile);
        }

        let editsURL = rootURL.appendingPathComponent("scan-edits", isDirectory: true);
        let artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true);
        try fileManager.createDirectory(at: editsURL, withIntermediateDirectories: true);
        let editedURL = artifactsURL.appendingPathComponent("\(record.id.uuidString)-edited.png");
        let settingsURL = editsURL.appendingPathComponent("\(record.id.uuidString).json");
        let settingsData = try JSONEncoder().encode(settings);
        try editedImageData.write(to: editedURL, options: .atomic);
        try settingsData.write(to: settingsURL, options: .atomic);

        return editedURL;
    }

    ///
    /// Job Library - Save.
    ///
    /// Writes the original artifact before its metadata record.
    /// Failed metadata writes remove the orphaned artifact.
    ///
    /// - Parameters:
    ///   - kind: Print or scan workflow.
    ///   - title: Name shown in the library.
    ///   - device: Device used for the job.
    ///   - artifactData: Original content bytes.
    ///   - fileExtension: File type suffix.
    ///   - designCategory: Design type for a rendered print, when known.
    ///   - canvasWidthMillimeters: Design width, separate from printer media.
    ///   - canvasHeightMillimeters: Design height, separate from printer media.
    ///   - sourceProject: Editable design values captured at print time.
    ///   - sourceImageData: Imported image bytes used by the design.
    ///   - sourceImageExtension: File type for that imported image.
    ///   - scanCategory: User-managed Library category for a scan.
    /// - Returns: Saved library record.
    /// - Throws: A local file or invalid extension error.
    ///
    /// - Since: 1.0.0
    ///
    private func save(
        kind: JobKind,
        title: String,
        device: DeviceDescriptor,
        artifactData: Data,
        fileExtension: String,
        designCategory: DesignCategory? = nil,
        canvasWidthMillimeters: Double? = nil,
        canvasHeightMillimeters: Double? = nil,
        sourceProject: DesignProject? = nil,
        sourceImageData: Data? = nil,
        sourceImageExtension: String? = nil,
        scanSaveOption: ScanSaveOption? = nil,
        scanCategory: String? = nil
    ) throws -> JobRecord {
        guard fileExtension.range(of: "^[A-Za-z0-9]{1,8}$", options: .regularExpression) != nil else {
            throw DeviceOperationError.invalidArtifactType;
        }

        if sourceImageData != nil {
            guard let sourceImageExtension = sourceImageExtension,
                  sourceImageExtension.range(of: "^[A-Za-z0-9]{1,8}$", options: .regularExpression) != nil else {
                throw DeviceOperationError.invalidArtifactType;
            }
        }

        let recordsURL = rootURL.appendingPathComponent("records", isDirectory: true);
        let artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true);
        try fileManager.createDirectory(at: recordsURL, withIntermediateDirectories: true);
        try fileManager.createDirectory(at: artifactsURL, withIntermediateDirectories: true);

        let identifier = UUID();
        let artifactFilename = "\(identifier.uuidString).\(fileExtension.lowercased())";
        let artifactURL = artifactsURL.appendingPathComponent(artifactFilename);
        let sourceImageFilename = sourceImageExtension.map { imageExtension in
            "\(identifier.uuidString)-source.\(imageExtension.lowercased())"
        };
        let record = JobRecord(
            id: identifier,
            kind: kind,
            title: title,
            deviceName: device.name,
            createdAt: Date(),
            artifactFilename: artifactFilename,
            isSimulated: device.isSimulated,
            designCategory: designCategory,
            canvasWidthMillimeters: canvasWidthMillimeters,
            canvasHeightMillimeters: canvasHeightMillimeters,
            sourceProject: sourceProject,
            sourceImageFilename: sourceImageData == nil ? nil : sourceImageFilename,
            scanSaveOption: scanSaveOption,
            scanCategory: scanCategory
        );

        try artifactData.write(to: artifactURL, options: .atomic);

        do {
            if let sourceImageData = sourceImageData,
               let sourceImageFilename = sourceImageFilename {
                let sourceImageURL = artifactsURL.appendingPathComponent(sourceImageFilename);
                try sourceImageData.write(to: sourceImageURL, options: .atomic);
            }

            let metadata = try JSONEncoder().encode(record);
            let recordURL = recordsURL.appendingPathComponent("\(identifier.uuidString).json");
            try metadata.write(to: recordURL, options: .atomic);
        } catch {
            try? fileManager.removeItem(at: artifactURL);

            if let sourceImageFilename = sourceImageFilename {
                let sourceImageURL = artifactsURL.appendingPathComponent(sourceImageFilename);
                try? fileManager.removeItem(at: sourceImageURL);
            }

            throw error;
        }

        return record;
    }

    ///
    /// Job Library - Record URL.
    ///
    /// Resolves metadata by stable job identity for rename and deletion.
    /// The artifact filename is read from that stored metadata.
    ///
    /// - Since: 1.0.0
    ///
    private func recordURL(for record: JobRecord) -> URL {
        return rootURL
            .appendingPathComponent("records", isDirectory: true)
            .appendingPathComponent("\(record.id.uuidString).json");
    }

    ///
    /// Job Library - Is Safe Archive Filename.
    ///
    /// Restricts imported assets to one file name inside managed storage.
    /// Nested paths and traversal components are rejected before writing.
    ///
    /// - Since: 1.0.0
    ///
    private func isSafeArchiveFilename(_ filename: String) -> Bool {
        return !filename.isEmpty
            && filename != "."
            && filename != ".."
            && URL(fileURLWithPath: filename).lastPathComponent == filename;
    }
}
