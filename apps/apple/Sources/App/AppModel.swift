import Foundation;
import ImageIO;
import IvratoCore;
import SwiftUI;

///
/// Pending Scan.
///
/// Holds one acquisition in memory while the user reviews its crop and chooses
/// which files to keep. No Library record exists until review is complete.
///
/// - Since: 1.0.0
///
internal struct PendingScan: Identifiable, Sendable {
    internal let id: UUID;
    internal let title: String;
    internal let category: String;
    internal let device: DeviceDescriptor;
    internal let result: ScanJobResult;

    ///
    /// Pending Scan - Constructor.
    ///
    /// Gives each acquisition a stable sheet identity while it is reviewed.
    ///
    /// - Since: 1.0.0
    ///
    internal init(
        title: String,
        category: String,
        device: DeviceDescriptor,
        result: ScanJobResult
    ) {
        self.id = UUID();
        self.title = title;
        self.category = category;
        self.device = device;
        self.result = result;
    }
}

///
/// Device Calibration Workflow State.
///
/// Keeps the shared interface aware of preparation and user authorization
/// without exposing device-specific calibration commands.
///
/// - Since: 1.0.0
///
internal enum DeviceCalibrationWorkflowState: Equatable {
    case idle;
    case preparing;
    case waitingForSheet;
    case readyForConfirmation;
    case calibrating;
    case completed;
}

///
/// Device Readiness State.
///
/// Separates physical discovery from a retained adapter session. The app can
/// therefore show a connected device without claiming it is ready when its
/// adapter failed to initialize it.
///
/// - Since: 1.0.0
///
internal enum DeviceReadinessState: Equatable {
    case unavailable;
    case preparing;
    case ready;
    case failed(String);

    ///
    /// Device Readiness State - Label.
    ///
    /// - Since: 1.0.0
    ///
    internal var label: String {
        switch self {
            case .unavailable: do {
                return String(localized: "Unavailable", comment: "Device status.");
            }

            case .preparing: do {
                return String(localized: "Preparing", comment: "Device status while Ivrato connects to the device.");
            }

            case .ready: do {
                return String(localized: "Ready", comment: "Device status.");
            }

            case .failed: do {
                return String(localized: "Needs attention", comment: "Device status after the device failed to connect.");
            }
        }
    }

    ///
    /// Device Readiness State - Symbol.
    ///
    /// - Since: 1.0.0
    ///
    internal var symbol: String {
        switch self {
            case .unavailable: do {
                return "circle";
            }

            case .preparing: do {
                return "clock";
            }

            case .ready: do {
                return "circle.fill";
            }

            case .failed: do {
                return "exclamationmark.triangle.fill";
            }
        }
    }

    ///
    /// Device Readiness State - Failure Message.
    ///
    /// - Since: 1.0.0
    ///
    internal var failureMessage: String? {
        guard case let .failed(message) = self else {
            return nil;
        }

        return message;
    }

    ///
    /// Device Readiness State - Is Failure.
    ///
    /// - Since: 1.0.0
    ///
    internal var isFailure: Bool {
        return failureMessage != nil;
    }
}

///
/// Device Calibration Start Confirmation.
///
/// Holds a prepared adapter operation until the user explicitly starts it.
/// The adapter reaches this gate only after detecting required material.
///
/// - Since: 1.0.0
///
private actor DeviceCalibrationStartConfirmation {
    private var isAuthorized: Bool = false;
    private var continuation: CheckedContinuation<Void, Never>?;

    ///
    /// Device Calibration Start Confirmation - Wait.
    ///
    /// Suspends the adapter until the interface authorizes movement.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func wait() async {
        if isAuthorized {
            return;
        }

        await withCheckedContinuation { continuation in
            self.continuation = continuation;
        };
    }

    ///
    /// Device Calibration Start Confirmation - Authorize.
    ///
    /// Releases the prepared adapter operation exactly once.
    ///
    /// - Since: 1.0.0
    ///
    fileprivate func authorize() {
        guard !isAuthorized else {
            return;
        }

        isAuthorized = true;
        if let continuation {
            continuation.resume();
        }
        continuation = nil;
    }
}

///
/// App Model.
///
/// Connects device-neutral jobs to the native interface and local library.
/// Device adapters own discovery, preparation, and transport validation.
///
/// - Since: 1.0.0
///
@MainActor
internal final class AppModel: ObservableObject {
    @Published internal private(set) var discoveryReport = DeviceDiscoveryReport(devices: [], failures: []);
    @Published internal private(set) var pairedDevices: [DeviceDescriptor] = [];
    @Published internal private(set) var records: [JobRecord] = [];
    @Published internal private(set) var projects: [DesignProject] = [];
    @Published internal private(set) var isDiscoveringDevices: Bool = false;
    @Published internal private(set) var isWorking: Bool = false;
    @Published internal private(set) var statusMessage: String?;
    @Published internal private(set) var errorMessage: String?;
    @Published internal private(set) var libraryErrorMessage: String?;
    @Published internal private(set) var projectsErrorMessage: String?;
    @Published internal private(set) var cloudSyncMessage: String?;
    @Published internal private(set) var scanCategories: [String] = [];
    @Published internal private(set) var deviceReadinessStates: [String: DeviceReadinessState] = [:];
    @Published internal private(set) var calibrationState: DeviceCalibrationWorkflowState = .idle;
    @Published internal private(set) var calibrationRequirements: DeviceCalibrationRequirements?;
    @Published internal var pendingScan: PendingScan?;
    @Published internal var scanDialogDevice: DeviceDescriptor?;
    @Published internal var scanSaveOption: ScanSaveOption = .both {
        didSet {
            userDefaults.set(scanSaveOption.rawValue, forKey: Self.scanSaveOptionKey);
        }
    }
    @Published internal private(set) var isICloudSyncEnabled: Bool = true;
    @Published internal var printTitle: String = String(localized: "Demo label", comment: "Default name for a text-only demo print job.");
    @Published internal var printText: String = String(localized: "Hello from Ivrato", comment: "Default text for a text-only demo print job.");
    @Published internal var scanTitle: String = String(localized: "Photo scan", comment: "Default name for a new scan.");
    @Published internal var selectedScanModeIdentifier: String = "";

    private let registry: DeviceRegistry;
    private let library: JobLibrary;
    private let projectLibrary: ProjectLibrary;
    private let archiveStore: IvratoArchiveStore;
    private let cloudArchiveStore: AppleCloudArchiveStore;
    private let userDefaults: UserDefaults;
    private let isUITesting: Bool;
    private let shouldSeedDemoPrinter: Bool;
    private static let pairedDevicesKey = "ivrato.pairedDevices";
    private static let localArchiveModifiedAtKey = "ivrato.localArchiveModifiedAt";
    private static let scanSaveOptionKey = "ivrato.scanSaveOption";
    private static let scanCategoriesKey = "ivrato.scanCategories";
    private static let iCloudSyncEnabledKey = "ivrato.iCloudSyncEnabled";
    private static let uiTestingDefaultsSuite = "io.cbnventures.ivrato.ui-testing";
    private var activeDiscoveryIncludesUserInitiatedAdapters: Bool = false;
    private var pendingUserInitiatedDiscovery: Bool = false;
    private var refreshingPeriodicAdapterIdentifiers: Set<String> = [];
    private var isSynchronizingCloud: Bool = false;
    private var activeCalibrationDeviceID: String?;
    private var activeCalibrationAdapterIdentifier: String?;
    private var calibrationStartConfirmation: DeviceCalibrationStartConfirmation?;

