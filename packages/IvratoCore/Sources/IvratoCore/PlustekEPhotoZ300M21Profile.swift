import Foundation;

///
/// Plustek ePhoto Z300 Scan Resolution.
///
/// Names only the two acquisition modes physically observed on the tested M21U.
/// The portable Rust profile exposes the same values to future native bindings.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300ScanResolution: Int, Sendable {
    case dotsPerInch300 = 300;
    case dotsPerInch600 = 600;
}

///
/// Plustek ePhoto Z300 M21 Scan Configuration.
///
/// Groups resolution geometry with named controller register profiles. Values
/// here describe the tested M21U and must not be applied to an M11U revision.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21ScanConfiguration: Sendable {
    internal let resolution: PlustekEPhotoZ300ScanResolution;
    internal let pixelWidth: Int;
    internal let bytesPerLine: Int;
    internal let linesPerBulkRead: Int;
    internal let bulkReadLength: Int;
    internal let maximumLineCount: Int;
    internal let postfeedLineCount: Int;
    internal let channelLineSeparation: Int;
    internal let calibrationFlashAddress: UInt32;
    internal let calibrationFlashLength: Int;
    internal let packedCalibrationLength: Int;
    internal let samplingClockValue: UInt8;
    internal let analogFrontEndGain: UInt8;
    internal let cisLampWarmupNanoseconds: UInt64;
    internal let scanControllerSettleNanoseconds: UInt64;
    internal let analogFrontEndSettleNanoseconds: UInt64;
    internal let scanRegisterBlockHexadecimalStrings: [String];
    internal let activationRegisterBlockHexadecimalStrings: [String];

    ///
    /// Plustek ePhoto Z300 M21 Scan Configuration - Dots Per Inch.
    ///
    /// Keeps metadata and image encoding tied to the selected device mode.
    ///
    /// - Since: 1.0.0
    ///
    internal var dotsPerInch: Int {
        return resolution.rawValue;
    }

    ///
    /// Plustek ePhoto Z300 M21 Scan Configuration - Flash Read Count.
    ///
    /// The scanner exposes calibration flash in fixed 64-byte control reads.
    ///
    /// - Since: 1.0.0
    ///
    internal var flashReadCount: Int {
        return calibrationFlashLength / 64;
    }

    ///
    /// Plustek ePhoto Z300 M21 Scan Configuration - Configuration.
    ///
    /// Returns the geometry and register profile validated for one resolution.
    ///
    /// - Parameter resolution: Requested physical acquisition mode.
    /// - Returns: M21U scan configuration.
    ///
    /// - Since: 1.0.0
    ///
    internal static func configuration(
        for resolution: PlustekEPhotoZ300ScanResolution
    ) -> PlustekEPhotoZ300M21ScanConfiguration {
        switch resolution {
            case .dotsPerInch300: do {
                return PlustekEPhotoZ300M21ScanConfiguration(
                    resolution: resolution,
                    pixelWidth: 2_550,
                    bytesPerLine: 7_650,
                    linesPerBulkRead: 8,
                    bulkReadLength: 61_200,
                    maximumLineCount: 10_800,
                    postfeedLineCount: 1_200,
                    channelLineSeparation: 6,
                    calibrationFlashAddress: 0x0002_0000,
                    calibrationFlashLength: 32_768,
                    packedCalibrationLength: 31_080,
                    samplingClockValue: 0x0c,
                    analogFrontEndGain: 0x3f,
                    cisLampWarmupNanoseconds: 3_200_000_000,
                    scanControllerSettleNanoseconds: 160_000_000,
                    analogFrontEndSettleNanoseconds: 120_000_000,
                    scanRegisterBlockHexadecimalStrings: [
                        "012202780402054806180700080009000a480b4c0c000d00110012041308140115801623170c180119021a001b001c001d001e101f002019210022052300241a",
                        "2500260027002b202c122dc0306f31803202330c34803604370038c039003bff3cff3d003e003f014f035208530a54005502560457065a225b525c005e1f6000",
                        "61006320677f687f690170067107720873097400750076007700780079007a007b007c007d007e0b7fb880008122820083018418850086008700930094009500",
                        Self.sharedScanRegisterSuffix,
                    ],
                    activationRegisterBlockHexadecimalStrings: [
                        "7d007e0b7fb88000812382008300847d8500860a87732c042db004021d011c00a400a505aa00ab05ae00afff0250ac00ad010d072800292b2aa12b0e2500262a",
                        "273dc500c600c700c800c900ca00bd00be07",
                    ]
                );
            }

            case .dotsPerInch600: do {
                return PlustekEPhotoZ300M21ScanConfiguration(
                    resolution: resolution,
                    pixelWidth: 5_100,
                    bytesPerLine: 15_300,
                    linesPerBulkRead: 4,
                    bulkReadLength: 61_200,
                    maximumLineCount: 21_600,
                    postfeedLineCount: 2_352,
                    channelLineSeparation: 12,
                    calibrationFlashAddress: 0x0003_0000,
                    calibrationFlashLength: 65_536,
                    packedCalibrationLength: 62_168,
                    samplingClockValue: 0x0e,
                    analogFrontEndGain: 0x1c,
                    cisLampWarmupNanoseconds: 500_000_000,
                    scanControllerSettleNanoseconds: 60_000_000,
                    analogFrontEndSettleNanoseconds: 15_000_000,
                    scanRegisterBlockHexadecimalStrings: [
                        "012202780402054806180700080009000a480b8c0c000d00110012041308140115801633170c180019021a001b001c001d001e101f002019210022052300241a",
                        "2500260027002b202c122dc0306f31803202330c34803604370038c039003bfe3cff3d003e003f014f035208530a54005502560457065a225b525c005e1f6000",
                        "61006320677f687f690170067107720773087400750076007700780079007a007b007c007d007e157f7c80008122820083018418850086008700930094009500",
                        Self.sharedScanRegisterSuffix,
                    ],
                    activationRegisterBlockHexadecimalStrings: [
                        "7d007e157f7c800081238200830084d78500861487c32c042db004021d031c00a400a502aa00ab02ae00afff0250ac00ad010d072800292c2ae02b1525002654",
                        "2779c500c600c700c800c900ca00bd00be07",
                    ]
                );
            }
        }
    }

    ///
    /// Plustek ePhoto Z300 M21 Scan Configuration - Shared Scan Register Suffix.
    ///
    /// Holds controller values that remained identical at both tested modes.
    ///
    /// - Since: 1.0.0
    ///
    private static let sharedScanRegisterSuffix: String =
        "9d08a009a400a520a600a700a800a900aa00ab30b800b938ba00bd00be00bf0099c0350f3a045f05032088008905";
}

