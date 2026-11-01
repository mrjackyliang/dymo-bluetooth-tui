import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Scan Review View.
///
/// Reviews an acquired image on a large canvas with direct crop manipulation,
/// compact tone controls, and an always-visible completion bar.
///
/// - Since: 1.0.0
///
internal struct ScanReviewView: View {
    private enum EditorTool: String, CaseIterable, Identifiable {
        case crop;
        case adjust;

        internal var id: String {
            return rawValue;
        }

        internal var title: String {
            switch self {
                case .crop: do {
                    return String(localized: "Crop", comment: "Scan editing tool.");
                }

                case .adjust: do {
                    return String(localized: "Adjust", comment: "Scan editing tool for brightness, contrast, and rotation.");
                }
            }
        }

        internal var symbol: String {
            switch self {
                case .crop: do {
                    return "crop";
                }

                case .adjust: do {
                    return "slider.horizontal.3";
                }
            }
        }
    }

    @ObservedObject internal var model: AppModel;
    internal let record: JobRecord?;
    internal let pendingScan: PendingScan?;
    internal let sequenceNumber: Int?;
    @State private var originalData: Data?;
    @State private var sourcePreviewData: Data?;
    @State private var previewData: Data?;
    @State private var settings = ScanEditSettings();
    @State private var savedSettings: ScanEditSettings?;
    @State private var editedURL: URL?;
    @State private var selectedTool: EditorTool = .crop;
    @State private var isShowingOriginal: Bool = false;
    @State private var isDetecting: Bool = false;
    @State private var isSaving: Bool = false;
    @State private var statusMessage: String?;
    @State private var errorMessage: String?;

    ///
    /// Scan Review View - Saved Record Constructor.
    ///
    /// Reopens a Library scan for non-destructive adjustment and export.
    ///
    /// - Since: 1.0.0
    ///
    internal init(model: AppModel, record: JobRecord) {
        self.model = model;
        self.record = record;
        self.pendingScan = nil;
        self.sequenceNumber = nil;
    }

