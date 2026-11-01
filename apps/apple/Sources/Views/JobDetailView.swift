import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Job Detail View.
///
/// Previews the preferred saved text or image from a completed job.
/// A scan that retains both files shows its crop while export preserves the
/// complete acquisition.
///
/// - Since: 1.0.0
///
internal struct JobDetailView: View {
    @ObservedObject internal var model: AppModel;
    @State private var record: JobRecord;
    @State private var artifactData: Data?;
    @State private var artifactURL: URL?;
    @State private var errorMessage: String?;
    @State private var renameTitle: String;
    @State private var isRenamePresented: Bool = false;
    @State private var isDeletePresented: Bool = false;
    @State private var isUpdating: Bool = false;
    @State private var editableCopy: DesignProject?;
    @State private var isEditorPresented: Bool = false;
    @Environment(\.dismiss) private var dismiss;

    ///
    /// Job Detail View - Constructor.
    ///
    /// Starts with the selected Library record and keeps its displayed title
    /// current when the user renames it without leaving the detail screen.
    ///
    /// - Since: 1.0.0
    ///
    internal init(model: AppModel, record: JobRecord) {
        self.model = model;
        self._record = State(initialValue: record);
        self._renameTitle = State(initialValue: record.title);
    }

    ///
    /// Job Detail View - Body.
    ///
    /// Separates artifact preview from controls on Mac.
    /// Loading happens asynchronously so navigation stays responsive.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            MacStageLayout(stageBackground: Color(nsColor: .windowBackgroundColor)) {
                desktopPreview;
            } inspector: {
                desktopDetails;
            };
            #else
            mobileDetails;
            #endif
        }
        .navigationTitle(detailNavigationTitle)
        .navigationDestination(isPresented: $isEditorPresented) {
            if let editableCopy = editableCopy {
                DesignEditorView(model: model, initialProject: editableCopy);
            }
        }
        .alert("Rename Library Item", isPresented: $isRenamePresented) {
            TextField("Name", text: $renameTitle);
            Button("Cancel", role: .cancel) {};
            Button("Save") {
                Task {
                    await renameItem();
                }
            };
        } message: {
            Text("Change the name shown in Library. The saved file stays the same.");
        }
        .confirmationDialog(
            "Delete \(record.title)?",
            isPresented: $isDeletePresented,
            titleVisibility: .visible
        ) {
            Button("Delete Library Item", role: .destructive) {
                Task {
                    await deleteItem();
                }
            };
        } message: {
            Text("This permanently removes the saved job and every file kept with it from Ivrato.");
        }
        .task {
            do {
                let artifact = try await model.artifact(for: record);
                artifactData = try await model.libraryPreviewData(for: record);
                artifactURL = artifact.1;
            } catch {
                errorMessage = error.localizedDescription;
            }
        };
    }

    #if os(iOS)
    ///
    /// Job Detail View - Mobile Details.
    ///
    /// Places the preferred preview before export actions and job facts.
    /// A phone can inspect the full image without an inset form row.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileDetails: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label(previewHeading, systemImage: record.kind == .scanning ? "scanner" : "printer")
                            .font(.subheadline.bold());
                        Spacer(minLength: 0);
                        if record.isSimulated {
                            Text("DEMO")
                                .font(.caption2.bold())
                                .foregroundStyle(.tint);
                        }
                    }

                    mobilePreview;

                    Label(previewFootnote, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }
                .padding(16)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));

                VStack(alignment: .leading, spacing: 14) {
                    Text(savedFileSectionTitle)
                        .font(.headline);

                    if let artifactURL = artifactURL {
                        ShareLink(item: artifactURL) {
                            Label(exportButtonTitle, systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity);
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large);
                    }

                    if record.kind == .scanning {
                        NavigationLink {
                            ScanReviewView(model: model, record: record);
                        } label: {
                            Label("Review and Edit Scan", systemImage: "crop.rotate")
                                .frame(maxWidth: .infinity);
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large);
                    } else {
                        Button {
                            Task {
                                await editCopy();
                            }
                        } label: {
                            Label("Edit Copy in Create", systemImage: "square.and.pencil")
                                .frame(maxWidth: .infinity);
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(isUpdating || artifactData == nil);

                        Text(editCopyNote)
                            .font(.caption)
                            .foregroundStyle(.secondary);
                    }

                    if let errorMessage = errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red);
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));

                VStack(alignment: .leading, spacing: 12) {
                    Text("Manage item")
                        .font(.headline);

                    Button {
                        renameTitle = record.title;
                        isRenamePresented = true;
                    } label: {
                        Label("Rename", systemImage: "pencil")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.bordered)
                    .disabled(isUpdating);

                    Button(role: .destructive) {
                        isDeletePresented = true;
                    } label: {
                        Label("Delete", systemImage: "trash")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.bordered)
                    .disabled(isUpdating);
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));

                VStack(alignment: .leading, spacing: 12) {
                    Text("Job information")
                        .font(.headline);
                    mobileFact("Type", value: artifactTypeTitle);
                    Divider();
                    mobileFact("Device", value: record.deviceName);

                    if let scanCategory = record.scanCategory {
                        Divider();
                        mobileFact("Category", value: scanCategory);
                    }

                    Divider();
                    mobileFact("Completed", value: record.createdAt.formatted(date: .abbreviated, time: .shortened));

                    if let canvasWidthMillimeters = record.canvasWidthMillimeters,
                       let canvasHeightMillimeters = record.canvasHeightMillimeters {
                        Divider();
                        mobileFact(
                            "Design canvas",
                            value: String(localized: "\(canvasWidthMillimeters.formatted()) × \(canvasHeightMillimeters.formatted()) mm")
                        );
                    }

                    if let previewImage = previewImage {
                        Divider();
                        mobileFact("Saved image", value: String(localized: "\(previewImage.width) × \(previewImage.height) px"));
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity);
        }
        .background(Color.secondary.opacity(0.05));
    }

    ///
    /// Job Detail View - Mobile Preview.
    ///
    /// Fits all saved image pixels within the available phone width.
    /// Unsized text remains a source document with a clear layout notice.
    ///
    /// - Since: 1.0.0
    ///
    private var mobilePreview: some View {
        Group {
            if let previewImage = previewImage {
                Image(decorative: previewImage, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 460)
                    .padding(12)
                    .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel(previewAccessibilityLabel)
                    .accessibilityIdentifier("ivrato.library.detail.preview");
            } else if record.kind == .scanning && artifactData != nil {
                ContentUnavailableView("Preview Unavailable", systemImage: "photo")
                    .frame(maxWidth: .infinity, minHeight: 200);
            } else if let artifactData = artifactData {
                VStack(alignment: .leading, spacing: 14) {
                    Text("SAVED SOURCE TEXT")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary);
                    Text(String(data: artifactData, encoding: .utf8) ?? String(localized: "This text cannot be previewed."))
                        .font(.title3)
                        .textSelection(.enabled);
                    Label("Exact print layout unavailable", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12));
            } else if errorMessage != nil {
                ContentUnavailableView("Saved File Unavailable", systemImage: "exclamationmark.triangle")
                    .frame(maxWidth: .infinity, minHeight: 200);
            } else {
                ProgressView("Loading preview…")
                    .frame(maxWidth: .infinity, minHeight: 200);
            }
        };
    }

    ///
    /// Job Detail View - Mobile Fact.
    ///
    /// Pairs a short metadata label with its original saved value.
    /// Longer device names wrap in the available card width.
    ///
    /// - Since: 1.0.0
    ///
    private func mobileFact(_ title: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary);
            Spacer(minLength: 0);
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing);
        };
    }
    #endif

    ///
    /// Job Detail View - Detail Navigation Title.
    ///
    /// Keeps the Mac window toolbar branded while the stage names the job.
    /// iOS retains its native per-record navigation title.
    ///
    /// - Since: 1.0.0
    ///
    private var detailNavigationTitle: String {
        #if os(macOS)
        return "Ivrato";
        #else
        return record.title;
        #endif
    }

    #if os(macOS)
    ///
    /// Job Detail View - Desktop Details.
    ///
    /// Groups source facts and saved-file actions in a Mac inspector.
    /// Export continues to share the stored file without re-rendering it.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopDetails: some View {
        MacDetailInspector(title: "Job details", subtitle: "Saved files and source information.") {
            MacDetailSection(title: "Information") {
                VStack(spacing: 12) {
                    desktopFact("Type", value: artifactTypeTitle);
                    Divider();
                    desktopFact("Device", value: record.deviceName);

                    if let scanCategory = record.scanCategory {
                        Divider();
                        desktopFact("Category", value: scanCategory);
                    }

                    Divider();
                    desktopFact("Completed", value: record.createdAt.formatted(date: .abbreviated, time: .shortened));

                    if let canvasWidthMillimeters = record.canvasWidthMillimeters,
                       let canvasHeightMillimeters = record.canvasHeightMillimeters {
                        Divider();
                        desktopFact(
                            "Design canvas",
                            value: String(localized: "\(canvasWidthMillimeters.formatted()) × \(canvasHeightMillimeters.formatted()) mm")
                        );
                    }

                    if let previewImage = previewImage {
                        Divider();
                        desktopFact("Saved image", value: String(localized: "\(previewImage.width) × \(previewImage.height) px"));
                    }

                    if record.isSimulated {
                        Divider();
                        desktopFact("Source", value: String(localized: "Simulation", comment: "Source of a Library item made with a sample device."));
                    }
                }
            }

            MacDetailSection(title: savedFileSectionTitle) {
                if let artifactURL = artifactURL {
                    ShareLink(item: artifactURL) {
                        Label(exportButtonTitle, systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large);
                }

                if record.kind == .scanning {
                    NavigationLink {
                        ScanReviewView(model: model, record: record);
                    } label: {
                        Label("Review and Edit Scan", systemImage: "crop.rotate")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large);
                } else {
                    Button {
                        Task {
                            await editCopy();
                        }
                    } label: {
                        Label("Edit Copy in Create", systemImage: "square.and.pencil")
                            .frame(maxWidth: .infinity);
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isUpdating || artifactData == nil);

                    Text(editCopyNote)
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }

                Text(record.kind == .scanning
                     ? "Editing creates a separate copy. The original remains available for export."
                     : "Export shares the saved file without changing its contents.")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }

            MacDetailSection(title: "Manage item") {
                Button {
                    renameTitle = record.title;
                    isRenamePresented = true;
                } label: {
                    Label("Rename", systemImage: "pencil")
                        .frame(maxWidth: .infinity);
                }
                .buttonStyle(.bordered)
                .disabled(isUpdating);

                Button(role: .destructive) {
                    isDeletePresented = true;
                } label: {
                    Label("Delete", systemImage: "trash")
                        .frame(maxWidth: .infinity);
                }
                .buttonStyle(.bordered)
                .disabled(isUpdating);
            }

            if let errorMessage = errorMessage {
                MacDetailSection(title: "File error") {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red);
                }
            }
        };
    }

    ///
    /// Job Detail View - Desktop Fact.
    ///
    /// Aligns short metadata labels and values in the inspector card.
    /// Long device names may wrap while preserving the full stored value.
    ///
    /// - Since: 1.0.0
    ///
    private func desktopFact(_ title: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary);
            Spacer(minLength: 0);
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing);
        };
    }

    ///
    /// Job Detail View - Desktop Preview.
    ///
    /// Mounts the preferred saved image or source text in the main Mac stage.
    /// The caption explains which scan version is being shown.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopPreview: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(previewHeading.uppercased())
                    .font(.caption.bold())
                    .foregroundStyle(.secondary);
                Text(record.title)
                    .font(.largeTitle.bold());
                HStack(spacing: 10) {
                    Text(record.deviceName);
                    if record.isSimulated {
                        Text("· Simulation");
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary);
            }

            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(nsColor: .controlBackgroundColor));

                if let previewImage = previewImage {
                    Image(decorative: previewImage, scale: 1, orientation: .up)
                        .resizable()
                        .scaledToFit()
                        .padding(30)
                        .accessibilityLabel(previewAccessibilityLabel)
                        .accessibilityIdentifier("ivrato.library.detail.preview");
                } else if record.kind == .scanning && artifactData != nil {
                    ContentUnavailableView("Preview Unavailable", systemImage: "photo");
                } else if let artifactData = artifactData {
                    VStack(alignment: .leading, spacing: 16) {
                        Label("Saved source text", systemImage: "text.alignleft")
                            .font(.subheadline.bold())
                            .foregroundStyle(.secondary);
                        Text(String(data: artifactData, encoding: .utf8) ?? String(localized: "This text cannot be previewed."))
                            .font(.title3)
                            .textSelection(.enabled);
                        Spacer(minLength: 0);
                        Label("Exact print layout unavailable", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary);
                    }
                    .padding(26)
                    .frame(maxWidth: 510, maxHeight: 330, alignment: .topLeading)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(.quaternary);
                    };
                } else if errorMessage != nil {
                    ContentUnavailableView("Saved File Unavailable", systemImage: "exclamationmark.triangle");
                } else {
                    ProgressView("Loading preview…");
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(.quaternary);
            };

            Label(previewFootnote, systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading);
    }
    #endif

    ///
    /// Job Detail View - Preview Heading.
    ///
    /// Distinguishes scans, raster prints, and unsized text on the Mac stage.
    /// The heading never implies a text artifact has a print layout.
    ///
    /// - Since: 1.0.0
    ///
    private var previewHeading: String {
        if record.kind == .scanning {
            switch record.scanSaveOption ?? .original {
                case .original: do {
                    return String(localized: "Original scan");
                }

                case .cropped, .both: do {
                    return String(localized: "Cropped scan");
                }
            }
        }

        if record.artifactFilename.lowercased().hasSuffix(".txt") {
            return String(localized: "Saved text");
        }

        return String(localized: "Saved print image");
    }

    ///
    /// Job Detail View - Preview Footnote.
    ///
    /// Explains which bytes are preserved and the preview's physical limit.
    /// Exact printer output requires device-specific validation later.
    ///
    /// - Since: 1.0.0
    ///
    private var previewFootnote: String {
        if record.kind == .scanning {
            switch record.scanSaveOption ?? .original {
                case .original: do {
                    return String(localized: "The complete, unedited scan is preserved for export.");
                }

                case .cropped: do {
                    return String(localized: "Only the reviewed cropped scan was kept.");
                }

                case .both: do {
                    return String(localized: "The reviewed crop is shown here. The complete original is preserved for export and future edits.");
                }
            }
        }

        if record.artifactFilename.lowercased().hasSuffix(".txt") {
            return String(localized: "The submitted text is preserved for export. No exact layout was saved.");
        }

        if record.isSimulated {
            return String(localized: "The saved print image is the exact file submitted to the demo printer.");
        }

        return String(
            localized: "The saved print image is the exact file submitted to \(record.deviceName). Physical placement may still vary from the preview.",
            comment: "The placeholder is the printer name."
        );
    }

    ///
    /// Job Detail View - Edit Copy Note.
    ///
    /// Explains whether Create can recover design layers or only the saved
    /// file, so an older printed image is never presented as editable text.
    ///
    /// - Since: 1.0.0
    ///
    private var editCopyNote: String {
        if record.sourceProject != nil {
            return String(localized: "Creates a new editable design from the saved text, image, and canvas. The completed print stays unchanged.");
        }

        if record.artifactFilename.lowercased().hasSuffix(".txt") {
            return String(localized: "Creates a new design with this text. The original print had no saved layout, so choose a printer's print area before printing.");
        }

        return String(localized: "Creates a new design from the flattened print image. The original layers cannot be recovered.");
    }

    ///
    /// Job Detail View - Artifact Type Title.
    ///
    /// Describes the saved content without inferring a printer's media size.
    /// Older records with no category remain recognizable by file type.
    ///
    /// - Since: 1.0.0
    ///
    private var artifactTypeTitle: String {
        if record.kind == .scanning {
            switch record.scanSaveOption ?? .original {
                case .original: do {
                    return String(localized: "Original scan");
                }

                case .cropped: do {
                    return String(localized: "Cropped scan");
                }

                case .both: do {
                    return String(localized: "Original + cropped scan");
                }
            }
        }

        if record.artifactFilename.lowercased().hasSuffix(".txt") {
            return String(localized: "Text-only print");
        }

        switch record.designCategory {
            case .label: do {
                return String(localized: "Label design");
            }

            case .image: do {
                return String(localized: "Image print");
            }

            case .custom: do {
                return String(localized: "Custom print");
            }

            case nil: do {
                return String(localized: "Image print");
            }
        }
    }

    ///
    /// Job Detail View - Saved File Section Title.
    ///
    /// Avoids describing a cropped-only Library artifact as an original.
    ///
    /// - Since: 1.0.0
    ///
    private var savedFileSectionTitle: LocalizedStringKey {
        if record.kind == .scanning {
            switch record.scanSaveOption ?? .original {
                case .original: do {
                    return "Original file";
                }

                case .cropped: do {
                    return "Cropped file";
                }

                case .both: do {
                    return "Saved files";
                }
            }
        }

        return "Original file";
    }

    ///
    /// Job Detail View - Preview Accessibility Label.
    ///
    /// Names the visible scan variant without implying the preserved original
    /// is on screen when Library is showing its reviewed crop.
    ///
    /// - Since: 1.0.0
    ///
    private var previewAccessibilityLabel: String {
        guard record.kind == .scanning else {
            return String(localized: "Saved image");
        }

        return (record.scanSaveOption ?? .original) == .original
            ? String(localized: "Saved original scan")
            : String(localized: "Saved cropped scan");
    }

    ///
    /// Job Detail View - Export Button Title.
    ///
    /// Names the actual stored scan variant that ShareLink exports.
    ///
    /// - Since: 1.0.0
    ///
    private var exportButtonTitle: String {
        if record.kind == .scanning && record.scanSaveOption == .cropped {
            return String(localized: "Export Cropped Scan");
        }

        return String(localized: "Export Original");
    }

    ///
    /// Job Detail View - Preview Image.
    ///
    /// Decodes a saved scan when the Library detail appears.
    /// The original bytes remain untouched for export.
    ///
    /// - Since: 1.0.0
    ///
    private var previewImage: CGImage? {
        guard let artifactData = artifactData else {
            return nil;
        }

        guard let source = CGImageSourceCreateWithData(artifactData as CFData, nil) else {
            return nil;
        }

        return CGImageSourceCreateImageAtIndex(source, 0, nil);
    }

    ///
    /// Job Detail View - Rename Item.
    ///
    /// Saves the new title and updates this detail immediately after the
    /// gallery refreshes; storage errors remain visible on the page.
    ///
    /// - Since: 1.0.0
    ///
    private func renameItem() async {
        isUpdating = true;
        errorMessage = nil;
        defer {
            isUpdating = false;
        }

        do {
            record = try await model.renameLibraryItem(record, to: renameTitle);
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Job Detail View - Delete Item.
    ///
    /// Removes the confirmed item and returns to the Library gallery.
    /// A failed deletion keeps the detail open with the error visible.
    ///
    /// - Since: 1.0.0
    ///
    private func deleteItem() async {
        isUpdating = true;
        errorMessage = nil;
        defer {
            isUpdating = false;
        }

        do {
            try await model.deleteLibraryItem(record);
            dismiss();
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Job Detail View - Edit Copy.
    ///
    /// Makes a separate Create project from a completed print and opens it.
    /// The original job and its exact submitted artifact stay untouched.
    ///
    /// - Since: 1.0.0
    ///
    private func editCopy() async {
        isUpdating = true;
        errorMessage = nil;
        defer {
            isUpdating = false;
        }

        do {
            editableCopy = try await model.createEditableCopy(of: record);
            isEditorPresented = true;
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
}