    ///
    /// App Model - Constructor.
    ///
    /// Registers demo workflows and the physically validated LT-200B adapter.
    /// Bluetooth remains lazy until pairing or a saved printer needs discovery.
    ///
    /// - Since: 1.0.0
    ///
    internal init() {
        let arguments = ProcessInfo.processInfo.arguments;
        let isUITesting = arguments.contains("--ivrato-ui-testing");
        let shouldResetUITesting = arguments.contains("--ivrato-reset-ui-testing");
        let shouldSeedDemoPrinter = arguments.contains("--ivrato-seed-demo-printer");
        let userDefaults: UserDefaults;
        let storageRoot: URL;

        if isUITesting {
            let suiteName = Self.uiTestingDefaultsSuite;
            userDefaults = UserDefaults(suiteName: suiteName) ?? .standard;
            storageRoot = FileManager.default.temporaryDirectory.appendingPathComponent(
                "IvratoUITesting",
                isDirectory: true
            );

            if shouldResetUITesting {
                try? FileManager.default.removeItem(at: storageRoot);
                userDefaults.removePersistentDomain(forName: suiteName);
            }

            self.registry = DeviceRegistry(adapters: [
                SimulatedPrinterAdapter(),
                SimulatedScannerAdapter(),
            ]);
        } else {
            let applicationSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).appendingPathComponent(
                "Library/Application Support",
                isDirectory: true
            );

            userDefaults = .standard;
            storageRoot = applicationSupport.appendingPathComponent("Ivrato", isDirectory: true);
            var adapters: [any DeviceAdapter] = [
                DYMOLetraTagAdapter(),
                SimulatedPrinterAdapter(),
                SimulatedScannerAdapter(),
            ];
            #if os(macOS)
            adapters.insert(PlustekEPhotoZ300Adapter(), at: 1);
            #endif
            self.registry = DeviceRegistry(adapters: adapters);
        }

        let library = JobLibrary(rootURL: storageRoot);
        let projectLibrary = ProjectLibrary(
            rootURL: storageRoot.appendingPathComponent("projects", isDirectory: true)
        );
        self.library = library;
        self.projectLibrary = projectLibrary;
        self.archiveStore = IvratoArchiveStore(
            projectLibrary: projectLibrary,
            jobLibrary: library
        );
        self.cloudArchiveStore = AppleCloudArchiveStore();
        self.userDefaults = userDefaults;
        self.isUITesting = isUITesting;
        self.shouldSeedDemoPrinter = shouldSeedDemoPrinter;
        self.pendingScan = nil;
        self.scanDialogDevice = nil;
        self.scanSaveOption = userDefaults.string(forKey: Self.scanSaveOptionKey)
            .flatMap(ScanSaveOption.init(rawValue:)) ?? .both;
        self.scanCategories = userDefaults.stringArray(forKey: Self.scanCategoriesKey) ?? [];
        self.isICloudSyncEnabled = userDefaults.object(
            forKey: Self.iCloudSyncEnabledKey
        ) as? Bool ?? true;

        if !isICloudSyncEnabled {
            self.cloudSyncMessage = String(localized: "iCloud sync is off.");
        }

