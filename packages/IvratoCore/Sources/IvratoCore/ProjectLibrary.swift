import Foundation;

///
/// Project Library Error.
///
/// Names validation failures so the editor can give a useful correction.
/// File system errors continue to surface from Foundation.
///
/// - Since: 1.0.0
///
public enum ProjectLibraryError: LocalizedError {
    case invalidCanvas;
    case invalidImageType;

    ///
    /// Project Library Error - Error Description.
    ///
    /// Gives the editor a short explanation for invalid saved content.
    /// This is shown beside its Save action.
    ///
    /// - Since: 1.0.0
    ///
    public var errorDescription: String? {
        switch self {
            case .invalidCanvas: do {
                return String(localized: "Canvas width and height must be between 1 and 1,000 mm.", bundle: .module);
            }

            case .invalidImageType: do {
                return String(localized: "Choose an image with a supported file extension.", bundle: .module);
            }
        }
    }
}

///
/// Project Library.
///
/// Stores editable designs apart from immutable completed job artifacts.
/// Imported image bytes live beside each project's JSON metadata.
///
/// - Since: 1.0.0
///
public actor ProjectLibrary {
    private let rootURL: URL;
    private let fileManager: FileManager;

    ///
    /// Project Library - Constructor.
    ///
    /// Accepts a caller-chosen folder for app and test isolation.
    /// The app uses its Application Support container.
    ///
    /// - Since: 1.0.0
    ///
    public init(rootURL: URL) {
        self.rootURL = rootURL;
        self.fileManager = FileManager.default;
    }

    ///
    /// Project Library - Projects.
    ///
    /// Loads saved designs with the most recently edited first.
    /// A missing root folder is an empty project library.
    ///
    /// - Since: 1.0.0
    ///
    public func projects() throws -> [DesignProject] {
        guard fileManager.fileExists(atPath: rootURL.path) else {
            return [];
        }

        let folders = try fileManager.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        );
        var projects: [DesignProject] = [];

        for folder in folders {
            let metadataURL = folder.appendingPathComponent("project.json");

            if fileManager.fileExists(atPath: metadataURL.path) {
                let data = try Data(contentsOf: metadataURL);
                projects.append(try JSONDecoder().decode(DesignProject.self, from: data));
            }
        }

        return projects.sorted { left, right in
            return left.updatedAt > right.updatedAt;
        };
    }

    ///
    /// Project Library - Save.
    ///
    /// Saves a draft and optionally replaces its imported image.
    /// An unchanged image remains available when text or dimensions change.
    ///
    /// - Since: 1.0.0
    ///
    public func save(
        _ project: DesignProject,
        importedImageData: Data? = nil,
        imageExtension: String? = nil
    ) throws -> DesignProject {
        guard project.hasValidCanvasDimensions else {
            throw ProjectLibraryError.invalidCanvas;
        }

        let projectURL = rootURL.appendingPathComponent(project.id.uuidString, isDirectory: true);
        let metadataURL = projectURL.appendingPathComponent("project.json");
        try fileManager.createDirectory(at: projectURL, withIntermediateDirectories: true);

        let previousProject: DesignProject?;

        if fileManager.fileExists(atPath: metadataURL.path) {
            let previousData = try Data(contentsOf: metadataURL);
            previousProject = try JSONDecoder().decode(DesignProject.self, from: previousData);
        } else {
            previousProject = nil;
        }

        var savedProject = project;
        savedProject.title = project.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? String(localized: "Untitled design", bundle: .module, comment: "Default name for a design saved without a name.")
            : project.title.trimmingCharacters(in: .whitespacesAndNewlines);
        savedProject.updatedAt = Date();

        var newImageURL: URL?;

        if let importedImageData = importedImageData {
            guard let imageExtension = imageExtension,
                  imageExtension.range(of: "^[A-Za-z0-9]{1,8}$", options: .regularExpression) != nil else {
                throw ProjectLibraryError.invalidImageType;
            }

            let imageFilename = "image-\(UUID().uuidString).\(imageExtension.lowercased())";
            let imageURL = projectURL.appendingPathComponent(imageFilename);
            try importedImageData.write(to: imageURL, options: .atomic);
            savedProject.imageFilename = imageFilename;
            newImageURL = imageURL;
        }

        do {
            let metadata = try JSONEncoder().encode(savedProject);
            try metadata.write(to: metadataURL, options: .atomic);
        } catch {
            if let newImageURL = newImageURL {
                try? fileManager.removeItem(at: newImageURL);
            }

            throw error;
        }

        if let previousProject = previousProject,
           previousProject.imageFilename != savedProject.imageFilename,
           let oldImageFilename = previousProject.imageFilename {
            let oldImageURL = projectURL.appendingPathComponent(oldImageFilename);
            try? fileManager.removeItem(at: oldImageURL);
        }

        return savedProject;
    }

    ///
    /// Project Library - Image Data.
    ///
    /// Loads an imported image for the live canvas preview.
    /// The original image bytes are not modified by editor settings.
    ///
    /// - Since: 1.0.0
    ///
    public func imageData(for project: DesignProject) throws -> Data? {
        guard let imageFilename = project.imageFilename else {
            return nil;
        }

        let imageURL = rootURL
            .appendingPathComponent(project.id.uuidString, isDirectory: true)
            .appendingPathComponent(imageFilename);

        return try Data(contentsOf: imageURL);
    }

    ///
    /// Project Library - Delete.
    ///
    /// Removes one editable design and every app-managed asset stored beside
    /// it. A project that is already absent is treated as deleted.
    ///
    /// - Parameter project: Saved project to remove.
    ///
    /// - Since: 1.0.0
    ///
    public func delete(_ project: DesignProject) throws {
        let projectURL = rootURL.appendingPathComponent(project.id.uuidString, isDirectory: true);

        guard fileManager.fileExists(atPath: projectURL.path) else {
            return;
        }

        try fileManager.removeItem(at: projectURL);
    }

    ///
    /// Project Library - Archived Projects.
    ///
    /// Pairs every design with the exact imported image bytes it references.
    /// The archive store uses this for document export and cloud snapshots.
    ///
    /// - Since: 1.0.0
    ///
    public func archivedProjects() throws -> [IvratoArchivedProject] {
        return try projects().map { project in
            let image = try imageData(for: project).map { data in
                return IvratoArchiveAsset(
                    filename: project.imageFilename ?? "",
                    data: data
                );
            };

            return IvratoArchivedProject(project: project, image: image);
        };
    }

    ///
    /// Project Library - Restore.
    ///
    /// Merges newer projects by identity or replaces the complete local set for
    /// an authoritative platform-cloud snapshot.
    ///
    /// - Since: 1.0.0
    ///
    public func restore(
        _ archivedProjects: [IvratoArchivedProject],
        mode: IvratoArchiveImportMode
    ) throws {
        if mode == .replace && fileManager.fileExists(atPath: rootURL.path) {
            try fileManager.removeItem(at: rootURL);
        }

        for archivedProject in archivedProjects {
            let project = archivedProject.project;
            let projectURL = rootURL.appendingPathComponent(project.id.uuidString, isDirectory: true);
            let metadataURL = projectURL.appendingPathComponent("project.json");

            if mode == .merge && fileManager.fileExists(atPath: metadataURL.path) {
                let localData = try Data(contentsOf: metadataURL);
                let localProject = try JSONDecoder().decode(DesignProject.self, from: localData);

                if localProject.updatedAt > project.updatedAt {
                    continue;
                }
            }

            try fileManager.createDirectory(at: projectURL, withIntermediateDirectories: true);

            if let imageFilename = project.imageFilename {
                guard isSafeArchiveFilename(imageFilename) else {
                    throw IvratoArchiveError.invalidAssetFilename(imageFilename);
                }

                guard let image = archivedProject.image,
                      image.filename == imageFilename else {
                    throw IvratoArchiveError.missingAsset(imageFilename);
                }

                let imageURL = projectURL.appendingPathComponent(imageFilename);
                try image.data.write(to: imageURL, options: .atomic);
            }

            let metadata = try JSONEncoder().encode(project);
            try metadata.write(to: metadataURL, options: .atomic);
        }
    }

    ///
    /// Project Library - Is Safe Archive Filename.
    ///
    /// Rejects path traversal and nested paths before resolving imported files.
    /// Only a single ordinary path component can enter project storage.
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