    ///
    /// Scan Review View - Pending Scan Constructor.
    ///
    /// Reviews a new acquisition before any Library files are created.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        model: AppModel,
        pendingScan: PendingScan,
        sequenceNumber: Int? = nil
    ) {
        self.model = model;
        self.record = nil;
        self.pendingScan = pendingScan;
        self.sequenceNumber = sequenceNumber;
    }

    ///
    /// Scan Review View - Body.
    ///
    /// Uses a desktop editing workspace on Mac and a touch-oriented stacked
    /// editor on iPhone and iPad while preserving the same edit model.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            macEditor;
            #else
            mobileEditor;
            #endif
        }
        .navigationTitle(reviewTitle)
        .task {
            await load();
        }
        .task(id: settings) {
            try? await Task.sleep(nanoseconds: 120_000_000);

            guard !Task.isCancelled else {
                return;
            }

            await refreshPreview();
        };
    }

    ///
    /// Scan Review View - Review Title.
    ///
    /// Automatic sessions number each acquisition so the user can follow a
    /// stack of photos without losing their place.
    ///
    /// - Since: 1.0.0
    ///
    private var reviewTitle: String {
        guard pendingScan != nil else {
            return String(localized: "Edit Scan");
        }

        guard let sequenceNumber else {
            return String(localized: "Review Scan");
        }

        return String(
            localized: "Review Scan \(sequenceNumber)",
            comment: "Title while scanning automatically. The placeholder is the scan's number in this session."
        );
    }

    #if os(macOS)
    ///
    /// Scan Review View - Mac Editor.
    ///
    /// Gives the photo a stable canvas, places editing controls in one narrow
    /// inspector, and keeps completion actions visible below both regions.
    ///
    /// - Since: 1.0.0
    ///
    private var macEditor: some View {
        VStack(spacing: 0) {
            macToolBar;

            Divider();

            HStack(spacing: 0) {
                editorCanvas;

                Divider();

                macInspector;
            }

            Divider();

            actionBar;
        }
        .frame(minWidth: 980, idealWidth: 1120, minHeight: 700, idealHeight: 780)
        .background(Color(nsColor: .windowBackgroundColor));
    }

    ///
    /// Scan Review View - Mac Tool Bar.
    ///
    /// Keeps tool selection and frequent image actions close to the canvas.
    ///
    /// - Since: 1.0.0
    ///
    private var macToolBar: some View {
        HStack(spacing: 12) {
            Picker("Editing tool", selection: $selectedTool) {
                ForEach(EditorTool.allCases) { tool in
                    Label(tool.title, systemImage: tool.symbol)
                        .tag(tool);
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 230)
            .accessibilityIdentifier("ivrato.scan-review.tool");

            Spacer();

            Button {
                isShowingOriginal.toggle();
            } label: {
                Label(
                    isShowingOriginal ? "Show Edited" : "Compare Original",
                    systemImage: "circle.lefthalf.filled"
                );
            }
            .buttonStyle(.bordered)
            .disabled(selectedTool == .crop || sourcePreviewImage == nil);

            Button {
                rotateClockwise();
            } label: {
                Label("Rotate", systemImage: "rotate.right");
            }
            .buttonStyle(.bordered);

            Button {
                resetAllEdits();
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise");
            }
            .buttonStyle(.bordered)
            .disabled(!hasEdits);
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar);
    }

    ///
    /// Scan Review View - Mac Inspector.
    ///
    /// Shows only controls for the selected editing tool plus the global file
    /// retention choice for a newly acquired scan.
    ///
    /// - Since: 1.0.0
    ///
    private var macInspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                activeToolControls;

                if pendingScan != nil {
                    Divider();
                    retentionControls;
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22);
        }
        .frame(width: 320)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor));
    }
    #else
    ///
    /// Scan Review View - Mobile Editor.
    ///
    /// Stacks the canvas and active tool controls for touch while pinning the
    /// final actions above the safe area.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileEditor: some View {
        VStack(spacing: 0) {
            Picker("Editing tool", selection: $selectedTool) {
                ForEach(EditorTool.allCases) { tool in
                    Label(tool.title, systemImage: tool.symbol)
                        .tag(tool);
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ivrato.scan-review.tool")
            .padding(.horizontal)
            .padding(.vertical, 12);

            editorCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity);

            Divider();

            ScrollView {
                VStack(spacing: 14) {
                    editorCard {
                        activeToolControls;
                    };

                    if pendingScan != nil {
                        editorCard {
                            retentionControls;
                        };
                    }
                }
                .padding();
            }
            .frame(minHeight: 180, idealHeight: 240, maxHeight: 300)
            .accessibilityIdentifier("ivrato.scan-review.controls");

            Divider();

            actionBar;
        }
        .background(Color(uiColor: .systemGroupedBackground));
    }

    ///
    /// Scan Review View - Editor Card.
    ///
    /// Gives mobile controls a clear grouping below the visual canvas.
    ///
    /// - Since: 1.0.0
    ///
    private func editorCard<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        return content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous));
    }
    #endif

    ///
    /// Scan Review View - Editor Canvas.
    ///
    /// Displays direct crop handles in Crop mode and the rendered result in
    /// Adjust mode. Compare Original temporarily replaces the rendered result.
    ///
    /// - Since: 1.0.0
    ///
    private var editorCanvas: some View {
        ZStack {
            Color(red: 0.075, green: 0.08, blue: 0.09);

            if selectedTool == .crop,
               let sourcePreviewImage {
                ScanCropCanvas(
                    image: sourcePreviewImage,
                    crop: perspectiveCropBinding
                )
                .padding(30);
            } else if let image = isShowingOriginal
                ? sourcePreviewImage
                : previewImage {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .padding(44)
                    .shadow(color: .black.opacity(0.48), radius: 18, y: 8)
                    .accessibilityLabel(
                        isShowingOriginal
                            ? "Original scan preview"
                            : "Edited scan preview"
                    );
            } else {
                ProgressView("Preparing preview…")
                    .controlSize(.large)
                    .tint(.white)
                    .foregroundStyle(.white);
            }

            VStack {
                HStack {
                    if selectedTool == .adjust,
                       isShowingOriginal {
                        canvasBadge(String(localized: "Original", comment: "The unedited scan, as opposed to a cropped copy."), symbol: "photo");
                    }

                    Spacer();
                }

                Spacer();

                HStack {
                    Spacer();

                    if selectedTool == .adjust {
                        canvasBadge(previewFootnote, symbol: "checkmark.circle");
                    }
                }
            }
            .padding(16)
            .allowsHitTesting(false);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("ivrato.scan-review.canvas");
    }

    ///
    /// Scan Review View - Canvas Badge.
    ///
    /// Places short contextual guidance on the editing surface without taking
    /// space away from the photo.
    ///
    /// - Since: 1.0.0
    ///
    private func canvasBadge(_ title: String, symbol: String) -> some View {
        return Label(title, systemImage: symbol)
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.black.opacity(0.62), in: Capsule());
    }

    ///
    /// Scan Review View - Active Tool Controls.
    ///
    /// Replaces the former long form with one focused control group.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var activeToolControls: some View {
        switch selectedTool {
            case .crop: do {
                cropControls;
            }

            case .adjust: do {
                adjustmentControls;
            }
        }
    }

    ///
    /// Scan Review View - Crop Controls.
    ///
    /// Makes automatic detection a single action and leaves fine adjustment to
    /// the handles drawn directly over the source image.
    ///
    /// - Since: 1.0.0
    ///
    private var cropControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            inspectorHeading(
                "Crop",
                subtitle: "Match all four photo corners. Ivrato straightens skew when it saves.",
                symbol: "crop"
            );

            Button {
                Task {
                    await detectCrop();
                }
            } label: {
                HStack {
                    if isDetecting {
                        ProgressView()
                            .controlSize(.small);
                    } else {
                        Image(systemName: "viewfinder");
                    }

                    Text(isDetecting ? "Finding Photo…" : "Detect Photo Edges");
                    Spacer();
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(originalData == nil || isDetecting)
            .accessibilityIdentifier("ivrato.scan-review.detect-edges");

            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(cropSummary)
                        .font(.subheadline.weight(.semibold));
                    Text("Zoom and pan only change your view. The four corner positions define the saved crop.")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }
            } icon: {
                Image(systemName: "viewfinder");
            }

            Button("Reset Crop") {
                settings.crop = ScanCropInsets();
                settings.perspectiveCrop = nil;
                statusMessage = nil;
            }
            .disabled(!hasCrop);
        }
    }

    ///
    /// Scan Review View - Adjustment Controls.
    ///
    /// Offers the small tone set needed for scanned photos while rendering each
    /// change on the main canvas.
    ///
    /// - Since: 1.0.0
    ///
    private var adjustmentControls: some View {
        VStack(alignment: .leading, spacing: 20) {
            inspectorHeading(
                "Adjust",
                subtitle: "Make simple corrections while keeping the acquired scan unchanged.",
                symbol: "slider.horizontal.3"
            );

            adjustmentSlider(
                "Brightness",
                value: $settings.brightness,
                range: -0.3...0.3,
                neutralValue: 0,
                symbol: "sun.max"
            );

            adjustmentSlider(
                "Contrast",
                value: $settings.contrast,
                range: 0.5...1.5,
                neutralValue: 1,
                symbol: "circle.lefthalf.filled"
            );

            HStack {
                Button {
                    rotateClockwise();
                } label: {
                    Label("Rotate 90°", systemImage: "rotate.right");
                }

                Spacer();

                Button("Reset Adjustments") {
                    settings.clockwiseQuarterTurns = 0;
                    settings.brightness = 0;
                    settings.contrast = 1;
                    isShowingOriginal = false;
                    statusMessage = nil;
                }
                .disabled(!hasAdjustments);
            }
        }
    }

    ///
    /// Scan Review View - Inspector Heading.
    ///
    /// Gives each mode one title and one short instruction.
    ///
    /// - Since: 1.0.0
    ///
    private func inspectorHeading(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        symbol: String
    ) -> some View {
        return VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: symbol)
                .font(.title3.bold());
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true);
        };
    }

    ///
    /// Scan Review View - Adjustment Slider.
    ///
    /// Shows the current amount beside a full-width native slider.
    ///
    /// - Since: 1.0.0
    ///
    private func adjustmentSlider(
        _ title: LocalizedStringKey,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        neutralValue: Double,
        symbol: String
    ) -> some View {
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(title, systemImage: symbol)
                    .font(.subheadline.weight(.medium));
                Spacer();
                Text(adjustmentValue(value.wrappedValue, neutralValue: neutralValue))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary);
            }

            Slider(value: value, in: range)
                .accessibilityLabel(title);
        };
    }

    ///
    /// Scan Review View - Retention Controls.
    ///
    /// Keeps Ivrato's scanner-wide Original, Cropped, or Both preference clear
    /// without competing with the editing tools.
    ///
    /// - Since: 1.0.0
    ///
    private var retentionControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            inspectorHeading(
                "Keep in Library",
                subtitle: "Choose which files this scan saves.",
                symbol: "square.stack.3d.up"
            );

            Picker("Files", selection: $model.scanSaveOption) {
                Text("Original")
                    .tag(ScanSaveOption.original)
                    .accessibilityIdentifier("ivrato.scan-review.option.original");
                Text("Cropped")
                    .tag(ScanSaveOption.cropped)
                    .accessibilityIdentifier("ivrato.scan-review.option.cropped");
                Text("Both")
                    .tag(ScanSaveOption.both)
                    .accessibilityIdentifier("ivrato.scan-review.option.both");
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("ivrato.scan-review.save-option")
            .accessibilityValue(model.scanSaveOption.rawValue);

            Text(scanSaveDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true);

            Label("Used as the default for every scanner", systemImage: "gearshape")
                .font(.caption)
                .foregroundStyle(.tertiary);
        }
    }

    ///
    /// Scan Review View - Action Bar.
    ///
    /// Keeps status, discard, save, and export actions visible regardless of
    /// inspector scroll position.
    ///
    /// - Since: 1.0.0
    ///
    private var actionBar: some View {
        Group {
            #if os(macOS)
            HStack(spacing: 12) {
                messageView;

                Spacer(minLength: 20);

                completionActions;
            }
            #else
            VStack(alignment: .leading, spacing: 10) {
                messageView;

                HStack(spacing: 12) {
                    Spacer();
                    completionActions;
                }
            }
            #endif
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .background(.bar);
    }

    ///
    /// Scan Review View - Completion Actions.
    ///
    /// Reuses the same save and discard behavior in platform-specific action
    /// bar layouts.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var completionActions: some View {
        if let pendingScan {
            Button(role: .destructive) {
                model.discardPendingScan(pendingScan);
            } label: {
                Text("Discard Scan");
            }
            .disabled(isSaving)
            .accessibilityIdentifier("ivrato.scan-review.discard");

            Button {
                Task {
                    await savePendingScan(pendingScan);
                }
            } label: {
                if isSaving {
                    ProgressView()
                        .controlSize(.small);
                } else {
                    Label("Save Scan", systemImage: "checkmark");
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(
                originalData == nil
                    || isSaving
                    || (model.scanSaveOption != .original && !hasCrop)
            )
            .accessibilityIdentifier("ivrato.scan-review.save");
        } else {
            if let editedURL,
               savedSettings == settings {
                ShareLink(item: editedURL) {
                    Label("Export", systemImage: "square.and.arrow.up");
                };
            }

            Button {
                Task {
                    await saveEditedCopy();
                }
            } label: {
                if isSaving {
                    ProgressView()
                        .controlSize(.small);
                } else {
                    Label("Save Edited Copy", systemImage: "checkmark");
                }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(originalData == nil || isSaving);
        }
    }

    ///
    /// Scan Review View - Message View.
    ///
    /// Presents one compact piece of feedback instead of adding tall status
    /// rows to the inspector.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var messageView: some View {
        if let errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.red)
                .lineLimit(2);
        } else if isSaving {
            Label("Saving full-resolution image…", systemImage: "arrow.down.circle")
                .font(.caption)
                .foregroundStyle(.secondary);
        } else if let statusMessage {
            Label(
                statusMessage,
                systemImage: statusMessage == noBorderMessage
                    ? "info.circle.fill"
                    : "checkmark.circle.fill"
            )
                .font(.caption)
                .foregroundStyle(
                    statusMessage == noBorderMessage
                        ? Color.secondary
                        : Color.green
                )
                .lineLimit(2);
        } else if pendingScan != nil
                    && model.scanSaveOption != .original
                    && !hasCrop {
            Label("Detect or frame the photo before saving a cropped copy.", systemImage: "viewfinder")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2);
        } else {
            Text(previewFootnote)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2);
        }
    }

    ///
    /// Scan Review View - Preview Image.
    ///
    /// Decodes the current rendered crop and adjustments.
    ///
    /// - Since: 1.0.0
    ///
    private var previewImage: CGImage? {
        return image(from: previewData);
    }

    ///
    /// Scan Review View - Source Preview Image.
    ///
    /// Decodes a bounded, unedited copy for direct crop manipulation and
    /// before-and-after comparison.
    ///
    /// - Since: 1.0.0
    ///
    private var sourcePreviewImage: CGImage? {
        return image(from: sourcePreviewData);
    }

    ///
    /// Scan Review View - Decode Image.
    ///
    /// - Parameter data: Encoded preview data.
    /// - Returns: A decoded image when the preview is ready.
    ///
    /// - Since: 1.0.0
    ///
    private func image(from data: Data?) -> CGImage? {
        guard let data,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil;
        }

        return CGImageSourceCreateImageAtIndex(source, 0, nil);
    }

    ///
    /// Scan Review View - Has Crop.
    ///
    /// Prevents a cropped-only choice from silently saving the full canvas.
    ///
    /// - Since: 1.0.0
    ///
    private var hasCrop: Bool {
        if let perspectiveCrop = settings.perspectiveCrop {
            return !perspectiveCrop.isFullImage;
        }

        let crop = settings.crop;
        return crop.left + crop.right + crop.top + crop.bottom > 0.0001;
    }

    ///
    /// Scan Review View - Has Adjustments.
    ///
    /// - Since: 1.0.0
    ///
    private var hasAdjustments: Bool {
        return settings.clockwiseQuarterTurns != 0
            || abs(settings.brightness) > 0.0001
            || abs(settings.contrast - 1) > 0.0001;
    }

    ///
    /// Scan Review View - Has Edits.
    ///
    /// - Since: 1.0.0
    ///
    private var hasEdits: Bool {
        return hasCrop || hasAdjustments;
    }

    ///
    /// Scan Review View - Crop Summary.
    ///
    /// Keeps exact values available as secondary feedback while direct handles
    /// remain the primary editing control.
    ///
    /// - Since: 1.0.0
    ///
    private var cropSummary: String {
        guard hasCrop else {
            return String(localized: "Full image selected");
        }

        if settings.perspectiveCrop != nil {
            return String(localized: "Four-corner perspective crop");
        }

        return String(localized: "Rectangular crop from an earlier edit");
    }

    ///
    /// Scan Review View - No Border Message.
    ///
    /// Keeps the missing-border status in one place, so its icon and color can
    /// recognize the message in every language rather than by English prefix.
    ///
    /// - Since: 1.0.0
    ///
    private var noBorderMessage: String {
        return String(localized: "No clear border was found. Frame the photo with the crop handles.");
    }

    ///
    /// Scan Review View - Perspective Crop Binding.
    ///
    /// Presents legacy inset crops as four corners and maintains bounding
    /// insets as a compatibility fallback whenever a corner changes.
    ///
    /// - Since: 1.0.0
    ///
    private var perspectiveCropBinding: Binding<ScanCropQuadrilateral> {
        return Binding(
            get: {
                return settings.perspectiveCrop
                    ?? ScanCropQuadrilateral(insets: settings.crop);
            },
            set: { crop in
                settings.perspectiveCrop = crop;
                settings.crop = crop.boundingInsets;
            }
        );
    }

    ///
    /// Scan Review View - Preview Footnote.
    ///
    /// - Since: 1.0.0
    ///
    private var previewFootnote: String {
        if pendingScan != nil {
            return String(localized: "Review the crop and choose which files Ivrato keeps.");
        }

        switch record?.scanSaveOption ?? .original {
            case .original: do {
                return String(localized: "The acquired original remains unchanged.");
            }

            case .cropped: do {
                return String(localized: "Editing a non-destructive copy of the cropped scan.");
            }

            case .both: do {
                return String(localized: "The original remains available beside this edited copy.");
            }
        }
    }

    ///
    /// Scan Review View - Scan Save Description.
    ///
    /// - Since: 1.0.0
    ///
    private var scanSaveDescription: String {
        switch model.scanSaveOption {
            case .original: do {
                return String(localized: "Keep the complete scanner output without these edits.");
            }

            case .cropped: do {
                return String(localized: "Keep only the reviewed crop and discard the full scanner output.");
            }

            case .both: do {
                return String(localized: "Keep the complete scanner output and the reviewed crop.");
            }
        }
    }

    ///
    /// Scan Review View - Load.
    ///
    /// Opens the preserved scan and any previous edit settings.
    ///
    /// - Since: 1.0.0
    ///
    private func load() async {
        if let pendingScan {
            originalData = pendingScan.result.imageData;
            settings = ScanEditSettings();
            await refreshSourcePreview();
            await detectCrop();
            await refreshPreview();
            return;
        }

        guard let record else {
            return;
        }

        do {
            let artifact = try await model.artifact(for: record);
            let reviewState = try await model.scanReviewState(for: record);
            originalData = artifact.0;
            settings = reviewState.0;
            editedURL = reviewState.1;
            savedSettings = (reviewState.1 == nil) ? nil : reviewState.0;
            await refreshSourcePreview();
            await refreshPreview();
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Scan Review View - Refresh Source Preview.
    ///
    /// Creates a bounded neutral copy so a high-resolution scanner output does
    /// not need to stay decoded at full size in the interface.
    ///
    /// - Since: 1.0.0
    ///
    private func refreshSourcePreview() async {
        guard let originalData else {
            return;
        }

        do {
            sourcePreviewData = try await Task.detached(priority: .userInitiated) {
                return try ScanImageProcessor.render(
                    originalData,
                    settings: ScanEditSettings(),
                    maximumDimension: 1600
                );
            }.value;
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Scan Review View - Refresh Preview.
    ///
    /// Renders a bounded copy away from the UI thread after a control changes.
    ///
    /// - Since: 1.0.0
    ///
    private func refreshPreview() async {
        guard let originalData else {
            return;
        }

        let requestedSettings = settings;

        do {
            let rendered = try await Task.detached(priority: .userInitiated) {
                return try ScanImageProcessor.render(
                    originalData,
                    settings: requestedSettings,
                    maximumDimension: 1600
                );
            }.value;

            if !Task.isCancelled && settings == requestedSettings {
                previewData = rendered;
                errorMessage = nil;
            }
        } catch {
            if !Task.isCancelled {
                errorMessage = error.localizedDescription;
            }
        }
    }

    ///
    /// Scan Review View - Detect Crop.
    ///
    /// Suggests photo edges from image content and writes them to the same
    /// direct-manipulation crop used by the canvas.
    ///
    /// - Since: 1.0.0
    ///
    private func detectCrop() async {
        guard let originalData else {
            return;
        }

        isDetecting = true;
        errorMessage = nil;
        statusMessage = nil;
        defer {
            isDetecting = false;
        }

        do {
            let detected = try await Task.detached(priority: .userInitiated) {
                return try ScanImageProcessor.detectPerspectiveCrop(in: originalData);
            }.value;

            if let detected {
                settings.perspectiveCrop = detected;
                settings.crop = detected.boundingInsets;
                statusMessage = String(localized: "Photo corners detected. Zoom in and adjust any corner that needs it.");
            } else {
                statusMessage = noBorderMessage;
            }
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Scan Review View - Rotate Clockwise.
    ///
    /// - Since: 1.0.0
    ///
    private func rotateClockwise() {
        settings.clockwiseQuarterTurns = (settings.clockwiseQuarterTurns + 1) % 4;
        selectedTool = .adjust;
        isShowingOriginal = false;
        statusMessage = nil;
    }

    ///
    /// Scan Review View - Reset All Edits.
    ///
    /// - Since: 1.0.0
    ///
    private func resetAllEdits() {
        settings = ScanEditSettings();
        selectedTool = .crop;
        isShowingOriginal = false;
        statusMessage = nil;
    }

    ///
    /// Scan Review View - Adjustment Value.
    ///
    /// - Since: 1.0.0
    ///
    private func adjustmentValue(
        _ value: Double,
        neutralValue: Double
    ) -> String {
        let difference = Int(((value - neutralValue) * 100).rounded());
        if difference > 0 {
            return "+\(difference)";
        }

        return "\(difference)";
    }

    ///
    /// Scan Review View - Save Edited Copy.
    ///
    /// Renders from the saved source at full resolution and stores a separate PNG.
    ///
    /// - Since: 1.0.0
    ///
    private func saveEditedCopy() async {
        guard let originalData,
              let record else {
            return;
        }

        isSaving = true;
        statusMessage = nil;
        errorMessage = nil;
        defer {
            isSaving = false;
        }

        let savedSettings = settings;

        do {
            let rendered = try await Task.detached(priority: .userInitiated) {
                return try ScanImageProcessor.render(originalData, settings: savedSettings);
            }.value;
            editedURL = try await model.saveScanEdit(
                for: record,
                settings: savedSettings,
                editedImageData: rendered
            );
            self.savedSettings = savedSettings;
            statusMessage = String(localized: "Edited copy saved. The source remains unchanged.");
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Scan Review View - Save Pending Scan.
    ///
    /// Renders the reviewed crop when the global choice requires it, then saves
    /// the selected files as one completed Library item.
    ///
    /// - Since: 1.0.0
    ///
    private func savePendingScan(_ pendingScan: PendingScan) async {
        guard let originalData else {
            return;
        }

        isSaving = true;
        statusMessage = nil;
        errorMessage = nil;
        defer {
            isSaving = false;
        }

        let savedSettings = settings;

        do {
            let croppedImageData: Data?;

            if model.scanSaveOption == .original {
                croppedImageData = nil;
            } else {
                croppedImageData = try await Task.detached(priority: .userInitiated) {
                    return try ScanImageProcessor.render(originalData, settings: savedSettings);
                }.value;
            }

            try await model.savePendingScan(
                pendingScan,
                settings: savedSettings,
                croppedImageData: croppedImageData
            );
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
}
