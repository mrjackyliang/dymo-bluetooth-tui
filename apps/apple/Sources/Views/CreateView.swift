import IvratoCore;
import SwiftUI;

///
/// Create View.
///
/// Starts device-independent designs and reopens saved drafts. Hardware is
/// selected only when a finished composition reaches Print Preview.
///
/// - Since: 1.0.0
///
internal struct CreateView: View {
    @ObservedObject internal var model: AppModel;

    ///
    /// Create View - Body.
    ///
    /// Uses visual starting points and a project gallery instead of a settings
    /// form so the destination reads as a creative workspace.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Start something new")
                            .font(.title2.bold());
                        Text("Build the design first. Ivrato fits it to a supported printer when you are ready to print.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true);
                    }

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 250), spacing: 16, alignment: .top)],
                        spacing: 16
                    ) {
                        starterLink(category: .label);
                        starterLink(category: .image);
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Your designs")
                                .font(.title3.bold());
                            Spacer(minLength: 12);
                            Text("\(model.projects.count) saved")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary);
                        }

                        projectsContent;
                    }
                }
                .frame(maxWidth: 760, alignment: .leading)
                .padding(18)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity);
            }
            .background(Color.secondary.opacity(0.045))
            .navigationTitle("Create");
        }
    }

    ///
    /// Create View - Projects Content.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var projectsContent: some View {
        if let projectsErrorMessage = model.projectsErrorMessage {
            Label(projectsErrorMessage, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background, in: RoundedRectangle(cornerRadius: 18));
        } else if model.projects.isEmpty {
            ContentUnavailableView(
                "No Saved Designs",
                systemImage: "square.and.pencil",
                description: Text("Choose Label or Image to make your first design.")
            )
            .frame(maxWidth: .infinity, minHeight: 190)
            .background(.background, in: RoundedRectangle(cornerRadius: 18));
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 220), spacing: 14, alignment: .top)],
                spacing: 14
            ) {
                ForEach(model.projects) { project in
                    NavigationLink {
                        DesignEditorView(model: model, initialProject: project);
                    } label: {
                        CreateSavedProjectCard(project: project);
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ivrato.create.saved-design")
                    .accessibilityLabel("Open saved design \(project.title)");
                }
            };
        }
    }

    ///
    /// Create View - Starter Link.
    ///
    /// - Since: 1.0.0
    ///
    private func starterLink(category: DesignCategory) -> some View {
        return NavigationLink {
            DesignEditorView(
                model: model,
                initialProject: makeNewDesignProject(category: category)
            );
        } label: {
            CreateStarterCard(category: category);
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("ivrato.create.template.\(category.rawValue)")
        .accessibilityLabel(starterAccessibilityLabel(for: category));
    }
}

///
/// Make New Design Project.
///
/// Creates a neutral working canvas. Its ratio helps composition while the
/// selected printer remains authoritative for physical dimensions.
///
/// - Since: 1.0.0
///
internal func makeNewDesignProject(category: DesignCategory) -> DesignProject {
    let labelTitle = String(localized: "New label", comment: "Name for a new label design, also shown on the card that starts one.");
    let imageTitle = String(localized: "New image", comment: "Default name for a new image design.");

    return DesignProject(
        title: category == .label ? labelTitle : imageTitle,
        category: category,
        canvasWidthMillimeters: 100,
        canvasHeightMillimeters: category == .label ? 30 : 100
    );
}

///
/// Starter Accessibility Label.
///
/// Names each new-design starter in the user's language instead of reading
/// the category's stored identifier. Create shares it on iPhone, iPad, and Mac.
///
/// - Parameter category: Category.
/// - Returns: Accessibility label for the starter.
///
/// - Since: 1.0.0
///
internal func starterAccessibilityLabel(for category: DesignCategory) -> LocalizedStringKey {
    switch category {
        case .label: do {
            return "Start label design";
        }

        case .image: do {
            return "Start image design";
        }

        case .custom: do {
            return "Start custom design";
        }
    }
}

///
/// Create Starter Card.
///
/// Provides a visual preview of each editor rather than describing it as a
/// configuration choice.
///
/// - Since: 1.0.0
///
internal struct CreateStarterCard: View {
    internal let category: DesignCategory;

    ///
    /// Create Starter Card - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            starterArtwork
                .frame(maxWidth: .infinity, minHeight: 170, maxHeight: 170)
                .background(starterBackground)
                .clipped();

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(category == .label ? "New label" : "New image design")
                        .font(.headline)
                        .foregroundStyle(.primary);
                    Text(category == .label
                        ? "Compose wrapping text with system fonts and artwork."
                        : "Arrange, scale, rotate, and layer an imported image.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true);
                }

                Spacer(minLength: 8);

