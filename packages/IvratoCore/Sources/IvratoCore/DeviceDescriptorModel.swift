import Foundation;

///
/// Device Identity Field.
///
/// Gives an adapter a device-neutral way to expose identifying information
/// such as a Bluetooth address or USB serial number to the pairing interface.
///
/// - Since: 1.0.0
///
public struct DeviceIdentityField: Codable, Identifiable, Hashable, Sendable {
    public let id: String;
    public let label: String;
    public let value: String;

    ///
    /// Device Identity Field - Constructor.
    ///
    /// - Parameters:
    ///   - id: Adapter-stable field identifier.
    ///   - label: Human-readable field name.
    ///   - value: Human-readable identifying value.
    ///
    /// - Since: 1.0.0
    ///
    public init(id: String, label: String, value: String) {
        self.id = id;
        self.label = label;
        self.value = value;
    }
}

///
/// Device Descriptor.
///
/// Keeps device identity and actions independent of a manufacturer or transport.
///
/// - Since: 1.0.0
///
public struct DeviceDescriptor: Codable, Identifiable, Hashable, Sendable {
    public let id: String;
    public let name: String;
    public let adapterIdentifier: String;
    public let capabilities: Set<DeviceCapability>;
    public let isSimulated: Bool;
    public let identityFields: [DeviceIdentityField];
    public let printAreas: [PrintArea];
    public let scanModes: [ScanMode];

    ///
    /// Device Descriptor - Coding Keys.
    ///
    /// Keeps older saved pairings decodable when print areas were not yet
    /// reported by adapters.
    ///
    /// - Since: 1.0.0
    ///
    private enum CodingKeys: String, CodingKey {
        case id;
        case name;
        case adapterIdentifier;
        case capabilities;
        case isSimulated;
        case identityFields;
        case printAreas;
        case scanModes;
    }

    ///
    /// Device Descriptor - Constructor.
    ///
    /// - Parameters:
    ///   - id: Stable identifier supplied by the adapter.
    ///   - name: Device name shown to the user.
    ///   - adapterIdentifier: Adapter responsible for this device.
    ///   - capabilities: Actions supported by this device.
    ///   - isSimulated: Whether this device exists only for demonstrations.
    ///   - identityFields: Adapter-supplied identifiers shown to the user.
    ///   - printAreas: Sizes reported by the adapter for printing.
    ///   - scanModes: Acquisition modes reported by the adapter for scanning.
    ///
    /// - Since: 1.0.0
    ///
    public init(
        id: String,
        name: String,
        adapterIdentifier: String,
        capabilities: Set<DeviceCapability>,
        isSimulated: Bool = false,
        identityFields: [DeviceIdentityField] = [],
        printAreas: [PrintArea] = [],
        scanModes: [ScanMode] = []
    ) {
        self.id = id;
        self.name = name;
        self.adapterIdentifier = adapterIdentifier;
        self.capabilities = capabilities;
        self.isSimulated = isSimulated;
        self.identityFields = identityFields;
        self.printAreas = printAreas;
        self.scanModes = scanModes;
    }

    ///
    /// Device Descriptor - Decode.
    ///
    /// Defaults legacy pairings to no known print areas. Live discovery
    /// supplies the current adapter values after the app starts.
    ///
    /// - Since: 1.0.0
    ///
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self);
        self.id = try values.decode(String.self, forKey: .id);
        self.name = try values.decode(String.self, forKey: .name);
        self.adapterIdentifier = try values.decode(String.self, forKey: .adapterIdentifier);
        self.capabilities = try values.decode(Set<DeviceCapability>.self, forKey: .capabilities);
        self.isSimulated = try values.decode(Bool.self, forKey: .isSimulated);
        self.identityFields = try values.decodeIfPresent(
            [DeviceIdentityField].self,
            forKey: .identityFields
        ) ?? [];
        self.printAreas = try values.decodeIfPresent([PrintArea].self, forKey: .printAreas) ?? [];
        self.scanModes = try values.decodeIfPresent([ScanMode].self, forKey: .scanModes) ?? [];
    }

    ///
    /// Device Descriptor - Encode.
    ///
    /// Stores print-area information with a paired descriptor so it can be
    /// displayed while the printer is temporarily unavailable.
    ///
    /// - Since: 1.0.0
    ///
    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self);
        try values.encode(id, forKey: .id);
        try values.encode(name, forKey: .name);
        try values.encode(adapterIdentifier, forKey: .adapterIdentifier);
        try values.encode(capabilities, forKey: .capabilities);
        try values.encode(isSimulated, forKey: .isSimulated);
        try values.encode(identityFields, forKey: .identityFields);
        try values.encode(printAreas, forKey: .printAreas);
        try values.encode(scanModes, forKey: .scanModes);
    }
}