        if let savedData = userDefaults.data(forKey: Self.pairedDevicesKey),
           let savedDevices = try? JSONDecoder().decode([DeviceDescriptor].self, from: savedData) {
            self.pairedDevices = savedDevices;
        }
    }

    ///
    /// App Model - Load.
    ///
    /// Discovers available adapters and restores saved jobs.
    /// The app calls this when its root view first appears.
    ///
    /// - Since: 1.0.0
    ///
    internal func load() async {
        let hasPairedPhysicalDevice = pairedDevices.contains { device in
            !device.isSimulated
        };
        await refreshDevices(includeUserInitiatedAdapters: hasPairedPhysicalDevice);
        await seedDemoPrinterIfNeeded();
        await refreshLibrary();
        await refreshProjects();
        await synchronizeCloud();
    }

    ///
    /// App Model - Refresh Devices.
    ///
    /// Updates devices and independent adapter errors together.
    /// A failed future transport will not hide working devices.
    ///
    /// - Since: 1.0.0
    ///
    internal func refreshDevices() async {
        await refreshDevices(includeUserInitiatedAdapters: true);
    }

    ///
    /// App Model - Monitor Paired Devices.
    ///
    /// Refreshes only adapters that explicitly opt into recurring discovery.
    /// Bluetooth advertisements and USB hot plug state update without making
    /// Home depend on a manual refresh. Retained sessions are reconciled only
    /// by the adapter that owns their device-specific transport lifecycle.
    ///
    /// - Since: 1.0.0
    ///
    internal func monitorPairedDevices() async {
        await withTaskGroup(of: Void.self) { group in
            var monitoredAdapterIdentifiers: Set<String> = [];

            while !Task.isCancelled {
                let intervals = registry.periodicDiscoveryIntervals(
                    for: pairedDevices
                );

                for (adapterIdentifier, intervalSeconds) in intervals
                    where !monitoredAdapterIdentifiers.contains(adapterIdentifier) {
                    monitoredAdapterIdentifiers.insert(adapterIdentifier);
                    group.addTask { [weak self] in
                        await self?.monitorPairedDevices(
                            adapterIdentifier: adapterIdentifier,
                            intervalSeconds: intervalSeconds
                        );
                    };
                }

                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000);
                } catch {
                    break;
                }
            }

            group.cancelAll();
        }
    }

    ///
    /// App Model - Monitor One Paired Adapter.
    ///
    /// Gives every transport an independent loop. A four-second Bluetooth
    /// advertisement scan therefore cannot postpone a USB removal update.
    ///
    /// - Parameters:
    ///   - adapterIdentifier: Adapter family to refresh.
    ///   - intervalSeconds: Adapter-declared delay between completed probes.
    ///
    /// - Since: 1.0.0
    ///
    private func monitorPairedDevices(
        adapterIdentifier: String,
        intervalSeconds: Double
    ) async {
        let boundedIntervalSeconds = max(0.25, intervalSeconds);
        let intervalNanoseconds = UInt64(
            boundedIntervalSeconds * 1_000_000_000
        );

        while !Task.isCancelled {
            await refreshPairedDevicesPeriodically(
                adapterIdentifier: adapterIdentifier
            );

            do {
                try await Task.sleep(nanoseconds: intervalNanoseconds);
            } catch {
                return;
            }
        }
    }

    ///
    /// App Model - Pair Device.
    ///
    /// Adds a discovered device to the user's local device list. The adapter
    /// has already established that the device is currently discoverable.
    ///
    /// - Since: 1.0.0
    ///
    internal func pairDevice(_ device: DeviceDescriptor) async {
        guard isAvailable(device), !isPaired(device) else {
            return;
        }

        pairedDevices.append(device);
        savePairedDevices();
        await activateManagedDeviceIfNeeded(device);
    }

    ///
    /// App Model - Forget Device.
    ///
    /// Removes a saved association without changing the adapter or jobs.
    /// The device can be added again from discovery at any time.
    ///
    /// - Returns: Whether the device session closed and pairing was removed.
    ///
    /// - Since: 1.0.0
    ///
    @discardableResult
    internal func forgetDevice(_ device: DeviceDescriptor) async -> Bool {
        do {
            try await registry.deactivate(device);
        } catch {
            errorMessage = error.localizedDescription;
            return false;
        }

        pairedDevices.removeAll { pairedDevice in
            pairedDevice.id == device.id && pairedDevice.adapterIdentifier == device.adapterIdentifier
        };
        deviceReadinessStates.removeValue(forKey: deviceReadinessKey(for: device));
        savePairedDevices();
        return true;
    }

    ///
    /// App Model - Shutdown.
    ///
    /// Returns application-lifetime devices to their adapter-defined idle
    /// state before the native process releases its transports.
    ///
    /// - Since: 1.0.0
    ///
    internal func shutdown() async {
        for device in pairedDevices where registry.sessionPolicy(for: device) == .whileApplicationRuns {
            do {
                try await registry.deactivate(device);
                deviceReadinessStates[deviceReadinessKey(for: device)] = .unavailable;
            } catch {
                deviceReadinessStates[deviceReadinessKey(for: device)] = .failed(
                    error.localizedDescription
                );
                errorMessage = error.localizedDescription;
            }
        }
    }

    ///
    /// App Model - Is Paired.
    ///
    /// Matches both adapter and device identity so two adapters cannot claim
    /// the same saved device entry by sharing an identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal func isPaired(_ device: DeviceDescriptor) -> Bool {
        return pairedDevices.contains { pairedDevice in
            pairedDevice.id == device.id && pairedDevice.adapterIdentifier == device.adapterIdentifier
        };
    }

    ///
    /// App Model - Is Available.
    ///
    /// A saved device stays listed while absent, but its actions require a
    /// fresh discovery result from the responsible adapter.
    ///
    /// - Since: 1.0.0
    ///
    internal func isAvailable(_ device: DeviceDescriptor) -> Bool {
        return discoveryReport.devices.contains { discoveredDevice in
            discoveredDevice.id == device.id && discoveredDevice.adapterIdentifier == device.adapterIdentifier
        };
    }

    ///
    /// App Model - Device Readiness.
    ///
    /// On-demand adapters are ready when discovery finds them. Retained
    /// adapters become ready only after their activation completes.
    ///
    /// - Parameter device: Device whose state is requested.
    /// - Returns: Device readiness state.
    ///
    /// - Since: 1.0.0
    ///
    internal func deviceReadiness(
        for device: DeviceDescriptor
    ) -> DeviceReadinessState {
        guard isAvailable(device) else {
            return .unavailable;
        }

        guard registry.sessionPolicy(for: device) == .whileApplicationRuns else {
            return .ready;
        }

        return deviceReadinessStates[deviceReadinessKey(for: device)] ?? .preparing;
    }

    ///
    /// App Model - Is Ready.
    ///
    /// - Parameter device: Device whose actions require readiness.
    /// - Returns: Whether device operations may begin.
    ///
    /// - Since: 1.0.0
    ///
    internal func isReady(_ device: DeviceDescriptor) -> Bool {
        return deviceReadiness(for: device) == .ready;
    }

    ///
    /// App Model - Print Ready Devices.
    ///
    /// Uses current adapter discovery for device-defined print areas. Saved
    /// pairing data may predate print-area support and cannot define sizes.
    ///
    /// - Since: 1.0.0
    ///
    internal var printReadyDevices: [DeviceDescriptor] {
        return discoveryReport.devices.filter { device in
            isPaired(device)
                && isReady(device)
                && device.capabilities.contains(.printing)
                && !device.printAreas.isEmpty
        };
    }

    ///
    /// App Model - Available Scanners.
    ///
    /// Supplies Home with paired scanners that are present in the latest
    /// discovery report. Each descriptor carries its own resolution choices.
    ///
    /// - Since: 1.0.0
    ///
    internal var availableScanners: [DeviceDescriptor] {
        return discoveryReport.devices.filter { device in
            isPaired(device)
                && isReady(device)
                && device.capabilities.contains(.scanning);
        };
    }

    ///
    /// App Model - Available Devices.
    ///
    /// Supplies Home with currently present paired printers and scanners.
    /// Other future device capabilities remain outside this workspace summary.
    ///
    /// - Since: 1.0.0
    ///
    internal var availableDevices: [DeviceDescriptor] {
        return discoveryReport.devices.filter { device in
            return isPaired(device)
                && (device.capabilities.contains(.printing)
                    || device.capabilities.contains(.scanning));
        };
    }

    ///
    /// App Model - Paired Scanners.
    ///
    /// Includes temporarily unavailable scanners so Home can explain why a
    /// previously added device cannot begin a session yet.
    ///
    /// - Since: 1.0.0
    ///
    internal var pairedScanners: [DeviceDescriptor] {
        return pairedDevices.filter { device in
            device.capabilities.contains(.scanning);
        };
    }

    ///
    /// App Model - Print Area.
    ///
    /// Resolves a saved design against a freshly discovered device and its
    /// declared area. Older and stale designs remain editable but cannot print.
    ///
    /// - Since: 1.0.0
    ///
    internal func printArea(for project: DesignProject, on device: DeviceDescriptor) -> PrintArea? {
        guard project.targetDeviceID == device.id,
              project.targetAdapterIdentifier == device.adapterIdentifier,
              let printAreaID = project.printAreaID,
              let area = device.printAreas.first(where: { $0.id == printAreaID }),
              area.supports(
                widthMillimeters: project.canvasWidthMillimeters,
                heightMillimeters: project.canvasHeightMillimeters
              ) else {
            return nil;
        }

        return area;
    }

    ///
    /// App Model - Refresh Library.
    ///
    /// Restores completed jobs from the app's local files.
    /// Storage errors appear as a message in the Library view.
    ///
    /// - Since: 1.0.0
    ///
    internal func refreshLibrary() async {
        do {
            records = try await library.records();
            mergeScanCategories(from: records);
            libraryErrorMessage = nil;
        } catch {
            libraryErrorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Rename Library Item.
    ///
    /// Changes only the saved title and refreshes gallery metadata.
    /// The completed artifact remains byte-for-byte unchanged.
    ///
    /// - Since: 1.0.0
    ///
    internal func renameLibraryItem(_ record: JobRecord, to title: String) async throws -> JobRecord {
        let renamedRecord = try await library.rename(record, to: title);
        await refreshLibrary();
        recordLocalArchiveMutation();

        return renamedRecord;
    }

    ///
    /// App Model - Delete Library Item.
    ///
    /// Removes a completed job and its local files after the detail view
    /// confirms the user's choice, then updates the gallery.
    ///
    /// - Since: 1.0.0
    ///
    internal func deleteLibraryItem(_ record: JobRecord) async throws {
        try await library.delete(record);
        await refreshLibrary();
        recordLocalArchiveMutation();
    }

    ///
    /// App Model - Create Editable Copy.
    ///
    /// Restores a captured design when available. Older prints become a new
    /// image or text design while the completed job stays unchanged.
    ///
    /// - Since: 1.0.0
    ///
    internal func createEditableCopy(of record: JobRecord) async throws -> DesignProject {
        guard record.kind == .printing else {
            throw DeviceOperationError.unsupportedCapability;
        }

        let copyTitle = String(
            localized: "\(record.title) copy",
            comment: "Name for an editable copy of a Library item. The placeholder is the original name."
        );

        if let sourceProject = record.sourceProject {
            let sourceImageData = try await library.sourceImageData(for: record);

            if sourceProject.imageFilename != nil && sourceImageData == nil {
                throw CocoaError(.fileNoSuchFile);
            }

            let sourceImageExtension = record.sourceImageFilename.map { sourceImageFilename in
                URL(fileURLWithPath: sourceImageFilename).pathExtension
            };
            let copy = DesignProject(
                title: copyTitle,
                category: sourceProject.category,
                canvasWidthMillimeters: sourceProject.canvasWidthMillimeters,
                canvasHeightMillimeters: sourceProject.canvasHeightMillimeters,
                targetDeviceID: sourceProject.targetDeviceID,
                targetAdapterIdentifier: sourceProject.targetAdapterIdentifier,
                printAreaID: sourceProject.printAreaID,
                text: sourceProject.text,
                fontSize: sourceProject.fontSize,
                fontFamily: sourceProject.fontFamily,
                textAlignment: sourceProject.textAlignment,
                textColor: sourceProject.textColor,
                backgroundColor: sourceProject.backgroundColor,
                mediaOptionID: sourceProject.mediaOptionID
            );

            return try await saveProject(
                copy,
                importedImageData: sourceImageData,
                imageExtension: sourceImageExtension
            );
        }

        let artifactData = try await library.artifactData(for: record);

        if record.artifactFilename.lowercased().hasSuffix(".txt") {
            guard let text = String(data: artifactData, encoding: .utf8) else {
                throw CocoaError(.fileReadCorruptFile);
            }

            let copy = DesignProject(
                title: copyTitle,
                category: .custom,
                canvasWidthMillimeters: 100,
                canvasHeightMillimeters: 100,
                text: text
            );

            return try await saveProject(copy, importedImageData: nil, imageExtension: nil);
        }

        guard let source = CGImageSourceCreateWithData(artifactData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw CocoaError(.fileReadCorruptFile);
        }

        let imageAspect = Double(image.width) / Double(image.height);
        let inferredWidth = (imageAspect >= 1) ? 100.0 : max(10.0, 100.0 * imageAspect);
        let inferredHeight = (imageAspect >= 1) ? max(10.0, 100.0 / imageAspect) : 100.0;
        let copy = DesignProject(
            title: copyTitle,
            category: record.designCategory ?? .image,
            canvasWidthMillimeters: record.canvasWidthMillimeters ?? inferredWidth,
            canvasHeightMillimeters: record.canvasHeightMillimeters ?? inferredHeight
        );
        let imageExtension = URL(fileURLWithPath: record.artifactFilename).pathExtension;

        return try await saveProject(
            copy,
            importedImageData: artifactData,
            imageExtension: imageExtension
        );
    }

    ///
    /// App Model - Refresh Projects.
    ///
    /// Loads editable designs separately from completed device jobs.
    /// An error appears in Create without hiding the Devices view.
    ///
    /// - Since: 1.0.0
    ///
    internal func refreshProjects() async {
        do {
            projects = try await projectLibrary.projects();
            projectsErrorMessage = nil;
        } catch {
            projectsErrorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Save Project.
    ///
    /// Persists editor values and an optional newly imported image.
    /// The saved design immediately becomes available in Create.
    ///
    /// - Since: 1.0.0
    ///
    internal func saveProject(
        _ project: DesignProject,
        importedImageData: Data?,
        imageExtension: String?
    ) async throws -> DesignProject {
        let savedProject = try await projectLibrary.save(
            project,
            importedImageData: importedImageData,
            imageExtension: imageExtension
        );
        await refreshProjects();
        recordLocalArchiveMutation();

        return savedProject;
    }

    ///
    /// App Model - Delete Project.
    ///
    /// Removes an editable design and refreshes Create immediately.
    /// Completed Library artifacts remain unchanged.
    ///
    /// - Parameter project: Editable design to remove.
    ///
    /// - Since: 1.0.0
    ///
    internal func deleteProject(_ project: DesignProject) async throws {
        try await projectLibrary.delete(project);
        await refreshProjects();
        recordLocalArchiveMutation();
    }

    ///
    /// App Model - Project Image Data.
    ///
    /// Restores the original imported image for the editor preview.
    /// The project metadata remains small and editable.
    ///
    /// - Since: 1.0.0
    ///
    internal func projectImageData(for project: DesignProject) async throws -> Data? {
        return try await projectLibrary.imageData(for: project);
    }

    ///
    /// App Model - Prepare Print Design.
    ///
    /// Sends a rendered canvas through its selected adapter before preview.
    /// Returned pixels are the exact artifact later submitted and preserved.
    ///
    /// - Parameters:
    ///   - project: Editable design with a device-defined print area.
    ///   - renderedImageData: Device-neutral rendered PNG.
    ///   - device: Selected printer descriptor.
    /// - Returns: Adapter-prepared print artifact.
    /// - Throws: A print-area, routing, or preparation error.
    ///
    /// - Since: 1.0.0
    ///
    internal func preparePrintDesign(
        project: DesignProject,
        renderedImageData: Data,
        on device: DeviceDescriptor
    ) async throws -> PrintJobPreparation {
        guard let currentDevice = printReadyDevices.first(where: { currentDevice in
            currentDevice.id == device.id
                && currentDevice.adapterIdentifier == device.adapterIdentifier
        }), printArea(for: project, on: currentDevice) != nil else {
            throw DeviceOperationError.unsupportedPrintArea;
        }

        let request = makePrintRequest(project: project, imageData: renderedImageData);

        return try await registry.preparePrint(request, on: currentDevice);
    }

    ///
    /// App Model - Print.
    ///
    /// Runs the selected adapter and saves the submitted text afterward.
    /// The status clearly identifies this as a demonstration job.
    ///
    /// - Parameter device: Selected destination device.
    ///
    /// - Since: 1.0.0
    ///
    internal func print(on device: DeviceDescriptor) async {
        guard isPaired(device), isReady(device) else {
            statusMessage = nil;
            errorMessage = deviceReadinessError(
                for: device,
                unavailableMessage: "Add this device to Ivrato before printing."
            );
            return;
        }

        guard !isWorking else {
            return;
        }

        isWorking = true;
        errorMessage = nil;
        statusMessage = String(localized: "Running demo print…");
        defer {
            isWorking = false;
        }

        let request = PrintJobRequest(
            title: printTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? String(localized: "Demo label") : printTitle,
            text: printText
        );

        do {
            try await registry.print(request, on: device);
            _ = try await library.savePrint(request, device: device);
            await refreshLibrary();
            recordLocalArchiveMutation();
            statusMessage = String(localized: "Demo print saved to Library.");
        } catch {
            statusMessage = nil;
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Print Design.
    ///
    /// Sends the PNG shown in print preview through the selected adapter.
    /// Library preserves those same bytes as the completed print artifact.
    ///
    /// - Since: 1.0.0
    ///
    internal func printDesign(
        project: DesignProject,
        renderedImageData: Data,
        sourceImageData: Data?,
        sourceImageExtension: String?,
        on device: DeviceDescriptor
    ) async {
        guard isPaired(device), isReady(device) else {
            statusMessage = nil;
            errorMessage = deviceReadinessError(
                for: device,
                unavailableMessage: "Add this device to Ivrato before printing."
            );
            return;
        }

        guard let currentDevice = printReadyDevices.first(where: { currentDevice in
            currentDevice.id == device.id
                && currentDevice.adapterIdentifier == device.adapterIdentifier
        }), printArea(for: project, on: currentDevice) != nil else {
            statusMessage = nil;
            errorMessage = String(localized: "Choose one of this printer's output areas in Print Preview before printing.");
            return;
        }

        guard !isWorking else {
            return;
        }

        isWorking = true;
        errorMessage = nil;
        statusMessage = device.isSimulated ? String(localized: "Running demo print…") : String(localized: "Printing label…");
        defer {
            isWorking = false;
        }

        let request = makePrintRequest(project: project, imageData: renderedImageData);

        do {
            try await registry.print(request, on: currentDevice);
            _ = try await library.savePrint(
                request,
                device: currentDevice,
                sourceProject: project,
                sourceImageData: sourceImageData,
                sourceImageExtension: sourceImageExtension
            );
            await refreshLibrary();
            recordLocalArchiveMutation();
            statusMessage = device.isSimulated
                ? String(localized: "Demo design print saved to Library.")
                : String(localized: "Design print saved to Library.");
        } catch {
            statusMessage = nil;
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Scan.
    ///
    /// Acquires an image and opens review before writing a Library record.
    /// Scanner adapters do not choose whether the original or crop is kept.
    ///
    /// - Parameter device: Selected source device.
    ///
    /// - Since: 1.0.0
    ///
    internal func scan(on device: DeviceDescriptor) async {
        await scan(
            on: device,
            title: scanTitle,
            category: nil,
            modeIdentifier: selectedScanModeIdentifier
        );
    }

    ///
    /// App Model - Scan With Session Choices.
    ///
    /// Acquires one image using only settings declared by the current device.
    /// Category fallback is resolved before acquisition, then persisted only
    /// after the scanner returns an image successfully.
    ///
    /// - Parameters:
    ///   - device: Selected source device.
    ///   - title: User-facing Library item name.
    ///   - category: Existing or newly entered Library category.
    ///   - modeIdentifier: Adapter-declared resolution identifier.
    ///
    /// - Since: 1.0.0
    ///
    internal func scan(
        on device: DeviceDescriptor,
        title: String,
        category: String?,
        modeIdentifier: String?
    ) async {
        guard isPaired(device), isReady(device) else {
            statusMessage = nil;
            errorMessage = deviceReadinessError(
                for: device,
                unavailableMessage: "Add this device to Ivrato before scanning."
            );
            return;
        }

        guard !isWorking else {
            return;
        }

        isWorking = true;
        errorMessage = nil;
        statusMessage = device.isSimulated ? String(localized: "Creating demo scan…") : String(localized: "Scanning…");
        defer {
            isWorking = false;
        }

        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines);
        let resolvedTitle = trimmedTitle.isEmpty ? String(localized: "Photo scan", comment: "Default name for a new scan.") : trimmedTitle;
        let resolvedCategory = normalizedScanCategory(category);

        do {
            guard let currentDevice = discoveryReport.devices.first(where: { discoveredDevice in
                discoveredDevice.id == device.id
                    && discoveredDevice.adapterIdentifier == device.adapterIdentifier
            }) else {
                throw DeviceOperationError.unknownDevice;
            }

            let selectedModeIdentifier = currentDevice.scanModes.first(where: { mode in
                mode.id == modeIdentifier
            })?.id ?? currentDevice.scanModes.first?.id;
            let result = try await registry.scan(
                ScanJobRequest(modeIdentifier: selectedModeIdentifier),
                on: currentDevice
            );
            let savedCategory = createScanCategory(named: resolvedCategory) ?? resolvedCategory;
            pendingScan = PendingScan(
                title: resolvedTitle,
                category: savedCategory,
                device: currentDevice,
                result: result
            );
            statusMessage = String(localized: "Scan complete. Review what Ivrato should keep.");
        } catch is CancellationError {
            statusMessage = nil;
        } catch {
            statusMessage = nil;
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Prepare Scan Controls.
    ///
    /// Keeps the current selection when the device declares it and otherwise
    /// chooses the adapter's first mode as the visible default.
    ///
    /// - Parameter device: Scanner whose controls are opening.
    ///
    /// - Since: 1.0.0
    ///
    internal func prepareScanControls(for device: DeviceDescriptor) {
        guard !device.scanModes.isEmpty else {
            selectedScanModeIdentifier = "";
            return;
        }

        guard !device.scanModes.contains(where: { mode in
            mode.id == selectedScanModeIdentifier
        }) else {
            return;
        }

        selectedScanModeIdentifier = device.scanModes[0].id;
    }

    ///
    /// App Model - Open Scan Dialog.
    ///
    /// Resolves current discovery metadata before presenting the shared scan
    /// workflow from Home or Device Details.
    ///
    /// - Parameter device: Scanner selected by the user.
    ///
    /// - Since: 1.0.0
    ///
    internal func openScanDialog(for device: DeviceDescriptor) {
        guard isReady(device) else {
            errorMessage = deviceReadinessError(
                for: device,
                unavailableMessage: "This scanner is unavailable."
            );
            return;
        }

        scanDialogDevice = discoveryReport.devices.first { discoveredDevice in
            discoveredDevice.id == device.id
                && discoveredDevice.adapterIdentifier == device.adapterIdentifier;
        } ?? device;
    }

    ///
    /// App Model - Close Scan Dialog.
    ///
    /// Clears the presentation only when no acquired image is awaiting review.
    ///
    /// - Since: 1.0.0
    ///
    internal func closeScanDialog() {
        guard pendingScan == nil else {
            return;
        }

        scanDialogDevice = nil;
    }

    ///
    /// App Model - Create Scan Category.
    ///
    /// Stores a normalized unique name and returns the canonical spelling.
    /// Empty input is ignored so the scan workflow can use its time fallback.
    ///
    /// - Parameter name: User-entered category name.
    /// - Returns: Stored category, or nil for empty input.
    ///
    /// - Since: 1.0.0
    ///
    @discardableResult
    internal func createScanCategory(named name: String) -> String? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines);

        guard !trimmedName.isEmpty else {
            return nil;
        }

        if let existingCategory = scanCategories.first(where: { category in
            category.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame;
        }) {
            return existingCategory;
        }

        scanCategories.append(trimmedName);
        scanCategories.sort { left, right in
            left.localizedCaseInsensitiveCompare(right) == .orderedAscending;
        }
        saveScanCategories();

        return trimmedName;
    }

    ///
    /// App Model - Default Scan Category Name.
    ///
    /// Produces the visible fallback used when a scan session has no category.
    /// The date parameter keeps the behavior deterministic in tests.
    ///
    /// - Parameter date: Session start time.
    /// - Returns: Localized time-based category name.
    ///
    /// - Since: 1.0.0
    ///
    internal func defaultScanCategoryName(at date: Date = Date()) -> String {
        return String(
            localized: "Scans — \(date.formatted(date: .abbreviated, time: .shortened))",
            comment: "Default Library category name for scans. The placeholder is the date and time."
        );
    }

    ///
    /// App Model - Calibration State.
    ///
    /// Returns active workflow state only for the device that owns it.
    /// Other device details remain idle while one calibration is prepared.
    ///
    /// - Parameter device: Device whose calibration state is requested.
    /// - Returns: Device-specific shared workflow state.
    ///
    /// - Since: 1.0.0
    ///
    internal func calibrationState(
        for device: DeviceDescriptor
    ) -> DeviceCalibrationWorkflowState {
        guard activeCalibrationDeviceID == device.id,
              activeCalibrationAdapterIdentifier == device.adapterIdentifier else {
            return .idle;
        }

        return calibrationState;
    }

    ///
    /// App Model - Calibration Requirements.
    ///
    /// Returns prepared materials only to the active device detail.
    ///
    /// - Parameter device: Device whose requirements are requested.
    /// - Returns: Device-neutral materials, when prepared.
    ///
    /// - Since: 1.0.0
    ///
    internal func calibrationRequirements(
        for device: DeviceDescriptor
    ) -> DeviceCalibrationRequirements? {
        guard activeCalibrationDeviceID == device.id,
              activeCalibrationAdapterIdentifier == device.adapterIdentifier else {
            return nil;
        }

        return calibrationRequirements;
    }

    ///
    /// App Model - Calibrate.
    ///
    /// Prepares a capability-owned calibration and waits after material
    /// detection until the user explicitly authorizes physical movement.
    ///
    /// - Parameter device: Device to calibrate.
    ///
    /// - Since: 1.0.0
    ///
    internal func calibrate(on device: DeviceDescriptor) async {
        guard isPaired(device), isReady(device) else {
            statusMessage = nil;
            errorMessage = deviceReadinessError(
                for: device,
                unavailableMessage: "Add this device to Ivrato before calibrating."
            );
            return;
        }

        guard device.capabilities.contains(.calibration) else {
            statusMessage = nil;
            errorMessage = String(localized: "This device does not support calibration.");
            return;
        }

        guard !isWorking else {
            return;
        }

        isWorking = true;
        activeCalibrationDeviceID = device.id;
        activeCalibrationAdapterIdentifier = device.adapterIdentifier;
        calibrationState = .preparing;
        calibrationRequirements = nil;
        errorMessage = nil;
        statusMessage = String(localized: "Preparing calibration…");
        defer {
            isWorking = false;
            calibrationStartConfirmation = nil;
        }

        do {
            calibrationRequirements = try await registry.calibrationRequirements(on: device);
            calibrationState = .waitingForSheet;
            statusMessage = String(localized: "Waiting for the calibration sheet…");

            let startConfirmation = DeviceCalibrationStartConfirmation();
            calibrationStartConfirmation = startConfirmation;
            _ = try await registry.calibrate(
                on: device,
                awaitStartAuthorization: { [weak self] in
                    guard let self else {
                        throw CancellationError();
                    }

                    await self.markCalibrationReady(for: device);
                    await startConfirmation.wait();
                }
            );

            calibrationState = .completed;
            statusMessage = String(localized: "Calibration complete.");
        } catch {
            calibrationState = .idle;
            statusMessage = nil;
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Confirm Calibration Start.
    ///
    /// Releases the active adapter only after its sheet-detected state is
    /// visible and the user chooses Start Calibration.
    ///
    /// - Parameter device: Device awaiting user confirmation.
    ///
    /// - Since: 1.0.0
    ///
    internal func confirmCalibrationStart(on device: DeviceDescriptor) async {
        guard calibrationState(for: device) == .readyForConfirmation,
              let calibrationStartConfirmation else {
            return;
        }

        calibrationState = .calibrating;
        statusMessage = String(localized: "Calibrating…");
        await calibrationStartConfirmation.authorize();
    }

    ///
    /// App Model - Save Pending Scan.
    ///
    /// Commits only the files selected by the global scan save option after the
    /// user has reviewed the detected crop. This applies to every scanner.
    ///
    /// - Since: 1.0.0
    ///
    internal func savePendingScan(
        _ scan: PendingScan,
        settings: ScanEditSettings,
        croppedImageData: Data?
    ) async throws {
        guard pendingScan?.id == scan.id else {
            throw DeviceOperationError.unknownDevice;
        }

        _ = try await library.saveScan(
            scan.result,
            title: scan.title,
            device: scan.device,
            saveOption: scanSaveOption,
            croppedImageData: croppedImageData,
            editSettings: settings,
            category: scan.category
        );
        pendingScan = nil;
        await refreshLibrary();
        recordLocalArchiveMutation();
        statusMessage = String(localized: "Scan saved to Library.");
    }

    ///
    /// App Model - Discard Pending Scan.
    ///
    /// Drops the in-memory acquisition without creating Library files.
    ///
    /// - Since: 1.0.0
    ///
    internal func discardPendingScan(_ scan: PendingScan) {
        guard pendingScan?.id == scan.id else {
            return;
        }

        pendingScan = nil;
        statusMessage = String(localized: "Scan discarded.");
    }

    ///
    /// App Model - Artifact.
    ///
    /// Loads original bytes and a shareable file URL for a saved job.
    /// The Library detail view calls this when a record opens.
    ///
    /// - Parameter record: Job to preview or export.
    /// - Returns: Original data and its local URL.
    /// - Throws: A local file error.
    ///
    /// - Since: 1.0.0
    ///
    internal func artifact(for record: JobRecord) async throws -> (Data, URL) {
        let data = try await library.artifactData(for: record);
        let url = await library.artifactURL(for: record);

        return (data, url);
    }

    ///
    /// App Model - Library Preview Data.
    ///
    /// Shows a reviewed crop by default when a scan retains both versions.
    /// Export and scan review continue to load the untouched artifact above.
    ///
    /// - Parameter record: Job represented in Library.
    /// - Returns: Preferred gallery and detail-preview bytes.
    /// - Throws: A local file error.
    ///
    /// - Since: 1.0.0
    ///
    internal func libraryPreviewData(for record: JobRecord) async throws -> Data {
        return try await library.previewArtifactData(for: record);
    }

    ///
    /// App Model - Scan Review State.
    ///
    /// Loads saved adjustments and any edited copy for the review screen.
    /// The original scan continues to come from the artifact method.
    ///
    /// - Since: 1.0.0
    ///
    internal func scanReviewState(for record: JobRecord) async throws -> (ScanEditSettings, URL?) {
        let settings = try await library.scanEditSettings(for: record);
        let editedURL = await library.editedScanURL(for: record);

        return (settings, editedURL);
    }

    ///
    /// App Model - Save Scan Edit.
    ///
    /// Stores the rendered copy and settings without changing the original.
    /// The review screen renders the image before calling this method.
    ///
    /// - Since: 1.0.0
    ///
    internal func saveScanEdit(
        for record: JobRecord,
        settings: ScanEditSettings,
        editedImageData: Data
    ) async throws -> URL {
        let url = try await library.saveScanEdit(
            for: record,
            settings: settings,
            editedImageData: editedImageData
        );
        recordLocalArchiveMutation();

        return url;
    }

    ///
    /// App Model - Export Archive Data.
    ///
    /// Captures editable templates and completed jobs in the same portable
    /// representation used by Android and private iCloud sync.
    ///
    /// - Since: 1.0.0
    ///
    internal func exportArchiveData() async throws -> Data {
        return try await archiveStore.exportData();
    }

    ///
    /// App Model - Import Archive Data.
    ///
    /// Merges a user-selected document, refreshes both galleries, and schedules
    /// the merged result for private iCloud synchronization.
    ///
    /// - Since: 1.0.0
    ///
    internal func importArchiveData(_ data: Data) async throws {
        try await archiveStore.importData(data, mode: .merge);
        await refreshLibrary();
        await refreshProjects();
        recordLocalArchiveMutation();
    }

    ///
    /// App Model - Set iCloud Sync Enabled.
    ///
    /// Persists the user's choice. Enabling sync immediately reconciles the
    /// local archive; disabling it leaves local files and the remote snapshot
    /// unchanged and stops future automatic CloudKit access.
    ///
    /// - Parameter isEnabled: Whether private iCloud Library sync is enabled.
    ///
    /// - Since: 1.0.0
    ///
    internal func setICloudSyncEnabled(_ isEnabled: Bool) async {
        guard isICloudSyncEnabled != isEnabled else {
            return;
        }

        isICloudSyncEnabled = isEnabled;
        userDefaults.set(isEnabled, forKey: Self.iCloudSyncEnabledKey);

        guard isEnabled else {
            cloudSyncMessage = String(localized: "iCloud sync is off.");
            return;
        }

        cloudSyncMessage = String(localized: "Checking iCloud…");
        await synchronizeCloud();
    }

    ///
    /// App Model - Clear Status.
    ///
    /// Removes messages from an earlier device operation.
    /// Each device detail starts with a clean job status.
    ///
    /// - Since: 1.0.0
    ///
    internal func clearStatus() {
        statusMessage = nil;
        errorMessage = nil;
    }

    ///
    /// App Model - Mark Calibration Ready.
    ///
    /// Transitions the active workflow only after the adapter has detected and
    /// stabilized its required material without moving it.
    ///
    /// - Parameter device: Device whose adapter reached the authorization gate.
    ///
    /// - Since: 1.0.0
    ///
    private func markCalibrationReady(for device: DeviceDescriptor) {
        guard activeCalibrationDeviceID == device.id,
              activeCalibrationAdapterIdentifier == device.adapterIdentifier,
              calibrationState == .waitingForSheet else {
            return;
        }

        calibrationState = .readyForConfirmation;
        statusMessage = String(localized: "Calibration sheet detected. Choose Start Calibration when ready.");
    }

    ///
    /// App Model - Save Paired Devices.
    ///
    /// Persists the local list so a paired device remains visible after
    /// relaunch, including when it is temporarily unavailable.
    ///
    /// - Since: 1.0.0
    ///
    private func savePairedDevices() {
        guard let savedData = try? JSONEncoder().encode(pairedDevices) else {
            return;
        }

        userDefaults.set(savedData, forKey: Self.pairedDevicesKey);
    }

    ///
    /// App Model - Record Local Archive Mutation.
    ///
    /// Marks edits, imports, prints, and scans with a comparable timestamp, then
    /// starts a best-effort private iCloud synchronization.
    ///
    /// - Since: 1.0.0
    ///
    private func recordLocalArchiveMutation() {
        userDefaults.set(Date(), forKey: Self.localArchiveModifiedAtKey);

        guard isICloudSyncEnabled else {
            return;
        }

        Task {
            await synchronizeCloud();
        }
    }

    ///
    /// App Model - Synchronize Cloud.
    ///
    /// Applies the newer complete snapshot by modification time. Local storage
    /// remains authoritative while iCloud is unavailable and retries later.
    ///
    /// - Since: 1.0.0
    ///
    private func synchronizeCloud() async {
        guard isICloudSyncEnabled else {
            cloudSyncMessage = String(localized: "iCloud sync is off.");
            return;
        }

        guard !isSynchronizingCloud else {
            return;
        }

        guard !isUITesting,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return;
        }

        isSynchronizingCloud = true;
        defer {
            isSynchronizingCloud = false;
        }

        do {
            let localData = try await archiveStore.exportData();
            let inferredModificationDates = projects.map { project in
                project.updatedAt;
            } + records.map { record in
                record.createdAt;
            };
            let inferredModifiedAt = inferredModificationDates.max() ?? Date.distantPast;
            let storedModifiedAt = userDefaults.object(
                forKey: Self.localArchiveModifiedAtKey
            ) as? Date;
            let localModifiedAt = storedModifiedAt ?? inferredModifiedAt;
            let remoteSnapshot = try await cloudArchiveStore.fetch();

            if let remoteSnapshot = remoteSnapshot,
               remoteSnapshot.modifiedAt > localModifiedAt {
                try await archiveStore.importData(remoteSnapshot.data, mode: .replace);
                await refreshLibrary();
                await refreshProjects();
                userDefaults.set(
                    remoteSnapshot.modifiedAt,
                    forKey: Self.localArchiveModifiedAtKey
                );
                cloudSyncMessage = String(localized: "Synced from iCloud.");
                return;
            }

            if remoteSnapshot == nil
                || localModifiedAt > (remoteSnapshot?.modifiedAt ?? Date.distantPast) {
                let uploadModifiedAt = localModifiedAt == Date.distantPast
                    ? Date()
                    : localModifiedAt;
                try await cloudArchiveStore.save(
                    data: localData,
                    modifiedAt: uploadModifiedAt
                );
                userDefaults.set(
                    uploadModifiedAt,
                    forKey: Self.localArchiveModifiedAtKey
                );
                cloudSyncMessage = String(localized: "Saved to iCloud.");
                return;
            }

            cloudSyncMessage = String(localized: "iCloud is up to date.");
        } catch {
            cloudSyncMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Seed Demo Printer If Needed.
    ///
    /// Pairs the deterministic simulated printer for end-to-end editor tests.
    /// Production launches still require the ordinary pairing interaction.
    ///
    /// - Since: 1.0.0
    ///
    private func seedDemoPrinterIfNeeded() async {
        guard isUITesting, shouldSeedDemoPrinter else {
            return;
        }

        guard let demoPrinter = discoveryReport.devices.first(where: { device in
            device.adapterIdentifier == "ivrato.simulated.printer"
                && device.capabilities.contains(.printing)
        }) else {
            return;
        }

        await pairDevice(demoPrinter);
    }

    ///
    /// App Model - Refresh Devices With Discovery Policy.
    ///
    /// Keeps first-launch hardware permission behind the pairing interaction.
    /// Saved physical devices can still reconnect automatically on relaunch.
    /// If pairing opens during passive startup discovery, its hardware scan is
    /// queued instead of being silently discarded.
    ///
    /// - Parameter includeUserInitiatedAdapters: Whether to scan hardware.
    ///
    /// - Since: 1.0.0
    ///
    private func refreshDevices(includeUserInitiatedAdapters: Bool) async {
        if isDiscoveringDevices {
            if includeUserInitiatedAdapters && !activeDiscoveryIncludesUserInitiatedAdapters {
                pendingUserInitiatedDiscovery = true;
            }

            return;
        }

        isDiscoveringDevices = true;
        activeDiscoveryIncludesUserInitiatedAdapters = includeUserInitiatedAdapters;

        let report = await registry.discover(
            includeUserInitiatedAdapters: includeUserInitiatedAdapters
        );
        discoveryReport = report;
        refreshPairedDeviceMetadata(with: report.devices);
        await activateManagedDevices(
            in: report.devices,
            failedAdapterIdentifiers: Set(report.failures.map(\.adapterIdentifier))
        );

        isDiscoveringDevices = false;
        activeDiscoveryIncludesUserInitiatedAdapters = false;

        guard pendingUserInitiatedDiscovery else {
            return;
        }

        pendingUserInitiatedDiscovery = false;
        await refreshDevices(includeUserInitiatedAdapters: true);
    }

    ///
    /// App Model - Refresh Paired Devices Periodically.
    ///
    /// Merges an adapter-scoped report into the complete device list. On-demand
    /// adapters refresh continuously. Retained-session adapters receive the
    /// matching presence result through their generic reconciliation hook so
    /// each device family can validate or rebuild its own native connection.
    ///
    /// - Since: 1.0.0
    ///
    private func refreshPairedDevicesPeriodically(
        adapterIdentifier: String
    ) async {
        guard !refreshingPeriodicAdapterIdentifiers.contains(adapterIdentifier),
              !isDiscoveringDevices,
              !isWorking else {
            return;
        }

        let periodicAdapterIdentifiers = registry.periodicAdapterIdentifiers(
            for: pairedDevices
        );
        let refreshCandidates = pairedDevices.filter { device in
            device.adapterIdentifier == adapterIdentifier
                && periodicAdapterIdentifiers.contains(device.adapterIdentifier);
        };

        guard !refreshCandidates.isEmpty else {
            return;
        }

        refreshingPeriodicAdapterIdentifiers.insert(adapterIdentifier);
        defer {
            refreshingPeriodicAdapterIdentifiers.remove(adapterIdentifier);
        }

        let report = await registry.discoverPairedDevicesPeriodically(
            refreshCandidates,
            adapterIdentifier: adapterIdentifier
        );
        let retainedDevices = discoveryReport.devices.filter { device in
            device.adapterIdentifier != adapterIdentifier;
        };
        let retainedFailures = discoveryReport.failures.filter { failure in
            failure.adapterIdentifier != adapterIdentifier;
        };
        discoveryReport = DeviceDiscoveryReport(
            devices: retainedDevices + report.devices,
            failures: retainedFailures + report.failures
        );
        refreshPairedDeviceMetadata(with: report.devices);
        await reconcileManagedDevices(
            refreshCandidates,
            discoveredDevices: report.devices,
            failedAdapterIdentifiers: Set(report.failures.map(\.adapterIdentifier))
        );
    }

    ///
    /// App Model - Reconcile Managed Devices.
    ///
    /// Sends only generic paired and discovered identities to the registry.
    /// Failed adapter probes are skipped so a temporary discovery error cannot
    /// be mistaken for a confirmed device removal.
    ///
    /// - Parameters:
    ///   - pairedDevices: Paired devices whose adapters were refreshed.
    ///   - discoveredDevices: Devices returned by that partial refresh.
    ///   - failedAdapterIdentifiers: Adapters whose discovery failed.
    ///
    /// - Since: 1.0.0
    ///
    private func reconcileManagedDevices(
        _ pairedDevices: [DeviceDescriptor],
        discoveredDevices: [DeviceDescriptor],
        failedAdapterIdentifiers: Set<String>
    ) async {
        for pairedDevice in pairedDevices {
            guard !failedAdapterIdentifiers.contains(pairedDevice.adapterIdentifier) else {
                continue;
            }

            let discoveredDevice = discoveredDevices.first { candidate in
                candidate.id == pairedDevice.id
                    && candidate.adapterIdentifier == pairedDevice.adapterIdentifier;
            };

            let readinessKey = deviceReadinessKey(for: pairedDevice);
            if discoveredDevice == nil {
                deviceReadinessStates[readinessKey] = .unavailable;
            } else if deviceReadinessStates[readinessKey] != .ready {
                deviceReadinessStates[readinessKey] = .preparing;
            }

            do {
                try await registry.reconcileSession(
                    for: pairedDevice,
                    discoveredDevice: discoveredDevice
                );
                deviceReadinessStates[readinessKey] = discoveredDevice == nil
                    ? .unavailable
                    : .ready;
            } catch {
                deviceReadinessStates[readinessKey] = .failed(
                    error.localizedDescription
                );
                errorMessage = error.localizedDescription;
            }
        }
    }

    ///
    /// App Model - Refresh Paired Device Metadata.
    ///
    /// Replaces saved descriptors with current adapter metadata while keeping
    /// unavailable devices in the user's list. This backfills identifiers and
    /// new device capabilities for pairings saved by an earlier app build.
    ///
    /// - Parameter discoveredDevices: Latest registry discovery results.
    ///
    /// - Since: 1.0.0
    ///
    private func refreshPairedDeviceMetadata(with discoveredDevices: [DeviceDescriptor]) {
        let refreshedDevices = pairedDevices.map { pairedDevice in
            return discoveredDevices.first { discoveredDevice in
                discoveredDevice.id == pairedDevice.id
                    && discoveredDevice.adapterIdentifier == pairedDevice.adapterIdentifier
            } ?? pairedDevice;
        };

        guard refreshedDevices != pairedDevices else {
            return;
        }

        pairedDevices = refreshedDevices;
        savePairedDevices();
    }

    ///
    /// App Model - Normalized Scan Category.
    ///
    /// Uses a supplied category when present and returns a time-based category
    /// otherwise. Persistence waits for a successful acquisition so a failed
    /// or cancelled scan cannot leave an empty generated category behind.
    ///
    /// - Parameter category: Existing or newly entered category.
    /// - Returns: Canonical category saved with the scan.
    ///
    /// - Since: 1.0.0
    ///
    private func normalizedScanCategory(_ category: String?) -> String {
        if let category {
            let trimmedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines);

            if !trimmedCategory.isEmpty {
                return trimmedCategory;
            }
        }

        return defaultScanCategoryName();
    }

    ///
    /// App Model - Merge Scan Categories.
    ///
    /// Restores categories carried by imported or cloud-synchronized records
    /// while retaining locally created empty categories.
    ///
    /// - Parameter records: Current Library records.
    ///
    /// - Since: 1.0.0
    ///
    private func mergeScanCategories(from records: [JobRecord]) {
        var didChange = false;

        for category in records.compactMap(\.scanCategory) {
            let trimmedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines);

            guard !trimmedCategory.isEmpty,
                  !scanCategories.contains(where: { existingCategory in
                      existingCategory.localizedCaseInsensitiveCompare(trimmedCategory) == .orderedSame;
                  }) else {
                continue;
            }

            scanCategories.append(trimmedCategory);
            didChange = true;
        }

        guard didChange else {
            return;
        }

        scanCategories.sort { left, right in
            left.localizedCaseInsensitiveCompare(right) == .orderedAscending;
        }
        saveScanCategories();
    }

    ///
    /// App Model - Save Scan Categories.
    ///
    /// Persists category names independently so empty collections remain
    /// available before their first scan is saved.
    ///
    /// - Since: 1.0.0
    ///
    private func saveScanCategories() {
        userDefaults.set(scanCategories, forKey: Self.scanCategoriesKey);
    }

    ///
    /// App Model - Activate Managed Devices.
    ///
    /// Restores application-lifetime sessions only for paired devices that
    /// are present in the latest discovery report.
    ///
    /// - Parameters:
    ///   - discoveredDevices: Latest discovered devices.
    ///   - failedAdapterIdentifiers: Adapters whose discovery failed.
    ///
    /// - Since: 1.0.0
    ///
    private func activateManagedDevices(
        in discoveredDevices: [DeviceDescriptor],
        failedAdapterIdentifiers: Set<String>
    ) async {
        for pairedDevice in pairedDevices where registry.sessionPolicy(for: pairedDevice) == .whileApplicationRuns {
            guard !failedAdapterIdentifiers.contains(pairedDevice.adapterIdentifier) else {
                continue;
            }

            let isDiscovered = discoveredDevices.contains { discoveredDevice in
                discoveredDevice.id == pairedDevice.id
                    && discoveredDevice.adapterIdentifier == pairedDevice.adapterIdentifier;
            };

            if !isDiscovered {
                deviceReadinessStates[deviceReadinessKey(for: pairedDevice)] = .unavailable;
            }
        }

        for device in discoveredDevices where isPaired(device) {
            await activateManagedDeviceIfNeeded(device);
        }
    }

    ///
    /// App Model - Activate Managed Device If Needed.
    ///
    /// Uses adapter capability data instead of device-family checks so future
    /// USB, Bluetooth, and network hardware can choose its own session model.
    ///
    /// - Parameter device: Discovered device.
    ///
    /// - Since: 1.0.0
    ///
    private func activateManagedDeviceIfNeeded(
        _ device: DeviceDescriptor
    ) async {
        guard registry.sessionPolicy(for: device) == .whileApplicationRuns else {
            return;
        }

        let readinessKey = deviceReadinessKey(for: device);
        deviceReadinessStates[readinessKey] = .preparing;

        do {
            try await registry.activate(device);
            deviceReadinessStates[readinessKey] = .ready;
        } catch {
            deviceReadinessStates[readinessKey] = .failed(
                error.localizedDescription
            );
            errorMessage = error.localizedDescription;
        }
    }

    ///
    /// App Model - Device Readiness Error.
    ///
    /// Preserves an adapter activation failure when a physically present
    /// device cannot enter its ready state.
    ///
    /// - Parameters:
    ///   - device: Device whose action was requested.
    ///   - unavailableMessage: Message used when discovery cannot find it.
    /// - Returns: User-facing readiness error.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceReadinessError(
        for device: DeviceDescriptor,
        unavailableMessage: LocalizedStringResource
    ) -> String {
        if case let .failed(message) = deviceReadiness(for: device) {
            return message;
        }

        if deviceReadiness(for: device) == .preparing {
            return String(localized: "Ivrato is still preparing this device.");
        }

        return String(localized: unavailableMessage);
    }

    ///
    /// App Model - Device Readiness Key.
    ///
    /// - Parameter device: Device descriptor.
    /// - Returns: Stable adapter-scoped device key.
    ///
    /// - Since: 1.0.0
    ///
    private func deviceReadinessKey(for device: DeviceDescriptor) -> String {
        return "\(device.adapterIdentifier)::\(device.id)";
    }

    ///
    /// App Model - Make Print Request.
    ///
    /// Builds one image request shape for preparation, printing, and Library.
    /// This keeps titles and canvas metadata identical across all three steps.
    ///
    /// - Parameters:
    ///   - project: Editable source design.
    ///   - imageData: Rendered or adapter-prepared PNG bytes.
    /// - Returns: Shared print request.
    ///
    /// - Since: 1.0.0
    ///
    private func makePrintRequest(
        project: DesignProject,
        imageData: Data
    ) -> PrintJobRequest {
        let trimmedTitle = project.title.trimmingCharacters(in: .whitespacesAndNewlines);

        return PrintJobRequest(
            title: trimmedTitle.isEmpty ? String(localized: "Untitled design", comment: "Default name for a design saved without a name.") : trimmedTitle,
            imageData: imageData,
            fileExtension: "png",
            designCategory: project.category ?? .custom,
            canvasWidthMillimeters: project.canvasWidthMillimeters,
            canvasHeightMillimeters: project.canvasHeightMillimeters
        );
    }
}
