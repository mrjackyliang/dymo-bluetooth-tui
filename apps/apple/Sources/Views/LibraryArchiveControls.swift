import SwiftUI;
import UniformTypeIdentifiers;

///
/// Library Archive Controls.
///
/// Gives iOS and macOS the same native import and export behavior while each
/// platform keeps its existing Library layout.
///
/// - Since: 1.0.0
///
internal struct LibraryArchiveControls: View {
    @ObservedObject internal var model: AppModel;
    @State private var isImporterPresented: Bool = false;
    @State private var isExporterPresented: Bool = false;
    @State private var exportDocument: IvratoArchiveDocument?;
    @State private var statusMessage: String?;
    @State private var isWorking: Bool = false;

    ///
    /// Library Archive Controls - Body.
    ///
    /// Uses platform document pickers and keeps transient transfer status close
    /// to the actions that produced it.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    isImporterPresented = true;
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down");
                }
                .disabled(isWorking);

                Button {
                    prepareExport();
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up");
                }
                .disabled(isWorking);

                if isWorking {
                    ProgressView()
                        .controlSize(.small);
                }
            }

            if let visibleMessage = statusMessage ?? model.cloudSyncMessage {
                Text(visibleMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.ivratoArchive, .json]
        ) { result in
            importArchive(result);
        }
        .fileExporter(
            isPresented: $isExporterPresented,
            document: exportDocument,
            contentType: .ivratoArchive,
            defaultFilename: "Ivrato Library"
        ) { result in
            switch result {
                case .success: do {
                    statusMessage = String(localized: "Ivrato archive exported.");
                }

                case .failure(let error): do {
                    statusMessage = error.localizedDescription;
                }
            }
        };
    }

    ///
    /// Library Archive Controls - Prepare Export.
    ///
    /// Builds the snapshot before opening the save panel so every artifact is
    /// already validated and readable.
    ///
    /// - Since: 1.0.0
    ///
    private func prepareExport() {
        isWorking = true;
        statusMessage = nil;

        Task {
            defer {
                isWorking = false;
            }

            do {
                let data = try await model.exportArchiveData();
                exportDocument = IvratoArchiveDocument(data: data);
                isExporterPresented = true;
            } catch {
                statusMessage = error.localizedDescription;
            }
        }
    }

    ///
    /// Library Archive Controls - Import Archive.
    ///
    /// Reads a security-scoped document and merges it through the validated core
    /// archive store before refreshing visible projects and jobs.
    ///
    /// - Since: 1.0.0
    ///
    private func importArchive(_ result: Result<URL, Error>) {
        switch result {
            case .success(let url): do {
                isWorking = true;
                statusMessage = nil;

                Task {
                    defer {
                        isWorking = false;
                    }

                    let hasSecurityAccess = url.startAccessingSecurityScopedResource();
                    defer {
                        if hasSecurityAccess {
                            url.stopAccessingSecurityScopedResource();
                        }
                    }

                    do {
                        let data = try Data(contentsOf: url);
                        try await model.importArchiveData(data);
                        statusMessage = String(localized: "Ivrato archive imported.");
                    } catch {
                        statusMessage = error.localizedDescription;
                    }
                }
            }

            case .failure(let error): do {
                statusMessage = error.localizedDescription;
            }
        }
    }
}
