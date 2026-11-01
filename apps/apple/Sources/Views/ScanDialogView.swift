import IvratoCore;
import SwiftUI;

///
/// Scan Dialog View.
///
/// Owns one reusable manual or automatic scan session. Device adapters declare
/// available resolutions while application-owned fields control naming and
/// Library categorization.
///
/// - Since: 1.0.0
///
internal struct ScanDialogView: View {
    @ObservedObject internal var model: AppModel;
    internal let device: DeviceDescriptor;
    @State private var scanTitle: String = String(localized: "Photo scan", comment: "Default name for a new scan.");
    @State private var selectedModeIdentifier: String = "";
    @State private var selectedCategory: String = "";
    @State private var automaticCategoryName: String = "";
    @State private var isAutomaticScanningEnabled: Bool = false;
    @State private var completedScanCount: Int = 0;
    @State private var activeScanTask: Task<Void, Never>?;
    @Environment(\.dismiss) private var dismiss;

    ///
    /// Scan Dialog View - Body.
    ///
    /// - Since: 1.0.0
    ///
    internal var body: some View {
        Group {
            #if os(macOS)
            desktopDialog;
            #else
            mobileDialog;
            #endif
        }
        .navigationTitle("Scan")
        .toolbar {
            #if os(macOS)
            ToolbarItem(placement: .cancellationAction) {
                Button(activeScanTask == nil ? "Close" : "Stop") {
                    closeOrStop();
                }
                .accessibilityIdentifier("ivrato.scan-dialog.close");
            }
            #endif
        }
        .task {
            if automaticCategoryName.isEmpty {
                automaticCategoryName = model.defaultScanCategoryName();
            }

            if selectedModeIdentifier.isEmpty {
                selectedModeIdentifier = device.scanModes.first?.id ?? "";
            }
        }
        .onChange(of: model.pendingScan?.id) { _, currentID in
            if currentID != nil {
                completedScanCount += 1;
            }
        }
        .sheet(item: $model.pendingScan) { scan in
            NavigationStack {
                ScanReviewView(
                    model: model,
                    pendingScan: scan,
                    sequenceNumber: isAutomaticScanningEnabled ? completedScanCount : nil
                );
            }
            .interactiveDismissDisabled();
        }
        .interactiveDismissDisabled(activeScanTask != nil || model.pendingScan != nil)
        .onDisappear {
            isAutomaticScanningEnabled = false;
            activeScanTask?.cancel();
        };
    }

    #if os(iOS)
    ///
    /// Scan Dialog View - Mobile Dialog.
    ///
    /// - Since: 1.0.0
    ///
    private var mobileDialog: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                scannerIdentity;

