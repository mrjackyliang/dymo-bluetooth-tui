import CoreGraphics;
import ImageIO;
import IvratoCore;
import SwiftUI;
import UniformTypeIdentifiers;

#if os(macOS)
import AppKit;
#else
import UIKit;
#endif

///
/// Design Editor Tool.
///
/// Separates canvas concerns into a small persistent tool set. Each selection
/// reveals contextual controls without replacing the artwork being edited.
///
/// - Since: 1.0.0
///
private enum DesignEditorTool: String, CaseIterable, Identifiable {
    case document;
    case text;
    case image;
    case background;

    ///
    /// Design Editor Tool - ID.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var id: Self { self }

    ///
    /// Design Editor Tool - Title.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var title: String {
        switch self {
            case .document: do {
                return String(localized: "Design", comment: "Design editor tool for the design's name and type.");
            }

            case .text: do {
                return String(localized: "Text", comment: "Design editor tool for label text.");
            }

            case .image: do {
                return String(localized: "Image", comment: "Image design type, also the design editor tool for imported images.");
            }

            case .background: do {
                return String(localized: "Canvas", comment: "Design editor tool for the canvas color.");
            }
        }
    }

    ///
    /// Design Editor Tool - Symbol.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate var symbol: String {
        switch self {
            case .document: do {
                return "slider.horizontal.3";
            }

            case .text: do {
                return "textformat";
            }

            case .image: do {
                return "photo";
            }

            case .background: do {
                return "paintpalette";
            }
        }
    }
}

///
/// Design Editor View.
///
/// Keeps the artwork visible while a tool rail and contextual inspector edit
/// device-independent text, image placement, and canvas appearance.
///
/// - Since: 1.0.0
///
internal struct DesignEditorView: View {
    ///
    /// Design Editor View - Focused Field.
    ///
    /// - Since: 1.0.0
    ///
    private enum FocusedField: Hashable {
        case name;
        case text;
    }

    @ObservedObject internal var model: AppModel;
    @Environment(\.dismiss) private var dismiss;
    @FocusState private var focusedField: FocusedField?;
    @State private var project: DesignProject;
    @State private var imageData: Data?;
    @State private var importedImageData: Data?;
    @State private var imageExtension: String?;
    @State private var selectedTool: DesignEditorTool;
    @State private var canvasZoom: Double = 1;
    @State private var isImageImporterPresented: Bool = false;
    @State private var isFontSelectionPresented: Bool = false;
    @State private var isDeleteConfirmationPresented: Bool = false;
    @State private var isDeleting: Bool = false;
    @State private var isSaving: Bool = false;
    @State private var saveMessage: String?;
    @State private var errorMessage: String?;

    ///
    /// Design Editor View - Constructor.
    ///
    /// Opens image drafts on image controls and label drafts on text controls.
    /// Editing stays local until the user chooses Save Design.
    ///
    /// - Since: 1.0.0
    ///
    internal init(model: AppModel, initialProject: DesignProject) {
        self.model = model;
        self._project = State(initialValue: initialProject);
        self._selectedTool = State(
            initialValue: initialProject.category == .image ? .image : .text
        );
    }

