import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Job Library Filter.
///
/// Groups completed jobs by workflow without tying the library to a brand.
/// Both Apple layouts use the same filter choices and matching rules.
///
/// - Since: 1.0.0
///
internal enum JobLibraryFilter: String, CaseIterable, Identifiable {
    ///
    /// Job Library Filter - All.
    ///
    /// Shows every saved print and scan in completion order.
    /// This is the default when the library opens.
    ///
    /// - Since: 1.0.0
    ///
    case all = "All";

    ///
    /// Job Library Filter - Prints.
    ///
    /// Shows jobs produced by printer devices.
    /// Image and text prints stay in the same gallery.
    ///
    /// - Since: 1.0.0
    ///
    case prints = "Prints";

    ///
    /// Job Library Filter - Scans.
    ///
    /// Shows jobs acquired from scanner devices.
    /// New scanner adapters can use this category unchanged.
    ///
    /// - Since: 1.0.0
    ///
    case scans = "Scans";

    ///
    /// Job Library Filter - ID.
    ///
    /// Uses the case value to keep picker selection stable.
    /// SwiftUI reads it when rendering the filter control.
    ///
    /// - Since: 1.0.0
    ///
    internal var id: Self { self }

    ///
    /// Job Library Filter - Symbol.
    ///
    /// Gives each filter a familiar image for the compact native button bar.
    /// The same choices stay available on iOS and macOS.
    ///
    /// - Since: 1.0.0
    ///
    internal var symbol: String {
        switch self {
            case .all: do {
                return "square.grid.2x2";
            }

            case .prints: do {
                return "printer";
            }

            case .scans: do {
                return "scanner";
            }
        }
    }

    ///
    /// Job Library Filter - Title.
    ///
    /// Names the filter in the user's language for buttons, empty states, and
    /// VoiceOver. The raw value remains the case's stable, untranslated identity.
    ///
    /// - Since: 1.0.0
    ///
    internal var title: String {
        switch self {
            case .all: do {
                return String(localized: "All", comment: "Library filter that shows every saved item.");
            }

            case .prints: do {
                return String(localized: "Prints", comment: "Library filter that shows saved prints.");
            }

            case .scans: do {
                return String(localized: "Scans", comment: "Library filter that shows saved scans.");
            }
        }
    }

    ///
    /// Job Library Filter - Help Text.
    ///
    /// Describes the filter button's action in its pointer tooltip. Each case
    /// keeps a full sentence so translations never depend on lowercasing.
    ///
    /// - Since: 1.0.0
    ///
    internal var helpText: LocalizedStringKey {
        switch self {
            case .all: do {
                return "Show all in Library";
            }

            case .prints: do {
                return "Show prints in Library";
            }

            case .scans: do {
                return "Show scans in Library";
            }
        }
    }

    ///
    /// Job Library Filter - Empty Title.
    ///
    /// Titles the empty gallery when nothing matches the filter. Each case keeps
    /// a full sentence so translations never splice in the filter's name.
    ///
    /// - Since: 1.0.0
    ///
    internal var emptyTitle: LocalizedStringKey {
        switch self {
            case .all: do {
                return "Library Is Empty";
            }

            case .prints: do {
                return "No Prints Yet";
            }

            case .scans: do {
                return "No Scans Yet";
            }
        }
    }

    ///
    /// Job Library Filter - Matches.
    ///
    /// Tests the saved workflow rather than a device's display name.
    /// This keeps future devices in the correct gallery category.
    ///
    /// - Parameter record: Record.
    /// - Returns: Whether the record belongs in this category.
    ///
    /// - Since: 1.0.0
    ///
    internal func matches(_ record: JobRecord) -> Bool {
        switch self {
            case .all: do {
                return true;
            }

            case .prints: do {
                return record.kind == .printing;
            }

            case .scans: do {
                return record.kind == .scanning;
            }
        }
    }
}

///
/// Job Gallery Preview.
///
/// Stores a small decoded thumbnail or the source of an unsized text job.
/// Saved source files remain untouched while Library chooses their preferred
/// presentation.
///
/// - Since: 1.0.0
///
private enum JobGalleryPreview {
    ///
    /// Job Gallery Preview - Loading.
    ///
    /// Keeps a card's preview area steady while its artifact loads.
    /// The gallery can display metadata immediately.
    ///
    /// - Since: 1.0.0
    ///
    case loading;

    ///
    /// Job Gallery Preview - Image.
    ///
    /// Holds a bounded image thumbnail for a print or scan.
    /// Full resolution bytes are reserved for the detail page.
    ///
    /// - Since: 1.0.0
    ///
    case image(CGImage);

    ///
    /// Job Gallery Preview - Text.
    ///
    /// Shows source text with an explicit missing-layout notice.
    /// The gallery does not present it as a printed label.
    ///
    /// - Since: 1.0.0
    ///
    case text(String);

    ///
    /// Job Gallery Preview - Unavailable.
    ///
    /// Gives damaged or unreadable artifacts a visible fallback.
    /// Their job metadata and detail navigation remain available.
    ///
    /// - Since: 1.0.0
    ///
    case unavailable;
}

///
/// Job Gallery Card View.
///
/// Previews completed work in a reusable image-first card.
/// The Mac and iOS libraries place these cards in their own grids.
///
/// - Since: 1.0.0
///
internal struct JobGalleryCardView: View {
    @ObservedObject internal var model: AppModel;
    internal let record: JobRecord;
    @State private var preview: JobGalleryPreview = .loading;