                Button {
                    closeOrStop();
                } label: {
                    Image(systemName: activeScanTask == nil ? "xmark" : "stop.fill")
                        .frame(width: 30, height: 30);
                }
                .buttonStyle(.bordered)
                .accessibilityLabel(activeScanTask == nil ? "Close Scan" : "Stop Scan")
                .accessibilityIdentifier("ivrato.scan-dialog.close");
            }
            .padding(20);

            Divider();

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    GroupBox("Acquisition") {
                        VStack(alignment: .leading, spacing: 14) {
                            acquisitionControlContent;
                        }
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .leading);
                    }

                    GroupBox("Save to Library") {
                        VStack(alignment: .leading, spacing: 14) {
                            libraryControlContent;
                        }
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .leading);
                    }
                }
                .padding(20);
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                actionControlContent;
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.bar);
        };
    }
    #endif

    #if os(macOS)
    ///
    /// Scan Dialog View - Desktop Dialog.
    ///
    /// - Since: 1.0.0
    ///
    private var desktopDialog: some View {
        VStack(alignment: .leading, spacing: 22) {
            scannerIdentity;

            HStack(alignment: .top, spacing: 18) {
                GroupBox("Acquisition") {
                    VStack(alignment: .leading, spacing: 16) {
                        acquisitionControlContent;
                    }
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, alignment: .leading);
                }

                GroupBox("Library") {
                    VStack(alignment: .leading, spacing: 16) {
                        libraryControlContent;
                    }
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, alignment: .leading);
                }
            }

            actionControlContent;
        }
        .padding(24)
        .frame(width: 720, height: 540, alignment: .topLeading);
    }
    #endif

    ///
    /// Scan Dialog View - Scanner Identity.
    ///
    /// - Since: 1.0.0
    ///
    private var scannerIdentity: some View {
        let readiness = model.deviceReadiness(for: device);

        return HStack(spacing: 14) {
            Image(systemName: "scanner")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.tint)
                .frame(width: 54, height: 54)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 15));

            VStack(alignment: .leading, spacing: 4) {
                Text(device.name)
                    .font(.headline);
                Label(
                    readiness.label,
                    systemImage: readiness.symbol
                )
                .font(.caption)
                .foregroundStyle(readinessColor(readiness));

                if let failureMessage = readiness.failureMessage {
                    Text(failureMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(3);
                }
            }

            Spacer(minLength: 0);
        }
        .frame(maxWidth: .infinity, alignment: .leading);
    }

    ///
    /// Scan Dialog View - Acquisition Control Content.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var acquisitionControlContent: some View {
        Toggle("Automatic scanning", isOn: automaticModeBinding)
            .accessibilityIdentifier("ivrato.scan-dialog.auto");

        Text(isAutomaticScanningEnabled
            ? "Ivrato waits for the next photo and begins another scan after each review."
            : "Start each acquisition when you are ready.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true);

        if device.scanModes.isEmpty {
            LabeledContent("Resolution", value: String(localized: "Device default", comment: "Scan resolution for a scanner without selectable resolutions."));
        } else {
            Picker("Resolution", selection: $selectedModeIdentifier) {
                ForEach(device.scanModes) { mode in
                    Text(mode.name).tag(mode.id);
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ivrato.scan-dialog.resolution");
        }
    }

    ///
    /// Scan Dialog View - Library Control Content.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var libraryControlContent: some View {
        TextField("Scan name", text: $scanTitle)
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("ivrato.scan-dialog.name");

        HStack {
            Text("Category")
                .font(.subheadline.weight(.semibold));
            Spacer(minLength: 8);
            CreateScanCategoryButton(model: model) { category in
                selectedCategory = category;
            };
        }

        ScrollView(.horizontal) {
            HStack(spacing: 9) {
                CategoryFolderButton(
                    title: String(localized: "Automatic", comment: "Scan category choice that creates a time-based category."),
                    detail: automaticCategoryName,
                    isSelected: selectedCategory.isEmpty,
                    systemImage: "clock.badge.checkmark"
                ) {
                    selectedCategory = "";
                }
                .accessibilityIdentifier("ivrato.scan-dialog.category.automatic");

                ForEach(model.scanCategories, id: \.self) { category in
                    CategoryFolderButton(
                        title: category,
                        detail: String(localized: "Library category"),
                        isSelected: selectedCategory == category,
                        systemImage: "folder.fill"
                    ) {
                        selectedCategory = category;
                    }
                    .accessibilityIdentifier("ivrato.scan-dialog.category.\(category)");
                }
            }
            .padding(.vertical, 2);
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("ivrato.scan-dialog.category");

        Text("If you leave Automatic selected, Ivrato creates the time-based category shown above.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true);
    }

    ///
    /// Scan Dialog View - Action Control Content.
    ///
    /// - Since: 1.0.0
    ///
    @ViewBuilder
    private var actionControlContent: some View {
        if activeScanTask != nil || model.isWorking {
            HStack(spacing: 12) {
                ProgressView();
                VStack(alignment: .leading, spacing: 3) {
                    Text(isAutomaticScanningEnabled ? "Waiting for a photo…" : "Scanning…")
                        .font(.headline);
                    Text("Keep the scanner connected until review opens.")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                }
                Spacer(minLength: 0);
                Button("Cancel") {
                    isAutomaticScanningEnabled = false;
                    activeScanTask?.cancel();
                };
            }
        } else {
            Button {
                beginSingleScan();
            } label: {
                Label(
                    device.isSimulated ? "Create Demo Scan" : "Start Scan",
                    systemImage: "scanner.fill"
                )
                .frame(maxWidth: .infinity);
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!model.isReady(device) || isAutomaticScanningEnabled)
            .accessibilityIdentifier("ivrato.scan-dialog.start");
        }

        if let errorMessage = model.errorMessage {
            Label(errorMessage, systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.red);
        }
    }

    ///
    /// Scan Dialog View - Automatic Mode Binding.
    ///
    /// Starts and cancels the acquisition loop directly from the toggle action
    /// instead of depending on a later view-change callback.
    ///
    /// - Since: 1.0.0
    ///
    private var automaticModeBinding: Binding<Bool> {
        return Binding(
            get: {
                return isAutomaticScanningEnabled;
            },
            set: { isEnabled in
                isAutomaticScanningEnabled = isEnabled;

                if isEnabled {
                    startAutomaticSession();
                } else {
                    activeScanTask?.cancel();
                }
            }
        );
    }

    ///
    /// Scan Dialog View - Begin Single Scan.
    ///
    /// - Since: 1.0.0
    ///
    private func beginSingleScan() {
        guard activeScanTask == nil,
              model.pendingScan == nil,
              !model.isWorking,
              model.isReady(device) else {
            return;
        }

        let category = selectedCategory.isEmpty ? automaticCategoryName : selectedCategory;
        activeScanTask = Task { @MainActor in
            await model.scan(
                on: device,
                title: scanTitle,
                category: category,
                modeIdentifier: selectedModeIdentifier
            );
            activeScanTask = nil;
        };
    }

    ///
    /// Scan Dialog View - Start Automatic Session.
    ///
    /// Waits for device availability, acquisition completion, and the ordinary
    /// review dismissal before starting the next scan. A failed acquisition
    /// stops the mode instead of retrying hardware in a tight loop.
    ///
    /// - Since: 1.0.0
    ///
    private func startAutomaticSession() {
        guard activeScanTask == nil else {
            return;
        }

        activeScanTask = Task { @MainActor in
            defer {
                activeScanTask = nil;
            }

            while isAutomaticScanningEnabled && !Task.isCancelled {
                if model.pendingScan != nil || model.isWorking {
                    try? await Task.sleep(nanoseconds: 200_000_000);
                    continue;
                }

                guard model.isReady(device) else {
                    try? await Task.sleep(nanoseconds: 750_000_000);
                    continue;
                }

                let category = selectedCategory.isEmpty
                    ? automaticCategoryName
                    : selectedCategory;
                await model.scan(
                    on: device,
                    title: scanTitle,
                    category: category,
                    modeIdentifier: selectedModeIdentifier
                );

                guard !Task.isCancelled else {
                    return;
                }

                guard model.pendingScan != nil else {
                    isAutomaticScanningEnabled = false;
                    return;
                }

                while model.pendingScan != nil
                    && isAutomaticScanningEnabled
                    && !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 200_000_000);
                }

                try? await Task.sleep(nanoseconds: 350_000_000);
            }
        };
    }

    ///
    /// Scan Dialog View - Close Or Stop.
    ///
    /// - Since: 1.0.0
    ///
    private func closeOrStop() {
        if activeScanTask != nil {
            isAutomaticScanningEnabled = false;
            activeScanTask?.cancel();
            return;
        }

        model.closeScanDialog();
        dismiss();
    }

    ///
    /// Scan Dialog View - Readiness Color.
    ///
    /// - Parameter readiness: Device readiness state.
    /// - Returns: Status color.
    ///
    /// - Since: 1.0.0
    ///
    private func readinessColor(_ readiness: DeviceReadinessState) -> Color {
        switch readiness {
            case .unavailable: do {
                return .secondary;
            }

            case .preparing: do {
                return .orange;
            }

            case .ready: do {
                return .green;
            }

            case .failed: do {
                return .red;
            }
        }
    }
}