    ///
    /// Design Editor View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            desktopEditor;
            #else
            mobileEditor;
            #endif
        }
        .navigationTitle(project.title)
        .accessibilityIdentifier("ivrato.editor")
        #if !os(macOS)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                printPreviewLink;

                Button {
                    Task {
                        await save();
                    }
                } label: {
                    Label("Save", systemImage: "square.and.arrow.down");
                }
                .disabled(isSaving || isDeleting || !isCanvasValid)
                .accessibilityIdentifier("ivrato.editor.save");

                if isSavedProject {
                    Button(role: .destructive) {
                        isDeleteConfirmationPresented = true;
                    } label: {
                        Label("Delete Design", systemImage: "trash");
                    }
                    .disabled(isSaving || isDeleting)
                    .accessibilityIdentifier("ivrato.editor.delete");
                }
            }

            ToolbarItemGroup(placement: .keyboard) {
                Spacer();
                Button("Done") {
                    focusedField = nil;
                }
                .accessibilityIdentifier("ivrato.editor.keyboard-done");
            }
        }
        #endif
        .sheet(isPresented: $isFontSelectionPresented) {
            FontSelectionView(selectedFamily: $project.fontFamily);
        }
        .fileImporter(
            isPresented: $isImageImporterPresented,
            allowedContentTypes: [.png, .jpeg, .heic, .tiff]
        ) { result in
            importImage(result);
        }
        .confirmationDialog(
            "Delete \(project.title)?",
            isPresented: $isDeleteConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Delete Design", role: .destructive) {
                Task {
                    await deleteProject();
                }
            }
            .accessibilityIdentifier("ivrato.editor.confirm-delete");
            Button("Cancel", role: .cancel) {};
        } message: {
            Text("This removes the editable design from Create. Completed Library items stay available.");
        }
        .task {
            do {
                imageData = try await model.projectImageData(for: project);
            } catch {
                errorMessage = error.localizedDescription;
            }
        };
    }

    #if os(macOS)
    ///
    /// Design Editor View - Desktop Editor.
    ///
    /// Uses a familiar creative-app arrangement: tools, persistent canvas, and
    /// a contextual inspector, with document actions in the window toolbar.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopEditor: some View {
        HStack(spacing: 0) {
            toolRail
                .frame(width: 76);

            Divider();

            canvasWorkspace;

            Divider();

            inspector
                .frame(width: 340);
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                printPreviewLink;

                Button {
                    Task {
                        await save();
                    }
                } label: {
                    Label("Save Design", systemImage: "square.and.arrow.down");
                }
                .disabled(isSaving || isDeleting || !isCanvasValid)
                .accessibilityIdentifier("ivrato.editor.save");

                if isSavedProject {
                    Button(role: .destructive) {
                        isDeleteConfirmationPresented = true;
                    } label: {
                        Label("Delete Design", systemImage: "trash");
                    }
                    .disabled(isSaving || isDeleting)
                    .accessibilityIdentifier("ivrato.editor.delete");
                }
            }
        };
    }
    #endif

    #if os(iOS)
    ///
    /// Design Editor View - Mobile Editor.
    ///
    /// Keeps the canvas visible above a horizontal tool strip and scrollable
    /// contextual inspector. Save and Print remain reachable above the tab bar.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileEditor: some View {
        VStack(spacing: 0) {
            canvasWorkspace
                .frame(height: project.category == .label ? 300 : 360);

            Divider();

            toolStrip;

            Divider();

            inspector
                .frame(maxHeight: .infinity);
        };
    }
    #endif

    ///
    /// Design Editor View - Tool Rail.
    ///
    /// - Since: 1.0.0
    ///
    private var toolRail: some View {
        VStack(spacing: 8) {
            ForEach(DesignEditorTool.allCases) { tool in
                toolButton(tool, compact: true);
            }

            Spacer(minLength: 0);
        }
        .padding(.vertical, 14)
        .background(.bar);
    }

    ///
    /// Design Editor View - Tool Strip.
    ///
    /// - Since: 1.0.0
    ///
    private var toolStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(DesignEditorTool.allCases) { tool in
                    toolButton(tool, compact: false);
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10);
        }
        .scrollIndicators(.hidden)
        .background(.bar);
    }

    ///
    /// Design Editor View - Tool Button.
    ///
    /// - Parameters:
    ///   - tool: Editor tool.
    ///   - compact: Whether to use the vertical Mac rail style.
    /// - Returns: Tool button.
    ///
    /// - Since: 1.0.0
    ///
    private func toolButton(
        _ tool: DesignEditorTool,
        compact: Bool
    ) -> some View {
        let isSelected = selectedTool == tool;

        return Button {
            selectedTool = tool;
        } label: {
            if compact {
                VStack(spacing: 5) {
                    Image(systemName: tool.symbol)
                        .font(.system(size: 16, weight: .semibold));
                    Text(tool.title)
                        .font(.caption2);
                }
                .frame(width: 58, height: 52);
            } else {
                Label(tool.title, systemImage: tool.symbol)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 38);
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
        .background(
            isSelected ? Color.accentColor.opacity(0.12) : Color.clear,
            in: RoundedRectangle(cornerRadius: 10)
        )
        .accessibilityIdentifier("ivrato.editor.tool.\(tool.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : []);
    }

    ///
    /// Design Editor View - Canvas Workspace.
    ///
    /// Maintains the rendered result while tools change. Zoom affects only the
    /// workspace view and never changes saved or printed pixels.
    ///
    /// - Since: 1.0.0
    ///
    private var canvasWorkspace: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.category == .label ? "Label canvas" : "Image canvas")
                        .font(.headline);
                    Text("Output size is chosen with the printer")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }

                Spacer(minLength: 0);

                HStack(spacing: 4) {
                    Button {
                        canvasZoom = max(0.5, canvasZoom - 0.25);
                    } label: {
                        Image(systemName: "minus.magnifyingglass");
                    }
                    .disabled(canvasZoom <= 0.5)
                    .accessibilityLabel("Zoom Out");

                    Button("\(Int((canvasZoom * 100).rounded()))%") {
                        canvasZoom = 1;
                    }
                    .font(.caption.monospacedDigit())
                    .frame(minWidth: 48)
                    .accessibilityLabel("Reset Zoom");

                    Button {
                        canvasZoom = min(2, canvasZoom + 0.25);
                    } label: {
                        Image(systemName: "plus.magnifyingglass");
                    }
                    .disabled(canvasZoom >= 2)
                    .accessibilityLabel("Zoom In");
                }
                .buttonStyle(.borderless);
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.bar);

            ScrollView([.horizontal, .vertical]) {
                DesignCanvasView(
                    project: project,
                    imageData: imageData,
                    printArea: nil,
                    previewHeight: basePreviewHeight
                )
                .scaleEffect(canvasZoom)
                .frame(
                    minWidth: basePreviewHeight * canvasZoom,
                    minHeight: basePreviewHeight * canvasZoom
                )
                .padding(34);
            }
            .background(editorStageBackground);
        };
    }

    ///
    /// Design Editor View - Inspector.
    ///
    /// - Since: 1.0.0
    ///
    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label(selectedTool.title, systemImage: selectedTool.symbol)
                        .font(.title3.bold());
                    Spacer(minLength: 0);
                }

                switch selectedTool {
                    case .document: do {
                        documentInspector;
                    }

                    case .text: do {
                        textInspector;
                    }

                    case .image: do {
                        imageInspector;
                    }

                    case .background: do {
                        backgroundInspector;
                    }
                }

                statusInspector;
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading);
        }
        .background(.background);
    }

    ///
    /// Design Editor View - Document Inspector.
    ///
    /// - Since: 1.0.0
    ///
    private var documentInspector: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Design name", text: $project.title)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .name)
                .accessibilityIdentifier("ivrato.editor.name");

            Picker("Design type", selection: designCategoryBinding) {
                Text("Label").tag(DesignCategory.label);
                Text("Image").tag(DesignCategory.image);
                Text("Other").tag(DesignCategory.custom);
            }
            .pickerStyle(.segmented);

            Label(
                "The printer supplies physical dimensions, margins, material, and resolution at print time.",
                systemImage: "ruler"
            )
            .font(.caption)
            .foregroundStyle(.secondary);
        }
    }

    ///
    /// Design Editor View - Text Inspector.
    ///
    /// - Since: 1.0.0
    ///
    private var textInspector: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                Text("Label text")
                    .font(.subheadline.weight(.semibold));
                TextEditor(text: $project.text)
                    .font(.body)
                    .focused($focusedField, equals: .text)
                    .frame(minHeight: 92)
                    .padding(6)
                    .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(.quaternary);
                    }
                    .accessibilityIdentifier("ivrato.editor.text")
                    .accessibilityLabel("Design text");

                Text("Text wraps automatically inside the printable label canvas.")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }

            Button {
                isFontSelectionPresented = true;
            } label: {
                LabeledContent(
                    "Font",
                    value: project.fontFamily.isEmpty ? String(localized: "System Default", comment: "Font choice that uses the system font.") : project.fontFamily
                );
            }
            .buttonStyle(.plain);

            inspectorSlider(
                title: "Size",
                value: $project.fontSize,
                range: 8...96,
                display: String(localized: "\(Int(project.fontSize.rounded())) pt", comment: "Font size in typographic points.")
            );

            Picker("Alignment", selection: $project.textAlignment) {
                Image(systemName: "text.alignleft").tag(DesignTextAlignment.leading);
                Image(systemName: "text.aligncenter").tag(DesignTextAlignment.center);
                Image(systemName: "text.alignright").tag(DesignTextAlignment.trailing);
            }
            .pickerStyle(.segmented);

            ColorPicker("Text color", selection: textColorBinding);
        }
    }

    ///
    /// Design Editor View - Image Inspector.
    ///
    /// - Since: 1.0.0
    ///
    private var imageInspector: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button {
                chooseImage();
            } label: {
                Label(
                    imageData == nil ? "Choose Image" : "Replace Image",
                    systemImage: "photo.badge.plus"
                )
                .frame(maxWidth: .infinity);
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("ivrato.editor.import-image");

            if imageData == nil {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(.secondary);
                    Text("Add an image to unlock non-destructive placement tools.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center);
                }
                .frame(maxWidth: .infinity, minHeight: 150)
                .background(Color.secondary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14));
            } else {
                Picker("Framing", selection: imageContentModeBinding) {
                    Text("Fit").tag(DesignImageContentMode.fit);
                    Text("Fill").tag(DesignImageContentMode.fill);
                }
                .pickerStyle(.segmented);

                inspectorSlider(
                    title: "Scale",
                    value: imageScaleBinding,
                    range: 0.25...4,
                    display: String(localized: "\(Int((imagePlacement.scale * 100).rounded()))%")
                );
                inspectorSlider(
                    title: "Horizontal",
                    value: imageHorizontalOffsetBinding,
                    range: -1...1,
                    display: signedPercent(imagePlacement.horizontalOffset)
                );
                inspectorSlider(
                    title: "Vertical",
                    value: imageVerticalOffsetBinding,
                    range: -1...1,
                    display: signedPercent(imagePlacement.verticalOffset)
                );
                inspectorSlider(
                    title: "Rotation",
                    value: imageRotationBinding,
                    range: -180...180,
                    display: String(localized: "\(Int(imagePlacement.rotationDegrees.rounded()))°", comment: "Rotation angle in degrees.")
                );
                inspectorSlider(
                    title: "Opacity",
                    value: imageOpacityBinding,
                    range: 0.1...1,
                    display: String(localized: "\(Int((imagePlacement.opacity * 100).rounded()))%")
                );

                HStack {
                    Button("Reset Placement") {
                        project.imagePlacement = DesignImagePlacement(contentMode: .fit);
                    };

                    Spacer(minLength: 8);

                    Button("Remove", role: .destructive) {
                        removeImage();
                    };
                }
            }
        }
    }

    ///
    /// Design Editor View - Background Inspector.
    ///
    /// - Since: 1.0.0
    ///
    private var backgroundInspector: some View {
        VStack(alignment: .leading, spacing: 16) {
            ColorPicker("Canvas color", selection: backgroundColorBinding);

            Text("The canvas is part of the rendered design. Printers still apply their own color and media limits in Print Preview.")
                .font(.caption)
                .foregroundStyle(.secondary);

            HStack(spacing: 10) {
                backgroundPreset(
                    name: "White",
                    color: .white,
                    designColor: DesignColor(red: 1, green: 1, blue: 1)
                );
                backgroundPreset(
                    name: "Cream",
                    color: Color(red: 0.96, green: 0.93, blue: 0.83),
                    designColor: DesignColor(red: 0.96, green: 0.93, blue: 0.83)
                );
                backgroundPreset(
                    name: "Black",
                    color: .black,
                    designColor: DesignColor(red: 0, green: 0, blue: 0)
                );
            }
        }
    }

    ///
    /// Design Editor View - Status Inspector.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var statusInspector: some View {
        if isSaving {
            ProgressView("Saving design…");
        }

        if let saveMessage = saveMessage {
            Label(saveMessage, systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
                .accessibilityIdentifier("ivrato.editor.save-status");
        }

        if let errorMessage = errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.red);
        }
    }

    ///
    /// Design Editor View - Print Preview Link.
    ///
    /// - Since: 1.0.0
    ///
    private var printPreviewLink: some View {
        NavigationLink {
            PrintDesignView(
                model: model,
                project: project,
                imageData: imageData,
                sourceImageExtension: printImageExtension
            );
        } label: {
            Label("Print", systemImage: "printer");
        }
        .disabled(project.imageFilename != nil && imageData == nil);
    }

    ///
    /// Design Editor View - Inspector Slider.
    ///
    /// - Since: 1.0.0
    ///
    private func inspectorSlider(
        title: LocalizedStringKey,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        display: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.subheadline);
                Spacer();
                Text(display)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary);
            }
            Slider(value: value, in: range);
        };
    }

    ///
    /// Design Editor View - Background Preset.
    ///
    /// - Since: 1.0.0
    ///
    private func backgroundPreset(
        name: LocalizedStringKey,
        color: Color,
        designColor: DesignColor
    ) -> some View {
        Button {
            project.backgroundColor = designColor;
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 34, height: 34)
                    .overlay {
                        Circle()
                            .strokeBorder(.quaternary);
                    };
                Text(name)
                    .font(.caption2);
            }
        }
        .buttonStyle(.plain);
    }

    ///
    /// Design Editor View - Print Image Extension.
    ///
    /// - Since: 1.0.0
    ///
    private var printImageExtension: String? {
        if let imageExtension = imageExtension {
            return imageExtension;
        }

        if let imageFilename = project.imageFilename {
            return URL(fileURLWithPath: imageFilename).pathExtension;
        }

        return nil;
    }

    ///
    /// Design Editor View - Base Preview Height.
    ///
    /// - Since: 1.0.0
    ///
    private var basePreviewHeight: CGFloat {
        #if os(macOS)
        return project.category == .label ? 280 : 430;
        #else
        return project.category == .label ? 180 : 240;
        #endif
    }

    ///
    /// Design Editor View - Editor Stage Background.
    ///
    /// - Since: 1.0.0
    ///
    private var editorStageBackground: Color {
        #if os(macOS)
        return Color(nsColor: .underPageBackgroundColor);
        #else
        return Color.secondary.opacity(0.08);
        #endif
    }

    ///
    /// Design Editor View - Is Canvas Valid.
    ///
    /// - Since: 1.0.0
    ///
    private var isCanvasValid: Bool {
        return project.hasValidCanvasDimensions;
    }

    ///
    /// Design Editor View - Is Saved Project.
    ///
    /// - Since: 1.0.0
    ///
    private var isSavedProject: Bool {
        return model.projects.contains { savedProject in
            savedProject.id == project.id;
        };
    }

    ///
    /// Design Editor View - Design Category Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var designCategoryBinding: Binding<DesignCategory> {
        return Binding(
            get: {
                return project.category ?? .custom;
            },
            set: { category in
                project.category = category;
            }
        );
    }

    ///
    /// Design Editor View - Text Color Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var textColorBinding: Binding<Color> {
        return Binding(
            get: {
                return Color(
                    red: project.textColor.red,
                    green: project.textColor.green,
                    blue: project.textColor.blue
                );
            },
            set: { color in
                project.textColor = designColor(from: color);
            }
        );
    }

    ///
    /// Design Editor View - Background Color Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var backgroundColorBinding: Binding<Color> {
        return Binding(
            get: {
                return Color(
                    red: project.backgroundColor.red,
                    green: project.backgroundColor.green,
                    blue: project.backgroundColor.blue
                );
            },
            set: { color in
                project.backgroundColor = designColor(from: color);
            }
        );
    }

    ///
    /// Design Editor View - Image Placement.
    ///
    /// - Since: 1.0.0
    ///
    private var imagePlacement: DesignImagePlacement {
        return project.imagePlacement ?? DesignImagePlacement(contentMode: .fit);
    }

    ///
    /// Design Editor View - Image Content Mode Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageContentModeBinding: Binding<DesignImageContentMode> {
        return imagePlacementBinding(
            get: { placement in
                placement.contentMode;
            },
            set: { placement, value in
                placement.contentMode = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Scale Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageScaleBinding: Binding<Double> {
        return imagePlacementBinding(
            get: { placement in
                placement.scale;
            },
            set: { placement, value in
                placement.scale = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Horizontal Offset Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageHorizontalOffsetBinding: Binding<Double> {
        return imagePlacementBinding(
            get: { placement in
                placement.horizontalOffset;
            },
            set: { placement, value in
                placement.horizontalOffset = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Vertical Offset Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageVerticalOffsetBinding: Binding<Double> {
        return imagePlacementBinding(
            get: { placement in
                placement.verticalOffset;
            },
            set: { placement, value in
                placement.verticalOffset = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Rotation Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageRotationBinding: Binding<Double> {
        return imagePlacementBinding(
            get: { placement in
                placement.rotationDegrees;
            },
            set: { placement, value in
                placement.rotationDegrees = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Opacity Binding.
    ///
    /// - Since: 1.0.0
    ///
    private var imageOpacityBinding: Binding<Double> {
        return imagePlacementBinding(
            get: { placement in
                placement.opacity;
            },
            set: { placement, value in
                placement.opacity = value;
            }
        );
    }

    ///
    /// Design Editor View - Image Placement Binding.
    ///
    /// - Parameters:
    ///   - get: Reads one placement value.
    ///   - set: Mutates one placement value.
    /// - Returns: Binding backed by the optional portable placement record.
    ///
    /// - Since: 1.0.0
    ///
    private func imagePlacementBinding<Value>(
        get: @escaping (DesignImagePlacement) -> Value,
        set: @escaping (inout DesignImagePlacement, Value) -> Void
    ) -> Binding<Value> {
        return Binding(
            get: {
                return get(imagePlacement);
            },
            set: { value in
                var placement = imagePlacement;
                set(&placement, value);
                project.imagePlacement = placement;
            }
        );
    }

    ///
    /// Design Editor View - Design Color.
    ///
    /// - Since: 1.0.0
    ///
    private func designColor(from color: Color) -> DesignColor {
        #if os(macOS)
        let nativeColor = NSColor(color).usingColorSpace(.deviceRGB) ?? .black;

        return DesignColor(
            red: Double(nativeColor.redComponent),
            green: Double(nativeColor.greenComponent),
            blue: Double(nativeColor.blueComponent)
        );
        #else
        let nativeColor = UIColor(color);
        var red: CGFloat = 0;
        var green: CGFloat = 0;
        var blue: CGFloat = 0;
        var alpha: CGFloat = 0;
        nativeColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha);

        return DesignColor(red: Double(red), green: Double(green), blue: Double(blue));
        #endif
    }

    ///
    /// Design Editor View - Choose Image.
    ///
    /// - Since: 1.0.0
    ///
    private func chooseImage() {
        #if os(macOS)
        openImagePanel();
        #else
        isImageImporterPresented = true;
        #endif
    }

    ///
    /// Design Editor View - Import Image.
    ///
    /// - Since: 1.0.0
    ///
    private func importImage(_ result: Result<URL, Error>) {
        do {
            let imageURL = try result.get();
            let hasAccess = imageURL.startAccessingSecurityScopedResource();
            defer {
                if hasAccess {
                    imageURL.stopAccessingSecurityScopedResource();
                }
            }

            let data = try Data(contentsOf: imageURL);
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  CGImageSourceCreateImageAtIndex(source, 0, nil) != nil else {
                errorMessage = String(localized: "The selected file could not be previewed as an image.");
                return;
            }

            let fileExtension = imageURL.pathExtension;
            guard fileExtension.range(
                of: "^[A-Za-z0-9]{1,8}$",
                options: .regularExpression
            ) != nil else {
                errorMessage = String(localized: "Choose an image with a supported file extension.");
                return;
            }

            imageData = data;
            importedImageData = data;
            imageExtension = fileExtension;
            project.imagePlacement = DesignImagePlacement(contentMode: .fit);
            saveMessage = nil;
            errorMessage = nil;
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    #if os(macOS)
    ///
    /// Design Editor View - Open Image Panel.
    ///
    /// - Since: 1.0.0
    ///
    private func openImagePanel() {
        let panel = NSOpenPanel();
        panel.canChooseFiles = true;
        panel.canChooseDirectories = false;
        panel.allowsMultipleSelection = false;
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff];
        panel.begin { response in
            if response == .OK, let imageURL = panel.url {
                importImage(.success(imageURL));
            }
        };
    }
    #endif

    ///
    /// Design Editor View - Remove Image.
    ///
    /// - Since: 1.0.0
    ///
    private func removeImage() {
        imageData = nil;
        importedImageData = nil;
        imageExtension = nil;
        project.imageFilename = nil;
        project.imagePlacement = nil;
        saveMessage = nil;
    }

    ///
    /// Design Editor View - Signed Percent.
    ///
    /// - Since: 1.0.0
    ///
    private func signedPercent(_ value: Double) -> String {
        let percent = Int((value * 100).rounded());
        return percent > 0 ? String(localized: "+\(percent)%", comment: "Positive offset as a percentage.") : String(localized: "\(percent)%");
    }

    ///
    /// Design Editor View - Save.
    ///
    /// - Since: 1.0.0
    ///
    private func save() async {
        isSaving = true;
        saveMessage = nil;
        errorMessage = nil;
        defer {
            isSaving = false;
        }

        do {
            var portableProject = project;
            portableProject.targetDeviceID = nil;
            portableProject.targetAdapterIdentifier = nil;
            portableProject.printAreaID = nil;
            portableProject.mediaOptionID = nil;
            project = try await model.saveProject(
                portableProject,
                importedImageData: importedImageData,
                imageExtension: imageExtension
            );
            importedImageData = nil;
            imageExtension = nil;
            saveMessage = String(localized: "Saved to Create.");
        } catch {
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// Design Editor View - Delete Project.
    ///
    /// - Since: 1.0.0
    ///
    private func deleteProject() async {
        isDeleting = true;
        saveMessage = nil;
        errorMessage = nil;
        defer {
            isDeleting = false;
        }

        do {
            try await model.deleteProject(project);
            dismiss();
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
}
