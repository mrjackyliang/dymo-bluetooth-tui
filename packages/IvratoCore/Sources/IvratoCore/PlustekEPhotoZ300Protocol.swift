import Foundation;

///
/// Plustek ePhoto Z300 Protocol.
///
/// Constructs only device commands whose purpose and lifecycle position have
/// been verified on physical hardware. Captured configuration tables remain
/// outside production code until their fields are understood.
///
/// - Since: 1.0.0
///
internal enum PlustekEPhotoZ300Protocol {
    private static let vendorRequest: UInt8 = 0xa0;
    private static let registerWriteValue: UInt16 = 0x0083;
    private static let registerWriteIndex: UInt16 = 0;

    private static let cleanupRegisterWrites: [RegisterWrite] = [
        RegisterWrite(address: 0x35, value: 0x0f),
        RegisterWrite(address: 0x3a, value: 0x00),
        RegisterWrite(address: 0x35, value: 0x0f),
        RegisterWrite(address: 0x32, value: 0xfc),
        RegisterWrite(address: 0x35, value: 0x0f),
        RegisterWrite(address: 0x32, value: 0xfd),
    ];

    ///
    /// Plustek ePhoto Z300 Protocol - Cleanup Transfers.
    ///
    /// Returns the exact sequence observed when the tested M21U returns from
    /// an initialized blue state to its yellow idle state.
    ///
    /// - Returns: Validated cleanup control transfers.
    /// - Throws: A control-transfer validation error.
    ///
    /// - Since: 1.0.0
    ///
    internal static func cleanupTransfers() throws -> [PlustekEPhotoZ300USBControlTransfer] {
        return try Self.cleanupRegisterWrites.map { registerWrite in
            try PlustekEPhotoZ300USBControlTransfer(
                direction: .hostToDevice,
                request: Self.vendorRequest,
                value: Self.registerWriteValue,
                index: Self.registerWriteIndex,
                payload: Data([registerWrite.address, registerWrite.value])
            )
        };
    }
}

private extension PlustekEPhotoZ300Protocol {
    ///
    /// Plustek ePhoto Z300 Register Write.
    ///
    /// - Since: 1.0.0
    ///
    struct RegisterWrite: Sendable {
        fileprivate let address: UInt8;
        fileprivate let value: UInt8;
    }
}
