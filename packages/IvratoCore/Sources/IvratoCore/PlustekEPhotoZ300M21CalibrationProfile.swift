import Foundation;

///
/// Plustek ePhoto Z300 M21 Calibration Resolution Profile.
///
/// Groups the verified M21U controller settings for one non-persistent
/// calibration pass without including scanner-specific calibration samples.
///
/// - Since: 1.0.0
///
internal struct PlustekEPhotoZ300M21CalibrationResolutionProfile: Sendable {
    internal let resolution: PlustekEPhotoZ300ScanResolution;
    internal let samplingClockValue: UInt8;
    internal let setupRegisterBlockHexadecimalStrings: [String];
    internal let preliminaryRegisterBlockHexadecimalStrings: [String];
    internal let whiteRegisterBlockHexadecimalStrings: [String];
    internal let opticalBlackRegisterBlockHexadecimalStrings: [String];
    internal let darkRegisterBlockHexadecimalStrings: [String];
    internal let validationRegisterBlockHexadecimalStrings: [String];
    internal let analogFrontEndGain: UInt8;
    internal let whiteReferenceLength: Int;
    internal let darkLineLength: Int;

    ///
    /// Plustek ePhoto Z300 M21 Calibration Resolution Profile - Configuration.
    ///
    /// Returns the settings observed for one physically tested M21U mode.
    ///
    /// - Parameter resolution: Calibration resolution.
    /// - Returns: Resolution-specific calibration settings.
    ///
    /// - Since: 1.0.0
    ///
    internal static func configuration(
        for resolution: PlustekEPhotoZ300ScanResolution
    ) -> PlustekEPhotoZ300M21CalibrationResolutionProfile {
        switch resolution {
            case .dotsPerInch300: do {
                return PlustekEPhotoZ300M21CalibrationResolutionProfile(
                    resolution: resolution,
                    samplingClockValue: 0x0c,
                    setupRegisterBlockHexadecimalStrings: [
                        "1c0002783d003e003f017d007e0b7fb88a008b008c008d008e008f00900091009200012203200402054806180700080009000a480b4c0c000d00110012041308",
                        "140115801623170c180119021a001b001d001e101f002019210022052300241a2500260027002b202c122dc0306f31803202330c3480350f3604370038c03900",
                        "3a043bff3cff4f035208530a54005502560457065a225b525c005e1f5f05600061006320677f687f690170067107720873097400750076007700780079007a00",
                        "7b007c00800081228200830184188500860087009300940095009d08a009a400a520a600a700a800a900aa00ab30b800b938ba00bd00be00bf0099c088008905",
                    ],
                    preliminaryRegisterBlockHexadecimalStrings: [
                        "2c042db0800081238200830084238500860287230442010205400200a200a3003d003e003f01a600a701a800a9011d00a400a501ac00ad010d04250026002701",
                        "2800292a2ae32b01",
                    ],
                    whiteRegisterBlockHexadecimalStrings: [
                        "0102044205403d003e003f01a600a701a800a9012c042db00200a200a3001d00a400a501ac00ad01800081238200830084238500860a87732500260027012800",
                        "292c2af72b02",
                    ],
                    opticalBlackRegisterBlockHexadecimalStrings: [
                        "820083008423850086028723",
                    ],
                    darkRegisterBlockHexadecimalStrings: [
                        "0102044205403d003e003f01a600a701a800a90102008000812382008300847d8500860a87732c042db0a200a3011d02ac00ad010d07a400a501250026002710",
                        "2800292c2ae02b02",
                    ],
                    validationRegisterBlockHexadecimalStrings: [
                        "0122044205403d003e003f01a600a701a800a9018000812382008300847d8500860a87732c042db00210a200a3001d02ac00ad010d073bbf1c00a400a502aa00",
                        "ab022800292c2ae02b1d250026012700",
                    ],
                    analogFrontEndGain: 0x3f,
                    whiteReferenceLength: 15_840,
                    darkLineLength: 15_300
                );
            }

            case .dotsPerInch600: do {
                return PlustekEPhotoZ300M21CalibrationResolutionProfile(
                    resolution: resolution,
                    samplingClockValue: 0x0e,
                    setupRegisterBlockHexadecimalStrings: [
                        "3bfe0122040205483d003e003f01a600a700a800a9000278032006180700080009000a480b8c0c000d00110012041308140115801633170c180019021a001b00",
                        "1c001d001e101f002019210022052300241a2500260027002b202c122dc0306f31803202330c3480350f3604370038c039003a043cff4f035208530a54005502",
                        "560457065a225b525c005e1f5f05600061006320677f687f690170067107720773087400750076007700780079007a007b007c007d007e157f7c800081228200",
                        "830184188500860087009300940095009d08a009a400a520aa00ab30b800b938ba00bd00be00bf0099c088008905",
                    ],
                    preliminaryRegisterBlockHexadecimalStrings: [
                        "2c042db0800081238200830084238500860287230442010205400200a200a3003d003e003f01a600a701a800a9011d00a400a501ac00ad010d04250026002701",
                        "2800292a2ae32b04",
                    ],
                    whiteRegisterBlockHexadecimalStrings: [
                        "0102044205403d003e003f01a600a701a800a9012c042db00200a200a3001d00a400a501ac00ad01800081238200830084238500861487c32500260027012800",
                        "292f2a8b2b27",
                    ],
                    opticalBlackRegisterBlockHexadecimalStrings: [
                        "820083008423850086028723",
                    ],
                    darkRegisterBlockHexadecimalStrings: [
                        "0102044205403d003e003f01a600a701a800a9010200800081238200830084d78500861487c32c042db0a200a3011d04ac00ad010d07a400a501250026002710",
                        "2800292f2a5e2b26",
                    ],
                    validationRegisterBlockHexadecimalStrings: [
                        "0122044205403d003e003f01a600a701a800a901800081238200830084d78500861487c32c042db00210a200a3001d04ac00ad010d073bbe1c00a400a502aa00",
                        "ab022800292f2a5e2b40250026012700",
                    ],
                    analogFrontEndGain: 0x1c,
                    whiteReferenceLength: 31_680,
                    darkLineLength: 30_600
                );
            }
        }
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Resolution Profile - Validation Timing Table.
    ///
    /// Generates the calibration-sheet feed table used only for the final
    /// read-only reference acquisition at the selected resolution.
    ///
    /// - Returns: One 512-byte controller timing table.
    ///
    /// - Since: 1.0.0
    ///
    internal func validationTimingTable() -> Data {
        let firstWord: UInt16;
        let repeatedWord: UInt16;
        switch resolution {
            case .dotsPerInch300: do {
                firstWord = 25_641;
                repeatedWord = 9_000;
            }

            case .dotsPerInch600: do {
                firstWord = 38_461;
                repeatedWord = 27_500;
            }
        }

        var words = [firstWord];
        words.append(contentsOf: repeatElement(repeatedWord, count: 255));
        return Self.littleEndianData(words);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Resolution Profile - Little Endian Data.
    ///
    /// Encodes controller timing words without relying on host byte order.
    ///
    /// - Parameter words: Timing words.
    /// - Returns: Little-endian timing data.
    ///
    /// - Since: 1.0.0
    ///
    private static func littleEndianData(_ words: [UInt16]) -> Data {
        var data = Data();
        data.reserveCapacity(words.count * 2);
        for word in words {
            data.append(UInt8(truncatingIfNeeded: word));
            data.append(UInt8(truncatingIfNeeded: word >> 8));
        }

        return data;
    }
}

///
/// Plustek ePhoto Z300 M21 Calibration Static Profile.
///
/// Holds controller values shared by both calibration resolutions. The table
/// describes feeder timing and contains no user image or calibration samples.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300M21CalibrationStaticProfile {
    internal static let sheetLoadingMovementUnits: Int = 4_000;
    internal static let sheetDischargeMovementUnits: Int = 6_500;

    internal static let sheetSetupRegisterBlockHexadecimalStrings: [String] = [
        "0122027803200402054806180700080009000a480b6c0c000d00110012041308140115801623170c180119021a001b001c001d001e101f002019210022052300",
        "241a2500260027002b202c122dc0306f31803202330c34803604370038c039003bff3cff3d003e003f014f035208530a54005502560457065a225b525c005e1f",
        "600061006320677f687f690170067107720873097400750076007700780079007a007b007c007d007e0b7fb88000812282008301841885008600870093009400",
        "95009d08a009a400a520a600a700a800a900aa00ab30b800b938ba00bd00be00bf0099c0350f3a045f0588008905",
    ];

    internal static let sheetFeedRegisterBlockHexadecimalStrings: [String] = [
        "0218ae00afff3d003e033fd4",
    ];

    internal static let sheetDischargeRegisterBlockHexadecimalStrings: [String] = [
        "3bfe0122044205483d003e083fb6a600a700a800a9000218ae00afff",
    ];

    ///
    /// Plustek ePhoto Z300 M21 Calibration Static Profile - Sheet Loading Timing Table.
    ///
    /// Returns the fixed feeder acceleration table observed before the scanner
    /// accepts its calibration sheet.
    ///
    /// - Returns: One 512-byte feeder timing table.
    ///
    /// - Since: 1.0.0
    ///
    internal static func sheetLoadingTimingTable() -> Data {
        let words: [UInt16] = [
            41_666, 31_250, 22_727, 19_230, 16_666, 15_151, 13_888, 12_820,
            12_195, 11_627, 11_111, 10_638, 10_204, 9_803, 9_433, 9_090,
            8_928, 8_620, 8_474, 8_196, 8_064, 7_812, 7_692, 7_462,
            7_352, 7_246, 7_142, 6_944, 6_849, 6_756, 6_666, 6_578,
            6_493, 6_410, 6_250, 6_172, 6_097, 6_024, 5_952, 5_882,
            5_813, 5_747, 5_681, 5_617, 5_617, 5_555, 5_494, 5_434,
            5_376, 5_319, 5_263, 5_208, 5_154, 5_154, 5_102, 5_050,
            5_000, 4_950, 4_901, 4_901, 4_854, 4_807, 4_761, 4_761,
            4_716, 4_672, 4_629, 4_629, 4_587, 4_545, 4_504, 4_504,
            4_464, 4_424, 4_424, 4_385, 4_347, 4_310, 4_310, 4_273,
            4_237, 4_237, 4_201, 4_166, 4_166, 4_132, 4_098, 4_098,
            4_065, 4_065, 4_032, 4_000, 4_000, 3_968, 3_937, 3_937,
            3_906, 3_906, 3_875, 3_846, 3_846, 3_816, 3_816, 3_787,
            3_759, 3_759, 3_731, 3_731, 3_703, 3_703, 3_676, 3_649,
            3_649, 3_623, 3_623, 3_597, 3_597, 3_571, 3_571, 3_546,
            3_546, 3_521, 3_496, 3_496, 3_472, 3_472, 3_448, 3_448,
            3_424, 3_424, 3_401, 3_401, 3_378, 3_378, 3_355, 3_355,
            3_333, 3_333, 3_311, 3_311, 3_289, 3_289, 3_267, 3_267,
            3_246, 3_246, 3_225, 3_225, 3_205, 3_205, 3_184, 3_184,
            3_164, 3_164, 3_144, 3_144, 3_144, 3_125, 3_125, 3_105,
            3_105, 3_086, 3_086, 3_067, 3_067, 3_048, 3_048, 3_048,
            3_030, 3_030, 3_012, 3_012, 2_994, 2_994, 2_976, 2_976,
            2_976, 2_958, 2_958, 2_941, 2_941, 2_923, 2_923, 2_906,
            2_906, 2_906, 2_890, 2_890, 2_873, 2_873, 2_873, 2_857,
            2_857, 2_840, 2_840, 2_824, 2_824, 2_824, 2_808, 2_808,
            2_793, 2_793, 2_793, 2_777, 2_777, 2_762, 2_762, 2_762,
            2_747, 2_747, 2_732, 2_732, 2_732, 2_717, 2_717, 2_702,
            2_702, 2_702, 2_688, 2_688, 2_673, 2_673, 2_673, 2_659,
            2_659, 2_659, 2_645, 2_645, 2_631, 2_631, 2_631, 2_617,
            2_617, 2_617, 2_604, 2_604, 2_590, 2_590, 2_590, 2_577,
            2_577, 2_577, 2_564, 2_564, 2_551, 2_551, 2_551, 2_538,
            2_538, 2_538, 2_525, 2_525, 2_525, 2_512, 2_512, 2_500,
        ];
        return Self.littleEndianData(words);
    }

    ///
    /// Plustek ePhoto Z300 M21 Calibration Static Profile - Sheet Discharge Timing Table.
    ///
    /// Returns the fixed feeder deceleration table observed when the official
    /// application discharges the calibration sheet after 600 DPI validation.
    ///
    /// - Returns: One 512-byte feeder timing table.
    ///
    /// - Since: 1.0.0
    ///
    internal static func sheetDischargeTimingTable() -> Data {
        let words: [UInt16] = [
            52_083, 39_062, 28_409, 24_038, 20_833, 18_939, 17_361, 16_025,
            15_243, 14_534, 13_888, 13_297, 12_755, 12_254, 11_792, 11_363,
            11_160, 10_775, 10_593, 10_245, 10_080, 9_765, 9_615, 9_328,
            9_191, 9_057, 8_928, 8_680, 8_561, 8_445, 8_333, 8_223,
            8_116, 8_012, 7_812, 7_716, 7_621, 7_530, 7_440, 7_352,
            7_267, 7_183, 7_102, 7_022, 7_022, 6_944, 6_868, 6_793,
            6_720, 6_648, 6_578, 6_510, 6_443, 6_443, 6_377, 6_313,
            6_250, 6_188, 6_127, 6_127, 6_067, 6_009, 5_952, 5_952,
            5_896, 5_841, 5_787, 5_787, 5_733, 5_681, 5_630, 5_630,
            5_580, 5_530, 5_530, 5_482, 5_434, 5_387, 5_387, 5_341,
            5_296, 5_296, 5_252, 5_208, 5_208, 5_165, 5_122, 5_122,
            5_081, 5_081, 5_040, 5_000, 5_000, 4_960, 4_921, 4_921,
            4_882, 4_882, 4_844, 4_807, 4_807, 4_770, 4_770, 4_734,
            4_699, 4_699, 4_664, 4_664, 4_629, 4_629, 4_595, 4_562,
            4_562, 4_528, 4_528, 4_496, 4_496, 4_464, 4_464, 4_432,
            4_432, 4_401, 4_370, 4_370, 4_340, 4_340, 4_310, 4_310,
            4_280, 4_280, 4_251, 4_251, 4_222, 4_222, 4_194, 4_194,
            4_166, 4_166, 4_139, 4_139, 4_111, 4_111, 4_084, 4_084,
            4_058, 4_058, 4_032, 4_032, 4_006, 4_006, 3_980, 3_980,
            3_955, 3_955, 3_930, 3_930, 3_930, 3_906, 3_906, 3_881,
            3_881, 3_858, 3_858, 3_834, 3_834, 3_810, 3_810, 3_810,
            3_787, 3_787, 3_765, 3_765, 3_742, 3_742, 3_720, 3_720,
            3_720, 3_698, 3_698, 3_676, 3_676, 3_654, 3_654, 3_633,
            3_633, 3_633, 3_612, 3_612, 3_591, 3_591, 3_591, 3_571,
            3_571, 3_551, 3_551, 3_531, 3_531, 3_531, 3_511, 3_511,
            3_491, 3_491, 3_491, 3_472, 3_472, 3_453, 3_453, 3_453,
            3_434, 3_434, 3_415, 3_415, 3_415, 3_396, 3_396, 3_378,
            3_378, 3_378, 3_360, 3_360, 3_342, 3_342, 3_342, 3_324,
            3_324, 3_324, 3_306, 3_306, 3_289, 3_289, 3_289, 3_272,
            3_272, 3_272, 3_255, 3_255, 3_238, 3_238, 3_238, 3_221,
            3_221, 3_221, 3_205, 3_205, 3_188, 3_188, 3_188, 3_172,
            3_172, 3_172, 3_156, 3_156, 3_156, 3_140, 3_140, 3_125,
        ];
        return Self.littleEndianData(words);
    }

    private static func littleEndianData(_ words: [UInt16]) -> Data {
        var data = Data();
        data.reserveCapacity(words.count * 2);
        for word in words {
            data.append(UInt8(truncatingIfNeeded: word));
            data.append(UInt8(truncatingIfNeeded: word >> 8));
        }

        return data;
    }
}