                Image(systemName: "arrow.right.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.tint);
            }
            .padding(16);
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.quaternary);
        }
        .contentShape(RoundedRectangle(cornerRadius: 20));
    }

    ///
    /// Create Starter Card - Starter Artwork.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var starterArtwork: some View {
        if category == .label {
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .fill(.white)
                    .frame(width: 250, height: 84)
                    .shadow(color: .black.opacity(0.12), radius: 12, y: 6);

                HStack(spacing: 14) {
                    Image(systemName: "textformat")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Color.accentColor);
                    Text("A label can\nwrap naturally")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .frame(width: 155, alignment: .leading);
                }
            }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(.white)
                    .frame(width: 210, height: 128)
                    .shadow(color: .black.opacity(0.16), radius: 14, y: 7)
                    .overlay {
                        ZStack {
                            LinearGradient(
                                colors: [
                                    Color(red: 0.95, green: 0.55, blue: 0.34),
                                    Color(red: 0.56, green: 0.30, blue: 0.76),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            );
                            Image(systemName: "mountain.2.fill")
                                .font(.system(size: 48, weight: .light))
                                .foregroundStyle(.white.opacity(0.9));
                        }
                        .padding(8)
                        .clipShape(RoundedRectangle(cornerRadius: 12));
                    };

                VStack(spacing: 8) {
                    Image(systemName: "crop.rotate");
                    Image(systemName: "slider.horizontal.3");
                    Image(systemName: "textformat");
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .padding(9)
                .background(.regularMaterial, in: Capsule())
                .offset(x: 120);
            }
        }
    }

    ///
    /// Create Starter Card - Starter Background.
    ///
    /// - Since: 1.0.0
    ///
    private var starterBackground: some View {
        LinearGradient(
            colors: category == .label
                ? [Color.accentColor.opacity(0.16), Color.accentColor.opacity(0.05)]
                : [Color.purple.opacity(0.16), Color.orange.opacity(0.08)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        );
    }
}

///
/// Create Saved Project Card.
///
/// Displays saved work as gallery content with a small representation of its
/// canvas type and most useful metadata.
///
/// - Since: 1.0.0
///
internal struct CreateSavedProjectCard: View {
    internal let project: DesignProject;

    ///
    /// Create Saved Project Card - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            projectArtwork
                .frame(maxWidth: .infinity, minHeight: 120, maxHeight: 120)
                .background(Color.secondary.opacity(0.055));

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Image(systemName: projectSymbol)
                        .foregroundStyle(.tint);
                    Text(project.title)
                        .font(.headline)
                        .lineLimit(1);
                }

                Text("Edited \(project.updatedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading);
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.quaternary);
        }
        .contentShape(RoundedRectangle(cornerRadius: 16));
    }

    ///
    /// Create Saved Project Card - Project Artwork.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var projectArtwork: some View {
        if project.category == .label {
            RoundedRectangle(cornerRadius: 8)
                .fill(projectBackgroundColor)
                .frame(width: 190, height: 62)
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
                .overlay {
                    Text(project.text.isEmpty ? String(localized: "Label text", comment: "Text printed on a label. Also shown when a design has none.") : project.text)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(projectTextColor)
                        .multilineTextAlignment(alignment)
                        .lineLimit(2)
                        .padding(10);
                };
        } else {
            RoundedRectangle(cornerRadius: 10)
                .fill(
                    LinearGradient(
                        colors: [projectBackgroundColor, Color.accentColor.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 124, height: 92)
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
                .overlay {
                    Image(systemName: project.imageFilename == nil ? "photo.badge.plus" : "photo.fill")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(.secondary);
                };
        }
    }

    ///
    /// Create Saved Project Card - Project Symbol.
    ///
    /// - Since: 1.0.0
    ///
    private var projectSymbol: String {
        switch project.category {
            case .label: do {
                return "tag";
            }

            case .image: do {
                return "photo";
            }

            case .custom, nil: do {
                return "square.dashed";
            }
        }
    }

    ///
    /// Create Saved Project Card - Text Alignment.
    ///
    /// - Since: 1.0.0
    ///
    private var alignment: TextAlignment {
        switch project.textAlignment {
            case .leading: do {
                return .leading;
            }

            case .center: do {
                return .center;
            }

            case .trailing: do {
                return .trailing;
            }
        }
    }

    ///
    /// Create Saved Project Card - Project Background Color.
    ///
    /// - Since: 1.0.0
    ///
    private var projectBackgroundColor: Color {
        return Color(
            red: project.backgroundColor.red,
            green: project.backgroundColor.green,
            blue: project.backgroundColor.blue
        );
    }

    ///
    /// Create Saved Project Card - Project Text Color.
    ///
    /// - Since: 1.0.0
    ///
    private var projectTextColor: Color {
        return Color(
            red: project.textColor.red,
            green: project.textColor.green,
            blue: project.textColor.blue
        );
    }
}