///
/// Plustek ePhoto Z300 M21 Static Profile.
///
/// Holds controller setup shared by initialization and both scan modes. The
/// blocks are named by lifecycle role instead of replayed as an opaque trace.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21StaticProfile {
    internal static let initialControllerRegisterBlockHexadecimalStrings: [String] = [
        "0122027803200402054806180700080009000a480b6c0c000d00110012041308140115801601170c181419021a001b001c001d001e101f00200c2100221a2300",
        "241a2500260027002b202c122dc0306f3100320233043480350f3604370038c039003a003bff3cff3d003e003f014f0352075309540b5501560357055a125b00",
        "5c005e1f5f05600061006320677f687f690170067109720873097400750076007700780079007a007b007c007d007e2e7fe08000812282008301841885008600",
        "87009300940095009d08a009a400a520a600a700a800a900aa00ab30b800b938ba00bd00be00bf0099c0",
    ];

    internal static let readyControllerRegisterBlockHexadecimalStrings: [String] = [
        initialControllerRegisterBlockHexadecimalStrings[0],
        "241a2500260027002b202c122dc0306f310032fe33043480350f3604373438c039003a003bff3cff3d003e003f014f0352075309540b5501560357055a125b00",
        initialControllerRegisterBlockHexadecimalStrings[2],
        initialControllerRegisterBlockHexadecimalStrings[3],
    ];

    internal static let correctionRegisterBlockHexadecimalStrings: [String] = [
        "d00a",
        "d10a",
        "d20a",
        "e000e168",
        "e20be300",
        "e40be501",
        "e615e799",
        "e815e99a",
        "ea20eb32",
        "ec20ed33",
        "ee2aefcb",
        "f02af1cc",
        "f235f364",
        "f435f565",
        "f63ff7fd",
        "f805",
    ];

    ///
    /// Plustek ePhoto Z300 M21 Static Profile - Linear Gamma Ramp.
    ///
    /// Generates the M21U's 256 observed two-byte identity entries without
    /// retaining a captured payload. Values run from one through 255 and wrap
    /// to zero in the device's high-byte-first table layout.
    ///
    /// - Returns: One 512-byte channel ramp.
    ///
    /// - Since: 1.0.0
    ///
    internal static func linearGammaRamp() -> Data {
        var data = Data();
        data.reserveCapacity(512);
        for value in UInt8(1)...UInt8.max {
            data.append(0);
            data.append(value);
        }
        data.append(contentsOf: [0, 0]);

        return data;
    }

    ///
    /// Plustek ePhoto Z300 M21 Static Profile - Timing Table.
    ///
    /// Generates the controller table observed for the selected acquisition mode.
    ///
    /// - Parameter resolution: Acquisition mode.
    /// - Returns: One 512-byte timing table.
    ///
    /// - Since: 1.0.0
    ///
    internal static func timingTable(
        for resolution: PlustekEPhotoZ300ScanResolution
    ) -> Data {
        var words: [UInt16];
        switch resolution {
            case .dotsPerInch300: do {
                words = [25_641, 5_104, 3_866, 3_287];
                words.append(contentsOf: repeatElement(3_000, count: 252));
            }

            case .dotsPerInch600: do {
                words = [38_461];
                words.append(contentsOf: repeatElement(22_000, count: 255));
            }
        }

        var data = Data();
        data.reserveCapacity(512);
        for word in words {
            data.append(UInt8(truncatingIfNeeded: word));
            data.append(UInt8(truncatingIfNeeded: word >> 8));
        }

        return data;
    }
}
