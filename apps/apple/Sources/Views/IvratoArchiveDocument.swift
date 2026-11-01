import SwiftUI;
import UniformTypeIdentifiers;

///
/// Uniform Type - Ivrato Archive.
///
/// Identifies the versioned JSON document shared by Apple and Android apps.
/// The exported declaration also lets Files associate `.ivrato` with Ivrato.
///
/// - Since: 1.0.0
///
extension UTType {
    internal static let ivratoArchive = UTType(
        exportedAs: "io.cbnventures.ivrato.archive",
        conformingTo: .json
    );
}

///
/// Ivrato Archive Document.
///
/// Bridges archive bytes to SwiftUI's native document import and export panels.
/// The core archive codec owns validation and schema semantics.
///
/// - Since: 1.0.0
///
internal struct IvratoArchiveDocument: FileDocument {
    internal static var readableContentTypes: [UTType] {
        return [.ivratoArchive, .json];
    }

    internal let data: Data;

    ///
    /// Ivrato Archive Document - Constructor.
    ///
    /// Wraps data produced by IvratoArchiveStore for a native save panel.
    ///
    /// - Since: 1.0.0
    ///
    internal init(data: Data) {
        self.data = data;
    }

    ///
    /// Ivrato Archive Document - Read Constructor.
    ///
    /// Loads regular file contents without decoding them in the document layer.
    /// AppModel validates the archive before changing local storage.
    ///
    /// - Since: 1.0.0
    ///
    internal init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile);
        }

        self.data = contents;
    }

    ///
    /// Ivrato Archive Document - File Wrapper.
    ///
    /// Returns the exact portable bytes so exports can also become cloud assets.
    ///
    /// - Since: 1.0.0
    ///
    internal func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: data);
    }
}
