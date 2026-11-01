import CloudKit;
import Foundation;
import IvratoCore;
#if os(macOS)
import Security;
#endif

///
/// Apple Cloud Archive Snapshot.
///
/// Carries one private CloudKit asset and the local-change date that produced it.
/// AppModel compares this date before replacing or uploading local content.
///
/// - Since: 1.0.0
///
internal struct AppleCloudArchiveSnapshot: Sendable {
    internal let data: Data;
    internal let modifiedAt: Date;
}

///
/// Apple Cloud Archive Error.
///
/// Describes account and record failures that should leave local storage usable.
/// Cloud sync can retry later without blocking editing or device operations.
///
/// - Since: 1.0.0
///
internal enum AppleCloudArchiveError: LocalizedError {
    case accountUnavailable;
    case entitlementUnavailable;
    case missingAsset;

    ///
    /// Apple Cloud Archive Error - Error Description.
    ///
    /// Supplies a short status for the Library without exposing CloudKit internals.
    /// Local persistence remains available for every error case.
    ///
    /// - Since: 1.0.0
    ///
    internal var errorDescription: String? {
        switch self {
            case .accountUnavailable: do {
                return String(localized: "Sign in to iCloud to sync Ivrato across Apple devices.");
            }

            case .entitlementUnavailable: do {
                return String(localized: "iCloud sync is unavailable in this development build.");
            }

            case .missingAsset: do {
                return String(localized: "The iCloud Library snapshot is missing its archive file.");
            }
        }
    }
}

///
/// Apple Cloud Archive Store.
///
/// Stores the portable `.ivrato` snapshot as a CKAsset in the current user's
/// private database. CBN Ventures does not operate the CloudKit storage backend.
///
/// - Since: 1.0.0
///
internal actor AppleCloudArchiveStore {
    private static let recordType = "IvratoLibrarySnapshot";
    private static let recordName = "primary-library";
    private static let archiveField = "archive";
    private static let modifiedAtField = "modifiedAt";
    private static let formatVersionField = "formatVersion";

    private let containerIdentifier: String;
    private let fileManager: FileManager;

    ///
    /// Apple Cloud Archive Store - Constructor.
    ///
    /// Uses the entitlement-selected default container and private database.
    /// Tests can construct AppModel without performing a cloud request.
    ///
    /// - Since: 1.0.0
    ///
    internal init(containerIdentifier: String = "iCloud.io.cbnventures.ivrato") {
        self.containerIdentifier = containerIdentifier;
        self.fileManager = FileManager.default;
    }

    ///
    /// Apple Cloud Archive Store - Fetch.
    ///
    /// Downloads the current user's single Library snapshot when it exists.
    /// A missing record represents an Apple device that has not uploaded yet.
    ///
    /// - Since: 1.0.0
    ///
    internal func fetch() async throws -> AppleCloudArchiveSnapshot? {
        try requireCloudKitEntitlement();
        let container = makeContainer();
        try await requireAccount(container: container);
        let database = container.privateCloudDatabase;
        let recordIdentifier = CKRecord.ID(recordName: Self.recordName);
        let record: CKRecord;

        do {
            record = try await database.record(for: recordIdentifier);
        } catch let error as CKError where error.code == .unknownItem {
            return nil;
        }

        guard let asset = record[Self.archiveField] as? CKAsset,
              let assetURL = asset.fileURL else {
            throw AppleCloudArchiveError.missingAsset;
        }

        let data = try Data(contentsOf: assetURL);
        let modifiedAt = record[Self.modifiedAtField] as? Date
            ?? record.modificationDate
            ?? Date.distantPast;

        return AppleCloudArchiveSnapshot(data: data, modifiedAt: modifiedAt);
    }

    ///
    /// Apple Cloud Archive Store - Save.
    ///
    /// Uploads one exact portable snapshot as a private CKAsset. The temporary
    /// file remains available until CloudKit finishes reading it.
    ///
    /// - Since: 1.0.0
    ///
    internal func save(data: Data, modifiedAt: Date) async throws {
        try requireCloudKitEntitlement();
        let container = makeContainer();
        try await requireAccount(container: container);
        let database = container.privateCloudDatabase;
        let temporaryURL = fileManager.temporaryDirectory
            .appendingPathComponent("Ivrato-\(UUID().uuidString).ivrato");
        try data.write(to: temporaryURL, options: .atomic);
        defer {
            try? fileManager.removeItem(at: temporaryURL);
        }

        let recordIdentifier = CKRecord.ID(recordName: Self.recordName);
        let record: CKRecord;

        do {
            record = try await database.record(for: recordIdentifier);
        } catch let error as CKError where error.code == .unknownItem {
            record = CKRecord(recordType: Self.recordType, recordID: recordIdentifier);
        }

        record[Self.archiveField] = CKAsset(fileURL: temporaryURL);
        record[Self.modifiedAtField] = modifiedAt;
        record[Self.formatVersionField] = NSNumber(value: IvratoArchive.currentFormatVersion);

        _ = try await database.save(record);
    }

    ///
    /// Apple Cloud Archive Store - Require Account.
    ///
    /// Avoids issuing record operations when the device has no usable iCloud
    /// account. Local templates and artifacts continue to work normally.
    ///
    /// - Since: 1.0.0
    ///
    private func requireAccount(container: CKContainer) async throws {
        let status = try await container.accountStatus();

        guard status == .available else {
            throw AppleCloudArchiveError.accountUnavailable;
        }
    }

    ///
    /// Apple Cloud Archive Store - Require CloudKit Entitlement.
    ///
    /// Prevents an unsigned development Mac build from constructing CKContainer,
    /// which raises an Objective-C exception before Swift can handle the failure.
    /// Signed distribution builds continue when their container entitlement matches.
    ///
    /// - Throws: ``AppleCloudArchiveError/entitlementUnavailable`` when the
    ///   running Mac app does not carry Ivrato's CloudKit container entitlement.
    ///
    /// - Since: 1.0.0
    ///
    private func requireCloudKitEntitlement() throws {
        #if os(macOS)
        var runningCode: SecCode?;

        guard SecCodeCopySelf(SecCSFlags(), &runningCode) == errSecSuccess,
              let runningCode else {
            throw AppleCloudArchiveError.entitlementUnavailable;
        }

        var staticCode: SecStaticCode?;

        guard SecCodeCopyStaticCode(
            runningCode,
            SecCSFlags(),
            &staticCode
        ) == errSecSuccess,
        let staticCode else {
            throw AppleCloudArchiveError.entitlementUnavailable;
        }

        var signingInformation: CFDictionary?;

        guard SecCodeCopySigningInformation(
            staticCode,
            SecCSFlags(),
            &signingInformation
        ) == errSecSuccess,
        let signingInformation = signingInformation as? [CFString: Any],
        let entitlements = signingInformation[kSecCodeInfoEntitlementsDict] as? [String: Any],
        let containerIdentifiers = entitlements["com.apple.developer.icloud-container-identifiers"] as? [String],
        containerIdentifiers.contains(containerIdentifier) else {
            throw AppleCloudArchiveError.entitlementUnavailable;
        }
        #endif
    }

    ///
    /// Apple Cloud Archive Store - Make Container.
    ///
    /// Creates the explicitly entitled private container only when sync begins.
    /// AppModel skips this path while running unsigned host-app unit tests.
    ///
    /// - Since: 1.0.0
    ///
    private func makeContainer() -> CKContainer {
        return CKContainer(identifier: containerIdentifier);
    }
}