    ///
    /// Job Gallery Card View - Body.
    ///
    /// Gives saved artwork a clean gallery mount and compact caption.
    /// Preview loading starts only when a card enters the visible grid.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            previewArea;

            #if os(iOS)
            VStack(alignment: .leading, spacing: 5) {
                Text(artifactTypeTitle.uppercased())
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                    .lineLimit(1);

                Text(record.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1);

                Text(record.deviceName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1);
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, alignment: .leading);
            #else
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Label(
                        artifactTypeTitle,
                        systemImage: record.kind == .scanning ? "scanner" : "printer"
                    )
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1);

                    Spacer(minLength: 4);

                    Text(record.createdAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .fixedSize();
                }

                Text(record.title)
                    .font(.headline)
                    .lineLimit(1);

                HStack(spacing: 8) {
                    Text(record.deviceName)
                        .lineLimit(1);

                    Spacer(minLength: 4);

                    if let canvasWidthMillimeters = record.canvasWidthMillimeters,
                       let canvasHeightMillimeters = record.canvasHeightMillimeters {
                        Text("\(canvasWidthMillimeters.formatted()) × \(canvasHeightMillimeters.formatted()) mm")
                            .monospacedDigit()
                            .fixedSize();
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary);
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, alignment: .leading);
            #endif
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.045), radius: 8, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .task(id: record.id) {
            await loadPreview();
        };
    }

    ///
    /// Job Gallery Card View - Preview Area.
    ///
    /// Fits complete image bounds within a simple gallery mount.
    /// Text source is a separate visual type with a clear layout warning.
    ///
    /// - Since: 1.0.0
    ///
    private var previewArea: some View {
        ZStack {
            switch preview {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12));

                case .image(let previewImage):
                    GeometryReader { geometry in
                        let availableWidth = max(1, geometry.size.width - 32);
                        let availableHeight = max(1, geometry.size.height - 28);
                        let imageScale = min(
                            availableWidth / CGFloat(previewImage.width),
                            availableHeight / CGFloat(previewImage.height)
                        );

                        Image(decorative: previewImage, scale: 1, orientation: .up)
                            .resizable()
                            .frame(
                                width: CGFloat(previewImage.width) * imageScale,
                                height: CGFloat(previewImage.height) * imageScale
                            )
                            .overlay {
                                Rectangle()
                                    .strokeBorder(Color.black.opacity(0.12));
                            }
                            .shadow(color: .black.opacity(0.11), radius: 5, y: 3)
                            .frame(width: geometry.size.width, height: geometry.size.height);
                    }
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12));

                case .text(let sourceText):
                    VStack(alignment: .leading, spacing: 10) {
                        Label("SOURCE TEXT", systemImage: "text.alignleft")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary);

                        Text(sourceText.isEmpty ? String(localized: "Empty text", comment: "Shown for a saved text print with no text.") : sourceText)
                            .font(.system(size: 18, weight: .medium, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading);

                        Spacer(minLength: 0);

                        Label("No saved print layout", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary);
                    }
                    .padding(17)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 12));

                case .unavailable:
                    ContentUnavailableView("Preview Unavailable", systemImage: "doc.questionmark")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12));
            }
        }
        .frame(height: previewHeight)
        .overlay(alignment: .topLeading) {
            if let scanCategory = record.scanCategory {
                Label(scanCategory, systemImage: "folder.fill")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .foregroundStyle(.primary)
                    .background(.regularMaterial, in: Capsule())
                    .padding(10);
            }
        };
    }

    ///
    /// Job Gallery Card View - Preview Height.
    ///
    /// Fits two image cards in an iPhone row without making them too tall.
    /// Mac retains its roomier artwork mount.
    ///
    /// - Since: 1.0.0
    ///
    private var previewHeight: CGFloat {
        #if os(iOS)
        return 148;
        #else
        return 174;
        #endif
    }

    ///
    /// Job Gallery Card View - Artifact Type Title.
    ///
    /// Names the saved output from explicit metadata when it exists.
    /// Older image prints remain identifiable without guessed categories.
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
                    return String(localized: "Original + crop", comment: "Short card label for a scan saved as both the original and a cropped copy.");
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
    /// Job Gallery Card View - Load Preview.
    ///
    /// Reads the Library-facing artifact and decodes images at thumbnail size.
    /// A scan that keeps both files presents its reviewed crop by default.
    ///
    /// - Since: 1.0.0
    ///
    private func loadPreview() async {
        do {
            let artifactData = try await model.libraryPreviewData(for: record);

            if record.artifactFilename.lowercased().hasSuffix(".txt") {
                guard let sourceText = String(data: artifactData, encoding: .utf8) else {
                    preview = .unavailable;
                    return;
                }

                preview = .text(sourceText);
                return;
            }

            let previewImage = await Task.detached(priority: .utility) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 500,
                ];

                guard let source = CGImageSourceCreateWithData(artifactData as CFData, nil) else {
                    return nil as CGImage?;
                }

                return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary);
            }.value;

            if let previewImage = previewImage {
                preview = .image(previewImage);
            } else {
                preview = .unavailable;
            }
        } catch {
            preview = .unavailable;
        }
    }
}
