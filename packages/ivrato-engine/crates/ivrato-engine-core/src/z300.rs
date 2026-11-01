use thiserror::Error;

use crate::{DeviceCapability, DeviceProfile, ScanMode};

const ADAPTER_IDENTIFIER: &str = "ivrato.plustek.ephoto-z300";
const PLUSTEK_VENDOR_IDENTIFIER: u16 = 0x07b3;
const M11_PRODUCT_IDENTIFIER: u16 = 0x131c;
const M21_PRODUCT_IDENTIFIER: u16 = 0x143d;
const CALIBRATION_HEADER_LENGTH: usize = 32;
const CALIBRATION_FORMAT_VERSION: u32 = 1;
const CALIBRATION_CHANNEL_COUNT: u32 = 3;
const CALIBRATION_WORD_LENGTH: usize = 4;
const CALIBRATION_SENSOR_WORD_LENGTH: usize = 2;
const CALIBRATION_WORDS_PER_USB_BLOCK: usize = 126;
const CALIBRATION_PADDING_LENGTH: usize = 8;
const CALIBRATION_DARK_LINE_COUNT: usize = 16;
const CALIBRATION_DARK_TRIM_COUNT: usize = 4;
const CALIBRATION_OPTICAL_BLACK_START_WORD: usize = 12;
const CALIBRATION_OPTICAL_BLACK_SAMPLE_COUNT: usize = 10;
const CALIBRATION_ANALOG_REFERENCE_SPAN: i32 = 127;
const CALIBRATION_DARK_TARGET: i32 = 256;
const CALIBRATION_BASE_GAIN: u16 = 0x4000;
const CALIBRATION_FLASH_SECTOR_LENGTH: u32 = 4_096;
const CALIBRATION_FLASH_WRITE_LENGTH: u32 = 64;
const CALIBRATION_FLASH_ERASED_BYTE: u8 = 0xff;
const COLOR_CHANNEL_COUNT: u32 = 3;
const BULK_IMAGE_TRANSFER_LENGTH: u32 = 61_200;
const TIMING_TABLE_WORD_COUNT: usize = 256;
const DOCUMENT_SENSOR_RESPONSE_LENGTH: usize = 2;
const DOCUMENT_SENSOR_MARKER: u8 = 0x55;
const DOCUMENT_ABSENT_BIT: u8 = 1 << 3;
const SCAN_END_SIGNAL_BITS: u8 = 0xc0;

/// A scan resolution physically observed on the tested Z300 M21U.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300ScanResolution {
    Dpi300,
    Dpi600,
}

/// Portable geometry and controller values for one Z300 scan resolution.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300ScanParameters {
    pub resolution_dots_per_inch: u16,
    pub pixel_width: u32,
    pub bytes_per_line: u32,
    pub lines_per_bulk_read: u32,
    pub bulk_read_length: u32,
    pub maximum_line_count: u32,
    pub postfeed_line_count: u32,
    pub calibration_flash_address: u32,
    pub calibration_flash_length: u32,
    pub packed_calibration_length: u32,
    pub sampling_clock_value: u8,
    pub analog_front_end_gain: u8,
}

/// One scanner memory transfer described before a bulk endpoint operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300TransferDescriptor {
    pub address: u32,
    pub length: u32,
}

/// Evidence level assigned to a known hardware identity.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum DeviceSupportStatus {
    Recognized,
    Qualification,
    Verified,
    Supported,
}

/// A USB identity recognized by the Z300 family adapter.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct UsbDeviceIdentity {
    pub vendor_identifier: u16,
    pub product_identifier: u16,
}

/// One known hardware variant within the Z300 product family.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Z300Variant {
    pub id: String,
    pub display_name: String,
    pub module_identifier: String,
    pub usb_identity: UsbDeviceIdentity,
    pub support_status: DeviceSupportStatus,
}

/// The interpreted prefix of one Z300 calibration table stored in flash.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300CalibrationHeader {
    pub channel_offsets: [u16; 3],
    pub channel_gains: [u16; 3],
    pub resolution_dots_per_inch: u16,
    pub format_version: u32,
    pub sample_word_count: u32,
    pub pixels_per_channel: u32,
}

/// A generated Z300 calibration table and its validated storage boundaries.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Z300CalibrationArtifact {
    pub header: Z300CalibrationHeader,
    pub flash_address: u32,
    pub flash_capacity: u32,
    pub flash_sector_count: u32,
    pub table_data: Vec<u8>,
    pub packed_upload: Vec<u8>,
}

/// One transport-neutral operation in a guarded calibration persistence plan.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300CalibrationFlashOperationKind {
    BackupBank,
    EraseSector,
    WriteChunk,
    VerifyBank,
}

/// The address and bounded length of one planned flash operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300CalibrationFlashOperation {
    pub kind: Z300CalibrationFlashOperationKind,
    pub address: u32,
    pub length: u32,
    pub table_offset: u32,
}

/// A validated, transport-neutral plan for persisting one calibration bank.
///
/// This record cannot access USB. Native code must separately implement and
/// review any operation executor before the plan can affect hardware.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Z300CalibrationFlashPlan {
    resolution: Z300ScanResolution,
    bank_address: u32,
    bank_length: u32,
    used_table_length: u32,
    sector_length: u32,
    erase_sector_count: u32,
    write_chunk_length: u32,
    operations: Vec<Z300CalibrationFlashOperation>,
    expected_bank_data: Vec<u8>,
}

impl Z300CalibrationFlashPlan {
    pub const fn resolution(&self) -> Z300ScanResolution {
        self.resolution
    }

    pub const fn bank_address(&self) -> u32 {
        self.bank_address
    }

    pub const fn bank_length(&self) -> u32 {
        self.bank_length
    }

    pub const fn used_table_length(&self) -> u32 {
        self.used_table_length
    }

    pub const fn sector_length(&self) -> u32 {
        self.sector_length
    }

    pub const fn erase_sector_count(&self) -> u32 {
        self.erase_sector_count
    }

    pub const fn write_chunk_length(&self) -> u32 {
        self.write_chunk_length
    }

    pub fn operations(&self) -> &[Z300CalibrationFlashOperation] {
        &self.operations
    }
}

/// Safety state for one planned calibration persistence transaction.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300CalibrationFlashTransactionState {
    OriginalCalibrationIntact,
    MutationInProgress,
    RecoveryRequired,
    Verified,
}

/// Progress that native code can persist around each planned operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300CalibrationFlashProgress {
    pub state: Z300CalibrationFlashTransactionState,
    pub next_operation_index: u32,
    pub operation_in_flight: bool,
}

/// The result supplied after a native executor attempts one planned operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300CalibrationFlashOperationOutcome<'a> {
    Completed,
    Readback(&'a [u8]),
    Failed,
}

/// Whether a reported operation advanced or stopped the transaction.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300CalibrationFlashAdvanceStatus {
    Advanced,
    OperationFailed,
    BackupRejected,
    VerificationFailed,
}

/// The state and disposition produced after one operation attempt.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Z300CalibrationFlashAdvance {
    pub progress: Z300CalibrationFlashProgress,
    pub status: Z300CalibrationFlashAdvanceStatus,
}

/// A malformed or unsupported Z300 calibration table.
#[derive(Clone, Copy, Debug, Error, Eq, PartialEq)]
pub enum Z300CalibrationTableError {
    #[error("the Z300 calibration table header is incomplete")]
    IncompleteHeader,
    #[error("the Z300 calibration table format version {0} is unsupported")]
    UnsupportedFormatVersion(u32),
    #[error("the Z300 calibration resolution {0} DPI is unsupported")]
    UnsupportedResolution(u16),
    #[error("the Z300 calibration sample count is inconsistent")]
    InvalidSampleCount,
    #[error("the Z300 calibration table data is incomplete")]
    IncompleteSampleData,
    #[error("the Z300 calibration table does not match the requested scan resolution")]
    ResolutionMismatch,
    #[error("the Z300 calibration table has an unexpected pixel count")]
    InvalidPixelCount,
    #[error("the Z300 optical-black calibration reference is malformed")]
    InvalidOpticalBlackReference,
    #[error("the Z300 optical-black calibration range is invalid")]
    InvalidOpticalBlackRange,
    #[error("the Z300 white calibration reference is malformed")]
    InvalidWhiteReference,
    #[error("the Z300 dark calibration references are malformed")]
    InvalidDarkReferences,
    #[error("the generated Z300 calibration table exceeds its flash bank")]
    FlashCapacityExceeded,
}

/// A calibration artifact or state that cannot produce a safe flash plan.
#[derive(Clone, Copy, Debug, Error, Eq, PartialEq)]
pub enum Z300CalibrationFlashPlanError {
    #[error("the Z300 calibration artifact contains an invalid table")]
    InvalidCalibrationTable,
    #[error("the Z300 calibration artifact header does not match its table")]
    HeaderMismatch,
    #[error("the Z300 calibration artifact uses the wrong flash address")]
    FlashAddressMismatch,
    #[error("the Z300 calibration artifact uses the wrong flash capacity")]
    FlashCapacityMismatch,
    #[error("the Z300 calibration artifact uses the wrong flash sector count")]
    FlashSectorCountMismatch,
    #[error("the Z300 calibration artifact has an unexpected used table length")]
    TableLengthMismatch,
    #[error("the Z300 calibration artifact has an inconsistent volatile upload")]
    PackedUploadMismatch,
    #[error("the Z300 calibration flash bank is not sector aligned")]
    InvalidFlashAlignment,
    #[error("the Z300 calibration flash plan overflows its address space")]
    AddressOverflow,
    #[error("the Z300 calibration flash transaction progress is invalid")]
    InvalidProgress,
    #[error("the result does not match the planned Z300 flash operation")]
    UnexpectedOperationOutcome,
}

/// A malformed Z300 document sensor response.
#[derive(Clone, Copy, Debug, Error, Eq, PartialEq)]
pub enum Z300DocumentSensorError {
    #[error("the Z300 document sensor response has an invalid length")]
    InvalidLength,
    #[error("the Z300 document sensor response marker is invalid")]
    InvalidMarker,
}

/// Portable session state used to guarantee cleanup after every operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300SessionState {
    Idle,
    Initializing,
    Ready,
    Scanning,
    Calibrating,
    CleaningUp,
    RecoveryRequired,
}

/// A lifecycle event emitted by the native USB adapter.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Z300SessionEvent {
    BeginInitialization,
    InitializationSucceeded,
    BeginScan,
    BeginCalibration,
    OperationSucceeded,
    BeginCleanup,
    CleanupSucceeded,
    OperationFailed,
    CleanupFailed,
}

/// An event that is unsafe for the current scanner lifecycle state.
#[derive(Clone, Copy, Debug, Error, Eq, PartialEq)]
#[error("event {event:?} is invalid while the Z300 session is {state:?}")]
pub struct Z300SessionTransitionError {
    pub state: Z300SessionState,
    pub event: Z300SessionEvent,
}

/// Returns the shared profile for recognized Plustek ePhoto Z300 variants.
pub fn plustek_ephoto_z300_profile() -> DeviceProfile {
    DeviceProfile {
        adapter_identifier: ADAPTER_IDENTIFIER.to_owned(),
        display_name: "Plustek ePhoto Z300".to_owned(),
        capabilities: vec![DeviceCapability::Scanning, DeviceCapability::Calibration],
        print_areas: vec![],
        scan_modes: vec![
            ScanMode {
                id: "300-dpi".to_owned(),
                name: "300 DPI".to_owned(),
                horizontal_dots_per_inch: 300,
                vertical_dots_per_inch: 300,
            },
            ScanMode {
                id: "600-dpi".to_owned(),
                name: "600 DPI".to_owned(),
                horizontal_dots_per_inch: 600,
                vertical_dots_per_inch: 600,
            },
        ],
    }
}

/// Matches a USB identity without claiming unqualified variants are supported.
pub fn plustek_ephoto_z300_variant(
    vendor_identifier: u16,
    product_identifier: u16,
) -> Option<Z300Variant> {
    if vendor_identifier != PLUSTEK_VENDOR_IDENTIFIER {
        return None;
    }

    match product_identifier {
        M11_PRODUCT_IDENTIFIER => Some(Z300Variant {
            id: "m11u".to_owned(),
            display_name: "Plustek ePhoto Z300 (M11U)".to_owned(),
            module_identifier: "M11U".to_owned(),
            usb_identity: UsbDeviceIdentity {
                vendor_identifier,
                product_identifier,
            },
            support_status: DeviceSupportStatus::Recognized,
        }),
        M21_PRODUCT_IDENTIFIER => Some(Z300Variant {
            id: "m21u".to_owned(),
            display_name: "Plustek ePhoto Z300 (M21U)".to_owned(),
            module_identifier: "M21U".to_owned(),
            usb_identity: UsbDeviceIdentity {
                vendor_identifier,
                product_identifier,
            },
            support_status: DeviceSupportStatus::Qualification,
        }),
        _ => None,
    }
}

/// Returns the fixed acquisition geometry for one observed scan resolution.
pub fn z300_scan_parameters(resolution: Z300ScanResolution) -> Z300ScanParameters {
    match resolution {
        Z300ScanResolution::Dpi300 => Z300ScanParameters {
            resolution_dots_per_inch: 300,
            pixel_width: 2_550,
            bytes_per_line: 2_550 * COLOR_CHANNEL_COUNT,
            lines_per_bulk_read: 8,
            bulk_read_length: BULK_IMAGE_TRANSFER_LENGTH,
            maximum_line_count: 10_800,
            postfeed_line_count: 1_200,
            calibration_flash_address: 0x0002_0000,
            calibration_flash_length: 32_768,
            packed_calibration_length: 31_080,
            sampling_clock_value: 0x0c,
            analog_front_end_gain: 0x3f,
        },
        Z300ScanResolution::Dpi600 => Z300ScanParameters {
            resolution_dots_per_inch: 600,
            pixel_width: 5_100,
            bytes_per_line: 5_100 * COLOR_CHANNEL_COUNT,
            lines_per_bulk_read: 4,
            bulk_read_length: BULK_IMAGE_TRANSFER_LENGTH,
            maximum_line_count: 21_600,
            postfeed_line_count: 2_352,
            calibration_flash_address: 0x0003_0000,
            calibration_flash_length: 65_536,
            packed_calibration_length: 62_168,
            sampling_clock_value: 0x0e,
            analog_front_end_gain: 0x1c,
        },
    }
}

/// Encodes the little-endian descriptor used before each Z300 bulk transfer.
pub fn encode_z300_transfer_descriptor(descriptor: Z300TransferDescriptor) -> [u8; 8] {
    let mut encoded = [0_u8; 8];
    encoded[0..4].copy_from_slice(&descriptor.address.to_le_bytes());
    encoded[4..8].copy_from_slice(&descriptor.length.to_le_bytes());
    encoded
}

/// Generates the controller timing table used by one observed scan mode.
pub fn z300_scan_timing_table(resolution: Z300ScanResolution) -> Vec<u8> {
    let timing_words: Vec<u16> = match resolution {
        Z300ScanResolution::Dpi300 => {
            let mut words = vec![25_641, 5_104, 3_866, 3_287];
            words.resize(TIMING_TABLE_WORD_COUNT, 3_000);
            words
        }
        Z300ScanResolution::Dpi600 => {
            let mut words = vec![38_461];
            words.resize(TIMING_TABLE_WORD_COUNT, 22_000);
            words
        }
    };

    timing_words
        .into_iter()
        .flat_map(u16::to_le_bytes)
        .collect()
}

/// Generates the linear 16-bit gamma ramp uploaded to each color channel.
pub fn z300_linear_gamma_ramp() -> Vec<u8> {
    (0_u16..=255).flat_map(u16::to_le_bytes).collect()
}

/// Parses whether the Z300 feeder currently contains a document.
pub fn parse_z300_document_presence(response: &[u8]) -> Result<bool, Z300DocumentSensorError> {
    if response.len() != DOCUMENT_SENSOR_RESPONSE_LENGTH {
        return Err(Z300DocumentSensorError::InvalidLength);
    }
    if response[1] != DOCUMENT_SENSOR_MARKER {
        return Err(Z300DocumentSensorError::InvalidMarker);
    }

    Ok(response[0] & DOCUMENT_ABSENT_BIT == 0)
}

/// Parses the scan status transition emitted after the trailing edge passes.
pub fn parse_z300_scan_end_signal(response: &[u8]) -> Result<bool, Z300DocumentSensorError> {
    if response.len() != DOCUMENT_SENSOR_RESPONSE_LENGTH {
        return Err(Z300DocumentSensorError::InvalidLength);
    }
    if response[1] != DOCUMENT_SENSOR_MARKER {
        return Err(Z300DocumentSensorError::InvalidMarker);
    }

    Ok(response[0] & SCAN_END_SIGNAL_BITS == SCAN_END_SIGNAL_BITS)
}

/// Parses the semantic fields required to validate a Z300 flash table.
pub fn parse_z300_calibration_header(
    flash_data: &[u8],
) -> Result<Z300CalibrationHeader, Z300CalibrationTableError> {
    if flash_data.len() < CALIBRATION_HEADER_LENGTH {
        return Err(Z300CalibrationTableError::IncompleteHeader);
    }

    let header = Z300CalibrationHeader {
        channel_offsets: [
            read_u16(flash_data, 0),
            read_u16(flash_data, 2),
            read_u16(flash_data, 4),
        ],
        channel_gains: [
            read_u16(flash_data, 6),
            read_u16(flash_data, 8),
            read_u16(flash_data, 10),
        ],
        resolution_dots_per_inch: read_u16(flash_data, 12),
        format_version: read_u32(flash_data, 16),
        sample_word_count: read_u32(flash_data, 20),
        pixels_per_channel: read_u32(flash_data, 24),
    };

    if header.format_version != CALIBRATION_FORMAT_VERSION {
        return Err(Z300CalibrationTableError::UnsupportedFormatVersion(
            header.format_version,
        ));
    }

    if !matches!(header.resolution_dots_per_inch, 300 | 600) {
        return Err(Z300CalibrationTableError::UnsupportedResolution(
            header.resolution_dots_per_inch,
        ));
    }

    if header.sample_word_count == 0
        || header.pixels_per_channel == 0
        || header.sample_word_count
            != header
                .pixels_per_channel
                .checked_mul(CALIBRATION_CHANNEL_COUNT)
                .ok_or(Z300CalibrationTableError::InvalidSampleCount)?
    {
        return Err(Z300CalibrationTableError::InvalidSampleCount);
    }

    let sample_length = usize::try_from(header.sample_word_count)
        .ok()
        .and_then(|word_count| word_count.checked_mul(CALIBRATION_WORD_LENGTH))
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let required_length = CALIBRATION_HEADER_LENGTH
        .checked_add(sample_length)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    if flash_data.len() < required_length {
        return Err(Z300CalibrationTableError::IncompleteSampleData);
    }

    Ok(header)
}

/// Builds the persistent and controller-ready tables from observed calibration scans.
pub fn build_z300_calibration_artifact(
    resolution: Z300ScanResolution,
    optical_black_lower_reference: &[u8],
    optical_black_upper_reference: &[u8],
    white_reference: &[u8],
    dark_references: &[u8],
) -> Result<Z300CalibrationArtifact, Z300CalibrationTableError> {
    let parameters = z300_scan_parameters(resolution);
    let channel_offsets = derive_z300_optical_black_offsets(
        optical_black_lower_reference,
        optical_black_upper_reference,
        2,
    )?;
    let channel_gains = derive_z300_white_gains(white_reference)?;
    let sample_word_count = parameters
        .pixel_width
        .checked_mul(CALIBRATION_CHANNEL_COUNT)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let sample_word_count_usize = usize::try_from(sample_word_count)
        .map_err(|_| Z300CalibrationTableError::InvalidSampleCount)?;
    let dark_line_length = sample_word_count_usize
        .checked_mul(CALIBRATION_SENSOR_WORD_LENGTH)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let expected_dark_length = dark_line_length
        .checked_mul(CALIBRATION_DARK_LINE_COUNT)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    if dark_references.len() != expected_dark_length {
        return Err(Z300CalibrationTableError::InvalidDarkReferences);
    }

    let header = Z300CalibrationHeader {
        channel_offsets,
        channel_gains,
        resolution_dots_per_inch: parameters.resolution_dots_per_inch,
        format_version: CALIBRATION_FORMAT_VERSION,
        sample_word_count,
        pixels_per_channel: parameters.pixel_width,
    };
    let sample_length = sample_word_count_usize
        .checked_mul(CALIBRATION_WORD_LENGTH)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let table_length = CALIBRATION_HEADER_LENGTH
        .checked_add(sample_length)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    if table_length > parameters.calibration_flash_length as usize {
        return Err(Z300CalibrationTableError::FlashCapacityExceeded);
    }

    let mut table_data = Vec::with_capacity(table_length);
    table_data.extend_from_slice(&encode_z300_calibration_header(header));
    for sample_index in 0..sample_word_count_usize {
        let mut samples = [0_u16; CALIBRATION_DARK_LINE_COUNT];
        for (line_index, sample) in samples.iter_mut().enumerate() {
            let offset =
                line_index * dark_line_length + sample_index * CALIBRATION_SENSOR_WORD_LENGTH;
            *sample = read_u16(dark_references, offset);
        }
        samples.sort_unstable();
        let retained_samples = &samples[CALIBRATION_DARK_TRIM_COUNT
            ..CALIBRATION_DARK_LINE_COUNT - CALIBRATION_DARK_TRIM_COUNT];
        let dark_total: u32 = retained_samples
            .iter()
            .map(|sample| u32::from(*sample))
            .sum();
        let dark_average = dark_total / retained_samples.len() as u32;
        let correction_word = u32::from(CALIBRATION_BASE_GAIN) << 16 | dark_average;
        table_data.extend_from_slice(&correction_word.to_le_bytes());
    }

    let packed_upload = pack_z300_calibration_table_for_resolution(&table_data, resolution)?;
    let flash_sector_count = parameters
        .calibration_flash_length
        .checked_div(CALIBRATION_FLASH_SECTOR_LENGTH)
        .ok_or(Z300CalibrationTableError::FlashCapacityExceeded)?;
    if flash_sector_count == 0
        || flash_sector_count
            .checked_mul(CALIBRATION_FLASH_SECTOR_LENGTH)
            .ok_or(Z300CalibrationTableError::FlashCapacityExceeded)?
            != parameters.calibration_flash_length
    {
        return Err(Z300CalibrationTableError::FlashCapacityExceeded);
    }

    Ok(Z300CalibrationArtifact {
        header,
        flash_address: parameters.calibration_flash_address,
        flash_capacity: parameters.calibration_flash_length,
        flash_sector_count,
        table_data,
        packed_upload,
    })
}

/// Derives the three analog offset codes used during staged calibration.
pub fn derive_z300_optical_black_offsets(
    lower_reference: &[u8],
    upper_reference: &[u8],
    dark_target_passes: u8,
) -> Result<[u16; 3], Z300CalibrationTableError> {
    if dark_target_passes > 2 {
        return Err(Z300CalibrationTableError::InvalidOpticalBlackReference);
    }

    let lower_averages = optical_black_channel_averages(lower_reference)?;
    let upper_averages = optical_black_channel_averages(upper_reference)?;
    derive_calibration_channel_offsets(lower_averages, upper_averages, dark_target_passes)
}

/// Derives the three analog gain codes from one white reference line.
pub fn derive_z300_white_gains(
    white_reference: &[u8],
) -> Result<[u16; 3], Z300CalibrationTableError> {
    let white_maxima = grouped_white_channel_maxima(white_reference)?;
    let mut channel_gains = [0_u16; 3];
    for (channel_gain, white_maximum) in channel_gains.iter_mut().zip(white_maxima) {
        *channel_gain = derive_calibration_channel_gain(white_maximum)
            .ok_or(Z300CalibrationTableError::InvalidWhiteReference)?;
    }

    Ok(channel_gains)
}

/// Compares generated calibration with a flash readback for one scan resolution.
pub fn z300_calibration_readback_matches(
    expected_table: &[u8],
    flash_readback: &[u8],
    resolution: Z300ScanResolution,
) -> Result<bool, Z300CalibrationTableError> {
    let expected_header = validate_z300_calibration_table(expected_table, resolution)?;
    let readback_header = validate_z300_calibration_table(flash_readback, resolution)?;
    if expected_header != readback_header {
        return Ok(false);
    }

    let table_length = z300_calibration_table_length(expected_header)?;
    Ok(expected_table[..table_length] == flash_readback[..table_length])
}

/// Builds a non-executable persistence plan for exactly one calibration bank.
pub fn plan_z300_calibration_flash_transaction(
    resolution: Z300ScanResolution,
    artifact: &Z300CalibrationArtifact,
) -> Result<Z300CalibrationFlashPlan, Z300CalibrationFlashPlanError> {
    let parameters = z300_scan_parameters(resolution);
    let parsed_header = validate_z300_calibration_table(&artifact.table_data, resolution)
        .map_err(|_| Z300CalibrationFlashPlanError::InvalidCalibrationTable)?;
    if parsed_header != artifact.header {
        return Err(Z300CalibrationFlashPlanError::HeaderMismatch);
    }

    let expected_table_length = z300_calibration_table_length(parsed_header)
        .map_err(|_| Z300CalibrationFlashPlanError::InvalidCalibrationTable)?;
    if artifact.table_data.len() != expected_table_length {
        return Err(Z300CalibrationFlashPlanError::TableLengthMismatch);
    }
    let used_table_length = u32::try_from(expected_table_length)
        .map_err(|_| Z300CalibrationFlashPlanError::TableLengthMismatch)?;

    if artifact.flash_address != parameters.calibration_flash_address {
        return Err(Z300CalibrationFlashPlanError::FlashAddressMismatch);
    }
    if artifact.flash_capacity != parameters.calibration_flash_length {
        return Err(Z300CalibrationFlashPlanError::FlashCapacityMismatch);
    }
    if !artifact
        .flash_address
        .is_multiple_of(CALIBRATION_FLASH_SECTOR_LENGTH)
        || !artifact
            .flash_capacity
            .is_multiple_of(CALIBRATION_FLASH_SECTOR_LENGTH)
    {
        return Err(Z300CalibrationFlashPlanError::InvalidFlashAlignment);
    }
    let expected_sector_count = artifact.flash_capacity / CALIBRATION_FLASH_SECTOR_LENGTH;
    if expected_sector_count == 0 || artifact.flash_sector_count != expected_sector_count {
        return Err(Z300CalibrationFlashPlanError::FlashSectorCountMismatch);
    }
    if used_table_length > artifact.flash_capacity {
        return Err(Z300CalibrationFlashPlanError::FlashCapacityMismatch);
    }
    artifact
        .flash_address
        .checked_add(artifact.flash_capacity)
        .ok_or(Z300CalibrationFlashPlanError::AddressOverflow)?;

    let expected_packed_upload =
        pack_z300_calibration_table_for_resolution(&artifact.table_data, resolution)
            .map_err(|_| Z300CalibrationFlashPlanError::InvalidCalibrationTable)?;
    if artifact.packed_upload != expected_packed_upload {
        return Err(Z300CalibrationFlashPlanError::PackedUploadMismatch);
    }

    let write_count = used_table_length.div_ceil(CALIBRATION_FLASH_WRITE_LENGTH);
    let operation_capacity = 2_u32
        .checked_add(expected_sector_count)
        .and_then(|count| count.checked_add(write_count))
        .ok_or(Z300CalibrationFlashPlanError::AddressOverflow)?;
    let mut operations = Vec::with_capacity(
        usize::try_from(operation_capacity)
            .map_err(|_| Z300CalibrationFlashPlanError::AddressOverflow)?,
    );
    operations.push(Z300CalibrationFlashOperation {
        kind: Z300CalibrationFlashOperationKind::BackupBank,
        address: artifact.flash_address,
        length: artifact.flash_capacity,
        table_offset: 0,
    });

    for sector_index in 0..expected_sector_count {
        let sector_offset = sector_index
            .checked_mul(CALIBRATION_FLASH_SECTOR_LENGTH)
            .ok_or(Z300CalibrationFlashPlanError::AddressOverflow)?;
        let address = artifact
            .flash_address
            .checked_add(sector_offset)
            .ok_or(Z300CalibrationFlashPlanError::AddressOverflow)?;
        operations.push(Z300CalibrationFlashOperation {
            kind: Z300CalibrationFlashOperationKind::EraseSector,
            address,
            length: CALIBRATION_FLASH_SECTOR_LENGTH,
            table_offset: 0,
        });
    }

    for table_offset in (0..used_table_length).step_by(CALIBRATION_FLASH_WRITE_LENGTH as usize) {
        let length = CALIBRATION_FLASH_WRITE_LENGTH.min(used_table_length - table_offset);
        let address = artifact
            .flash_address
            .checked_add(table_offset)
            .ok_or(Z300CalibrationFlashPlanError::AddressOverflow)?;
        operations.push(Z300CalibrationFlashOperation {
            kind: Z300CalibrationFlashOperationKind::WriteChunk,
            address,
            length,
            table_offset,
        });
    }

    operations.push(Z300CalibrationFlashOperation {
        kind: Z300CalibrationFlashOperationKind::VerifyBank,
        address: artifact.flash_address,
        length: artifact.flash_capacity,
        table_offset: 0,
    });

    let mut expected_bank_data = artifact.table_data.clone();
    expected_bank_data.resize(
        artifact.flash_capacity as usize,
        CALIBRATION_FLASH_ERASED_BYTE,
    );

    Ok(Z300CalibrationFlashPlan {
        resolution,
        bank_address: artifact.flash_address,
        bank_length: artifact.flash_capacity,
        used_table_length,
        sector_length: CALIBRATION_FLASH_SECTOR_LENGTH,
        erase_sector_count: expected_sector_count,
        write_chunk_length: CALIBRATION_FLASH_WRITE_LENGTH,
        operations,
        expected_bank_data,
    })
}

/// Returns the safe starting point before the backup bank has been read.
pub const fn initial_z300_calibration_flash_progress() -> Z300CalibrationFlashProgress {
    Z300CalibrationFlashProgress {
        state: Z300CalibrationFlashTransactionState::OriginalCalibrationIntact,
        next_operation_index: 0,
        operation_in_flight: false,
    }
}

/// Marks the next operation as in flight before native code touches hardware.
pub fn begin_z300_calibration_flash_operation(
    plan: &Z300CalibrationFlashPlan,
    progress: Z300CalibrationFlashProgress,
) -> Result<Z300CalibrationFlashProgress, Z300CalibrationFlashPlanError> {
    validate_z300_calibration_flash_progress(plan, progress)?;
    if progress.operation_in_flight
        || matches!(
            progress.state,
            Z300CalibrationFlashTransactionState::RecoveryRequired
                | Z300CalibrationFlashTransactionState::Verified
        )
    {
        return Err(Z300CalibrationFlashPlanError::InvalidProgress);
    }

    let operation = plan
        .operations
        .get(progress.next_operation_index as usize)
        .ok_or(Z300CalibrationFlashPlanError::InvalidProgress)?;
    let state = if operation.kind == Z300CalibrationFlashOperationKind::BackupBank {
        Z300CalibrationFlashTransactionState::OriginalCalibrationIntact
    } else {
        Z300CalibrationFlashTransactionState::MutationInProgress
    };

    Ok(Z300CalibrationFlashProgress {
        state,
        operation_in_flight: true,
        ..progress
    })
}

/// Applies the outcome of exactly one in-flight planned operation.
pub fn advance_z300_calibration_flash_transaction(
    plan: &Z300CalibrationFlashPlan,
    progress: Z300CalibrationFlashProgress,
    outcome: Z300CalibrationFlashOperationOutcome<'_>,
) -> Result<Z300CalibrationFlashAdvance, Z300CalibrationFlashPlanError> {
    validate_z300_calibration_flash_progress(plan, progress)?;
    if !progress.operation_in_flight
        || matches!(
            progress.state,
            Z300CalibrationFlashTransactionState::RecoveryRequired
                | Z300CalibrationFlashTransactionState::Verified
        )
    {
        return Err(Z300CalibrationFlashPlanError::InvalidProgress);
    }

    let operation = plan
        .operations
        .get(progress.next_operation_index as usize)
        .ok_or(Z300CalibrationFlashPlanError::InvalidProgress)?;
    if outcome == Z300CalibrationFlashOperationOutcome::Failed {
        let state = if operation.kind == Z300CalibrationFlashOperationKind::BackupBank {
            Z300CalibrationFlashTransactionState::OriginalCalibrationIntact
        } else {
            Z300CalibrationFlashTransactionState::RecoveryRequired
        };
        return Ok(Z300CalibrationFlashAdvance {
            progress: Z300CalibrationFlashProgress {
                state,
                operation_in_flight: false,
                ..progress
            },
            status: Z300CalibrationFlashAdvanceStatus::OperationFailed,
        });
    }

    match (operation.kind, outcome) {
        (
            Z300CalibrationFlashOperationKind::BackupBank,
            Z300CalibrationFlashOperationOutcome::Readback(readback),
        ) => {
            if !z300_calibration_flash_backup_is_valid(plan, readback) {
                return Ok(Z300CalibrationFlashAdvance {
                    progress: Z300CalibrationFlashProgress {
                        state: Z300CalibrationFlashTransactionState::OriginalCalibrationIntact,
                        operation_in_flight: false,
                        ..progress
                    },
                    status: Z300CalibrationFlashAdvanceStatus::BackupRejected,
                });
            }
            advance_z300_calibration_flash_progress(
                plan,
                progress,
                Z300CalibrationFlashTransactionState::OriginalCalibrationIntact,
            )
        }
        (
            Z300CalibrationFlashOperationKind::EraseSector
            | Z300CalibrationFlashOperationKind::WriteChunk,
            Z300CalibrationFlashOperationOutcome::Completed,
        ) => advance_z300_calibration_flash_progress(
            plan,
            progress,
            Z300CalibrationFlashTransactionState::MutationInProgress,
        ),
        (
            Z300CalibrationFlashOperationKind::VerifyBank,
            Z300CalibrationFlashOperationOutcome::Readback(readback),
        ) => {
            if readback != plan.expected_bank_data {
                return Ok(Z300CalibrationFlashAdvance {
                    progress: Z300CalibrationFlashProgress {
                        state: Z300CalibrationFlashTransactionState::RecoveryRequired,
                        operation_in_flight: false,
                        ..progress
                    },
                    status: Z300CalibrationFlashAdvanceStatus::VerificationFailed,
                });
            }
            advance_z300_calibration_flash_progress(
                plan,
                progress,
                Z300CalibrationFlashTransactionState::Verified,
            )
        }
        _ => Err(Z300CalibrationFlashPlanError::UnexpectedOperationOutcome),
    }
}

/// Converts an interrupted mutable transaction into a recovery requirement.
pub const fn interrupt_z300_calibration_flash_transaction(
    progress: Z300CalibrationFlashProgress,
) -> Z300CalibrationFlashProgress {
    let state = match progress.state {
        Z300CalibrationFlashTransactionState::MutationInProgress => {
            Z300CalibrationFlashTransactionState::RecoveryRequired
        }
        state => state,
    };
    Z300CalibrationFlashProgress {
        state,
        operation_in_flight: false,
        ..progress
    }
}

/// Compares every byte in the fixed bank, including the erased trailing area.
pub fn z300_calibration_flash_readback_matches(
    plan: &Z300CalibrationFlashPlan,
    flash_readback: &[u8],
) -> bool {
    flash_readback == plan.expected_bank_data
}

/// Packs validated flash samples into the scanner's 512-byte upload blocks.
pub fn pack_z300_calibration_table(
    flash_data: &[u8],
) -> Result<Vec<u8>, Z300CalibrationTableError> {
    let header = parse_z300_calibration_header(flash_data)?;
    let sample_word_count = usize::try_from(header.sample_word_count)
        .map_err(|_| Z300CalibrationTableError::InvalidSampleCount)?;
    let sample_length = sample_word_count
        .checked_mul(CALIBRATION_WORD_LENGTH)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let padding_block_count = sample_word_count / CALIBRATION_WORDS_PER_USB_BLOCK;
    let padding_length = padding_block_count
        .checked_mul(CALIBRATION_PADDING_LENGTH)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let output_length = sample_length
        .checked_add(padding_length)
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)?;
    let sample_data =
        &flash_data[CALIBRATION_HEADER_LENGTH..CALIBRATION_HEADER_LENGTH + sample_length];
    let mut packed_data = Vec::with_capacity(output_length);

    for sample_words in sample_data.chunks(CALIBRATION_WORDS_PER_USB_BLOCK * 4) {
        packed_data.extend_from_slice(sample_words);
        if sample_words.len() == CALIBRATION_WORDS_PER_USB_BLOCK * CALIBRATION_WORD_LENGTH {
            packed_data.extend_from_slice(&[0; CALIBRATION_PADDING_LENGTH]);
        }
    }

    Ok(packed_data)
}

/// Validates and packs flash calibration for the selected scan resolution.
pub fn pack_z300_calibration_table_for_resolution(
    flash_data: &[u8],
    resolution: Z300ScanResolution,
) -> Result<Vec<u8>, Z300CalibrationTableError> {
    let header = parse_z300_calibration_header(flash_data)?;
    let parameters = z300_scan_parameters(resolution);
    if header.resolution_dots_per_inch != parameters.resolution_dots_per_inch {
        return Err(Z300CalibrationTableError::ResolutionMismatch);
    }
    if header.pixels_per_channel != parameters.pixel_width {
        return Err(Z300CalibrationTableError::InvalidPixelCount);
    }

    let packed_data = pack_z300_calibration_table(flash_data)?;
    if packed_data.len() != parameters.packed_calibration_length as usize {
        return Err(Z300CalibrationTableError::InvalidSampleCount);
    }

    Ok(packed_data)
}

/// Applies one lifecycle event while rejecting operations that could skip cleanup.
pub fn transition_z300_session(
    state: Z300SessionState,
    event: Z300SessionEvent,
) -> Result<Z300SessionState, Z300SessionTransitionError> {
    let next_state = match (state, event) {
        (Z300SessionState::Idle, Z300SessionEvent::BeginInitialization)
        | (Z300SessionState::RecoveryRequired, Z300SessionEvent::BeginInitialization) => {
            Z300SessionState::Initializing
        }
        (Z300SessionState::Initializing, Z300SessionEvent::InitializationSucceeded) => {
            Z300SessionState::Ready
        }
        (Z300SessionState::Ready, Z300SessionEvent::BeginScan) => Z300SessionState::Scanning,
        (Z300SessionState::Ready, Z300SessionEvent::BeginCalibration) => {
            Z300SessionState::Calibrating
        }
        (
            Z300SessionState::Scanning | Z300SessionState::Calibrating,
            Z300SessionEvent::OperationSucceeded,
        ) => Z300SessionState::Ready,
        (
            Z300SessionState::Initializing
            | Z300SessionState::Ready
            | Z300SessionState::Scanning
            | Z300SessionState::Calibrating
            | Z300SessionState::RecoveryRequired,
            Z300SessionEvent::BeginCleanup,
        ) => Z300SessionState::CleaningUp,
        (Z300SessionState::CleaningUp, Z300SessionEvent::CleanupSucceeded) => {
            Z300SessionState::Idle
        }
        (
            Z300SessionState::Initializing
            | Z300SessionState::Ready
            | Z300SessionState::Scanning
            | Z300SessionState::Calibrating,
            Z300SessionEvent::OperationFailed,
        )
        | (Z300SessionState::CleaningUp, Z300SessionEvent::CleanupFailed) => {
            Z300SessionState::RecoveryRequired
        }
        _ => {
            return Err(Z300SessionTransitionError { state, event });
        }
    };

    Ok(next_state)
}

fn read_u16(data: &[u8], offset: usize) -> u16 {
    u16::from_le_bytes([data[offset], data[offset + 1]])
}

fn read_u32(data: &[u8], offset: usize) -> u32 {
    u32::from_le_bytes([
        data[offset],
        data[offset + 1],
        data[offset + 2],
        data[offset + 3],
    ])
}

fn encode_z300_calibration_header(header: Z300CalibrationHeader) -> [u8; 32] {
    let mut encoded = [0_u8; CALIBRATION_HEADER_LENGTH];
    for (channel_index, channel_offset) in header.channel_offsets.into_iter().enumerate() {
        let offset = channel_index * 2;
        encoded[offset..offset + 2].copy_from_slice(&channel_offset.to_le_bytes());
    }
    for (channel_index, channel_gain) in header.channel_gains.into_iter().enumerate() {
        let offset = 6 + channel_index * 2;
        encoded[offset..offset + 2].copy_from_slice(&channel_gain.to_le_bytes());
    }
    encoded[12..14].copy_from_slice(&header.resolution_dots_per_inch.to_le_bytes());
    encoded[16..20].copy_from_slice(&header.format_version.to_le_bytes());
    encoded[20..24].copy_from_slice(&header.sample_word_count.to_le_bytes());
    encoded[24..28].copy_from_slice(&header.pixels_per_channel.to_le_bytes());
    encoded
}

fn optical_black_channel_averages(reference: &[u8]) -> Result<[i32; 3], Z300CalibrationTableError> {
    let final_word_index = CALIBRATION_OPTICAL_BLACK_START_WORD
        + (CALIBRATION_OPTICAL_BLACK_SAMPLE_COUNT - 1) * CALIBRATION_CHANNEL_COUNT as usize
        + CALIBRATION_CHANNEL_COUNT as usize;
    let required_length = final_word_index
        .checked_mul(CALIBRATION_SENSOR_WORD_LENGTH)
        .ok_or(Z300CalibrationTableError::InvalidOpticalBlackReference)?;
    if reference.len() < required_length
        || !reference
            .len()
            .is_multiple_of(CALIBRATION_SENSOR_WORD_LENGTH)
    {
        return Err(Z300CalibrationTableError::InvalidOpticalBlackReference);
    }

    let mut averages = [0_i32; 3];
    for (channel_index, average) in averages.iter_mut().enumerate() {
        let total: u32 = (0..CALIBRATION_OPTICAL_BLACK_SAMPLE_COUNT)
            .map(|sample_index| {
                let word_index = CALIBRATION_OPTICAL_BLACK_START_WORD
                    + sample_index * CALIBRATION_CHANNEL_COUNT as usize
                    + channel_index;
                u32::from(read_u16(
                    reference,
                    word_index * CALIBRATION_SENSOR_WORD_LENGTH,
                ))
            })
            .sum();
        *average = (total / CALIBRATION_OPTICAL_BLACK_SAMPLE_COUNT as u32) as i32;
    }
    Ok(averages)
}

fn derive_calibration_channel_offsets(
    lower_averages: [i32; 3],
    upper_averages: [i32; 3],
    dark_target_passes: u8,
) -> Result<[u16; 3], Z300CalibrationTableError> {
    let mut offsets = [0_u16; 3];
    for channel_index in 0..3 {
        let span = upper_averages[channel_index] - lower_averages[channel_index];
        if span <= 0 {
            return Err(Z300CalibrationTableError::InvalidOpticalBlackRange);
        }
        let zero_adjustment =
            -upper_averages[channel_index] * CALIBRATION_ANALOG_REFERENCE_SPAN / span;
        let mut offset = encode_analog_front_end_offset(255 + zero_adjustment);
        let dark_adjustment = CALIBRATION_DARK_TARGET * CALIBRATION_ANALOG_REFERENCE_SPAN / span;
        for _ in 0..dark_target_passes {
            offset = encode_analog_front_end_offset(
                decode_analog_front_end_offset(offset) + dark_adjustment,
            );
        }
        offsets[channel_index] = offset;
    }
    Ok(offsets)
}

fn encode_analog_front_end_offset(offset: i32) -> u16 {
    let clamped_offset = offset.clamp(-255, 255);
    if clamped_offset < 0 {
        (256 - clamped_offset) as u16
    } else {
        clamped_offset as u16
    }
}

fn decode_analog_front_end_offset(offset: u16) -> i32 {
    if offset > 255 {
        256 - i32::from(offset)
    } else {
        i32::from(offset)
    }
}

fn grouped_white_channel_maxima(reference: &[u8]) -> Result<[u16; 3], Z300CalibrationTableError> {
    if !reference
        .len()
        .is_multiple_of(CALIBRATION_SENSOR_WORD_LENGTH)
    {
        return Err(Z300CalibrationTableError::InvalidWhiteReference);
    }
    let word_count = reference.len() / CALIBRATION_SENSOR_WORD_LENGTH;
    if !word_count.is_multiple_of(CALIBRATION_CHANNEL_COUNT as usize) {
        return Err(Z300CalibrationTableError::InvalidWhiteReference);
    }
    let pixel_count = word_count / CALIBRATION_CHANNEL_COUNT as usize;
    if pixel_count < 4 {
        return Err(Z300CalibrationTableError::InvalidWhiteReference);
    }

    let mut maxima = [0_u16; 3];
    for (channel_index, maximum) in maxima.iter_mut().enumerate() {
        for pixel_index in (0..=pixel_count - 4).step_by(4) {
            let total: u32 = (0..4)
                .map(|group_index| {
                    let word_index = (pixel_index + group_index)
                        * CALIBRATION_CHANNEL_COUNT as usize
                        + channel_index;
                    u32::from(read_u16(
                        reference,
                        word_index * CALIBRATION_SENSOR_WORD_LENGTH,
                    ))
                })
                .sum();
            *maximum = (*maximum).max((total / 4) as u16);
        }
    }
    Ok(maxima)
}

fn derive_calibration_channel_gain(white_maximum: u16) -> Option<u16> {
    if white_maximum == 0 {
        return None;
    }
    let desired_gain = 65_536.0 / f64::from(white_maximum);
    let initial_code = encode_analog_front_end_gain(desired_gain);
    let effective_gain = 5.85 / (5.85 - 4.85 * f64::from(initial_code) / 63.0);
    let post_gain = effective_gain * 100.0 / 100.0;
    if effective_gain == post_gain {
        Some(initial_code)
    } else {
        Some(encode_analog_front_end_gain(post_gain))
    }
}

fn encode_analog_front_end_gain(desired_gain: f64) -> u16 {
    (75.6 - 75.6 / desired_gain).trunc().clamp(0.0, 63.0) as u16
}

fn validate_z300_calibration_table(
    table: &[u8],
    resolution: Z300ScanResolution,
) -> Result<Z300CalibrationHeader, Z300CalibrationTableError> {
    let header = parse_z300_calibration_header(table)?;
    let parameters = z300_scan_parameters(resolution);
    if header.resolution_dots_per_inch != parameters.resolution_dots_per_inch {
        return Err(Z300CalibrationTableError::ResolutionMismatch);
    }
    if header.pixels_per_channel != parameters.pixel_width {
        return Err(Z300CalibrationTableError::InvalidPixelCount);
    }
    Ok(header)
}

fn z300_calibration_table_length(
    header: Z300CalibrationHeader,
) -> Result<usize, Z300CalibrationTableError> {
    usize::try_from(header.sample_word_count)
        .ok()
        .and_then(|sample_word_count| sample_word_count.checked_mul(CALIBRATION_WORD_LENGTH))
        .and_then(|sample_length| CALIBRATION_HEADER_LENGTH.checked_add(sample_length))
        .ok_or(Z300CalibrationTableError::InvalidSampleCount)
}

fn validate_z300_calibration_flash_progress(
    plan: &Z300CalibrationFlashPlan,
    progress: Z300CalibrationFlashProgress,
) -> Result<(), Z300CalibrationFlashPlanError> {
    let operation_count = u32::try_from(plan.operations.len())
        .map_err(|_| Z300CalibrationFlashPlanError::InvalidProgress)?;
    if progress.next_operation_index > operation_count {
        return Err(Z300CalibrationFlashPlanError::InvalidProgress);
    }

    let state_is_consistent = match progress.state {
        Z300CalibrationFlashTransactionState::OriginalCalibrationIntact => {
            progress.next_operation_index <= 1
        }
        Z300CalibrationFlashTransactionState::MutationInProgress => {
            progress.next_operation_index > 0 && progress.next_operation_index < operation_count
        }
        Z300CalibrationFlashTransactionState::RecoveryRequired => {
            progress.next_operation_index > 0 && progress.next_operation_index < operation_count
        }
        Z300CalibrationFlashTransactionState::Verified => {
            progress.next_operation_index == operation_count && !progress.operation_in_flight
        }
    };
    if !state_is_consistent {
        return Err(Z300CalibrationFlashPlanError::InvalidProgress);
    }

    Ok(())
}

fn advance_z300_calibration_flash_progress(
    plan: &Z300CalibrationFlashPlan,
    progress: Z300CalibrationFlashProgress,
    state: Z300CalibrationFlashTransactionState,
) -> Result<Z300CalibrationFlashAdvance, Z300CalibrationFlashPlanError> {
    let next_operation_index = progress
        .next_operation_index
        .checked_add(1)
        .ok_or(Z300CalibrationFlashPlanError::InvalidProgress)?;
    let operation_count = u32::try_from(plan.operations.len())
        .map_err(|_| Z300CalibrationFlashPlanError::InvalidProgress)?;
    if next_operation_index > operation_count
        || (state == Z300CalibrationFlashTransactionState::Verified
            && next_operation_index != operation_count)
        || (state != Z300CalibrationFlashTransactionState::Verified
            && next_operation_index == operation_count)
    {
        return Err(Z300CalibrationFlashPlanError::InvalidProgress);
    }

    Ok(Z300CalibrationFlashAdvance {
        progress: Z300CalibrationFlashProgress {
            state,
            next_operation_index,
            operation_in_flight: false,
        },
        status: Z300CalibrationFlashAdvanceStatus::Advanced,
    })
}

fn z300_calibration_flash_backup_is_valid(
    plan: &Z300CalibrationFlashPlan,
    readback: &[u8],
) -> bool {
    if readback.len() != plan.bank_length as usize {
        return false;
    }
    let Ok(header) = validate_z300_calibration_table(readback, plan.resolution) else {
        return false;
    };
    matches!(
        z300_calibration_table_length(header),
        Ok(table_length) if table_length == plan.used_table_length as usize
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    fn synthetic_calibration_table(
        resolution_dots_per_inch: u16,
        pixels_per_channel: u32,
    ) -> Vec<u8> {
        let sample_word_count = pixels_per_channel * CALIBRATION_CHANNEL_COUNT;
        let mut data = vec![0; CALIBRATION_HEADER_LENGTH];
        data[0..2].copy_from_slice(&11_u16.to_le_bytes());
        data[2..4].copy_from_slice(&22_u16.to_le_bytes());
        data[4..6].copy_from_slice(&33_u16.to_le_bytes());
        data[6..8].copy_from_slice(&44_u16.to_le_bytes());
        data[8..10].copy_from_slice(&55_u16.to_le_bytes());
        data[10..12].copy_from_slice(&66_u16.to_le_bytes());
        data[12..14].copy_from_slice(&resolution_dots_per_inch.to_le_bytes());
        data[16..20].copy_from_slice(&CALIBRATION_FORMAT_VERSION.to_le_bytes());
        data[20..24].copy_from_slice(&sample_word_count.to_le_bytes());
        data[24..28].copy_from_slice(&pixels_per_channel.to_le_bytes());

        for sample_index in 0..sample_word_count {
            data.extend_from_slice(&sample_index.to_le_bytes());
        }

        data
    }

    fn synthetic_optical_black_reference(channel_values: [u16; 3]) -> Vec<u8> {
        let mut words = vec![0_u16; 512];
        for sample_index in 0..CALIBRATION_OPTICAL_BLACK_SAMPLE_COUNT {
            for (channel_index, channel_value) in channel_values.into_iter().enumerate() {
                let word_index = CALIBRATION_OPTICAL_BLACK_START_WORD
                    + sample_index * CALIBRATION_CHANNEL_COUNT as usize
                    + channel_index;
                words[word_index] = channel_value;
            }
        }
        words.into_iter().flat_map(u16::to_le_bytes).collect()
    }

    fn synthetic_white_reference(channel_maxima: [u16; 3]) -> Vec<u8> {
        (0..4)
            .flat_map(|_| channel_maxima)
            .flat_map(u16::to_le_bytes)
            .collect()
    }

    fn synthetic_dark_references(resolution: Z300ScanResolution) -> Vec<u8> {
        let parameters = z300_scan_parameters(resolution);
        let sample_word_count = parameters.pixel_width * CALIBRATION_CHANNEL_COUNT;
        let line_offsets = [15_u16, 0, 14, 1, 13, 2, 12, 3, 11, 4, 10, 5, 9, 6, 8, 7];
        let mut references = Vec::with_capacity(
            sample_word_count as usize
                * CALIBRATION_SENSOR_WORD_LENGTH
                * CALIBRATION_DARK_LINE_COUNT,
        );
        for line_offset in line_offsets {
            for sample_index in 0..sample_word_count {
                references.extend_from_slice(
                    &(u16::try_from(sample_index).expect("sample index must fit") + line_offset)
                        .to_le_bytes(),
                );
            }
        }
        references
    }

    fn synthetic_calibration_artifact(resolution: Z300ScanResolution) -> Z300CalibrationArtifact {
        let (lower, upper, white) = match resolution {
            Z300ScanResolution::Dpi300 => (
                [13_746, 8_865, 8_959],
                [25_096, 15_493, 15_490],
                [28_993, 48_921, 49_734],
            ),
            Z300ScanResolution::Dpi600 => (
                [12_118, 7_445, 7_658],
                [21_983, 13_078, 13_202],
                [32_939, 57_995, 59_004],
            ),
        };
        build_z300_calibration_artifact(
            resolution,
            &synthetic_optical_black_reference(lower),
            &synthetic_optical_black_reference(upper),
            &synthetic_white_reference(white),
            &synthetic_dark_references(resolution),
        )
        .expect("synthetic calibration must build")
    }

    fn complete_planned_flash_operation(
        plan: &Z300CalibrationFlashPlan,
        progress: Z300CalibrationFlashProgress,
    ) -> Z300CalibrationFlashProgress {
        let in_flight = begin_z300_calibration_flash_operation(plan, progress)
            .expect("planned operation must begin");
        let operation = plan.operations[in_flight.next_operation_index as usize];
        let outcome = match operation.kind {
            Z300CalibrationFlashOperationKind::BackupBank
            | Z300CalibrationFlashOperationKind::VerifyBank => {
                Z300CalibrationFlashOperationOutcome::Readback(&plan.expected_bank_data)
            }
            Z300CalibrationFlashOperationKind::EraseSector
            | Z300CalibrationFlashOperationKind::WriteChunk => {
                Z300CalibrationFlashOperationOutcome::Completed
            }
        };
        let advance = advance_z300_calibration_flash_transaction(plan, in_flight, outcome)
            .expect("planned operation must advance");
        assert_eq!(advance.status, Z300CalibrationFlashAdvanceStatus::Advanced);
        advance.progress
    }

    #[test]
    fn profile_declares_only_observed_resolutions() {
        let profile = plustek_ephoto_z300_profile();

        assert_eq!(profile.validate(), Ok(()));
        assert_eq!(profile.scan_modes.len(), 2);
        assert_eq!(profile.scan_modes[0].horizontal_dots_per_inch, 300);
        assert_eq!(profile.scan_modes[1].horizontal_dots_per_inch, 600);
    }

    #[test]
    fn exposes_resolution_geometry_without_a_captured_fixture() {
        let parameters_300 = z300_scan_parameters(Z300ScanResolution::Dpi300);
        let parameters_600 = z300_scan_parameters(Z300ScanResolution::Dpi600);

        assert_eq!(parameters_300.pixel_width, 2_550);
        assert_eq!(parameters_300.lines_per_bulk_read, 8);
        assert_eq!(parameters_300.bulk_read_length, 61_200);
        assert_eq!(parameters_300.postfeed_line_count, 1_200);
        assert_eq!(parameters_300.calibration_flash_address, 0x0002_0000);
        assert_eq!(parameters_600.pixel_width, 5_100);
        assert_eq!(parameters_600.lines_per_bulk_read, 4);
        assert_eq!(parameters_600.bulk_read_length, 61_200);
        assert_eq!(parameters_600.postfeed_line_count, 2_352);
        assert_eq!(parameters_600.calibration_flash_address, 0x0003_0000);
    }

    #[test]
    fn encodes_bulk_descriptor_in_little_endian_order() {
        let encoded = encode_z300_transfer_descriptor(Z300TransferDescriptor {
            address: 0x1001_4000,
            length: 31_080,
        });

        assert_eq!(encoded, [0x00, 0x40, 0x01, 0x10, 0x68, 0x79, 0x00, 0x00]);
    }

    #[test]
    fn generates_resolution_specific_timing_tables() {
        let table_300 = z300_scan_timing_table(Z300ScanResolution::Dpi300);
        let table_600 = z300_scan_timing_table(Z300ScanResolution::Dpi600);

        assert_eq!(table_300.len(), 512);
        assert_eq!(
            &table_300[0..8],
            &[0x29, 0x64, 0xf0, 0x13, 0x1a, 0x0f, 0xd7, 0x0c]
        );
        assert_eq!(&table_300[8..12], &[0xb8, 0x0b, 0xb8, 0x0b]);
        assert_eq!(table_600.len(), 512);
        assert_eq!(&table_600[0..6], &[0x3d, 0x96, 0xf0, 0x55, 0xf0, 0x55]);
    }

    #[test]
    fn generates_linear_gamma_ramp() {
        let ramp = z300_linear_gamma_ramp();

        assert_eq!(ramp.len(), 512);
        assert_eq!(&ramp[0..6], &[0, 0, 1, 0, 2, 0]);
        assert_eq!(&ramp[508..512], &[254, 0, 255, 0]);
    }

    #[test]
    fn parses_document_sensor_bit_and_marker() {
        assert_eq!(parse_z300_document_presence(&[0xd0, 0x55]), Ok(true));
        assert_eq!(parse_z300_document_presence(&[0xd8, 0x55]), Ok(false));
        assert_eq!(
            parse_z300_document_presence(&[0xd0]),
            Err(Z300DocumentSensorError::InvalidLength)
        );
        assert_eq!(
            parse_z300_document_presence(&[0xd0, 0x00]),
            Err(Z300DocumentSensorError::InvalidMarker)
        );
    }

    #[test]
    fn parses_scan_end_signal_without_guessing_image_content() {
        assert_eq!(parse_z300_scan_end_signal(&[0x33, 0x55]), Ok(false));
        assert_eq!(parse_z300_scan_end_signal(&[0xf3, 0x55]), Ok(true));
        assert_eq!(
            parse_z300_scan_end_signal(&[0xf3]),
            Err(Z300DocumentSensorError::InvalidLength)
        );
    }

    #[test]
    fn distinguishes_qualified_m21_from_recognized_m11() {
        let m11 = plustek_ephoto_z300_variant(0x07b3, 0x131c).expect("M11 must be recognized");
        let m21 = plustek_ephoto_z300_variant(0x07b3, 0x143d).expect("M21 must be recognized");

        assert_eq!(m11.support_status, DeviceSupportStatus::Recognized);
        assert_eq!(m21.support_status, DeviceSupportStatus::Qualification);
        assert_eq!(plustek_ephoto_z300_variant(0x07b3, 0xffff), None);
    }

    #[test]
    fn scan_session_returns_to_idle_through_cleanup() {
        let state = transition_z300_session(
            Z300SessionState::Idle,
            Z300SessionEvent::BeginInitialization,
        )
        .and_then(|state| transition_z300_session(state, Z300SessionEvent::InitializationSucceeded))
        .and_then(|state| transition_z300_session(state, Z300SessionEvent::BeginScan))
        .and_then(|state| transition_z300_session(state, Z300SessionEvent::OperationSucceeded))
        .and_then(|state| transition_z300_session(state, Z300SessionEvent::BeginCleanup))
        .and_then(|state| transition_z300_session(state, Z300SessionEvent::CleanupSucceeded));

        assert_eq!(state, Ok(Z300SessionState::Idle));
    }

    #[test]
    fn failed_operation_requires_recovery_and_cleanup() {
        let failed = transition_z300_session(
            Z300SessionState::Scanning,
            Z300SessionEvent::OperationFailed,
        );
        let cleaning =
            failed.and_then(|state| transition_z300_session(state, Z300SessionEvent::BeginCleanup));

        assert_eq!(cleaning, Ok(Z300SessionState::CleaningUp));
    }

    #[test]
    fn rejects_scan_before_initialization() {
        assert_eq!(
            transition_z300_session(Z300SessionState::Idle, Z300SessionEvent::BeginScan),
            Err(Z300SessionTransitionError {
                state: Z300SessionState::Idle,
                event: Z300SessionEvent::BeginScan,
            })
        );
    }

    #[test]
    fn parses_calibration_header_without_retaining_captured_data() {
        let data = synthetic_calibration_table(300, 2_550);
        let header = parse_z300_calibration_header(&data).expect("header must be valid");

        assert_eq!(header.channel_offsets, [11, 22, 33]);
        assert_eq!(header.channel_gains, [44, 55, 66]);
        assert_eq!(header.resolution_dots_per_inch, 300);
        assert_eq!(header.sample_word_count, 7_650);
        assert_eq!(header.pixels_per_channel, 2_550);
    }

    #[test]
    fn builds_exact_300_dpi_calibration_header_from_derived_algorithm() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi300);

        assert_eq!(artifact.header.channel_offsets, [277, 289, 294]);
        assert_eq!(artifact.header.channel_gains, [42, 19, 18]);
        assert_eq!(artifact.flash_address, 0x0002_0000);
        assert_eq!(artifact.flash_capacity, 32_768);
        assert_eq!(artifact.flash_sector_count, 8);
        assert_eq!(artifact.table_data.len(), 30_632);
        assert_eq!(artifact.packed_upload.len(), 31_080);
        assert_eq!(
            &artifact.table_data[..32],
            &[
                0x15, 0x01, 0x21, 0x01, 0x26, 0x01, 0x2a, 0x00, 0x13, 0x00, 0x12, 0x00, 0x2c, 0x01,
                0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0xe2, 0x1d, 0x00, 0x00, 0xf6, 0x09, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00,
            ]
        );
    }

    #[test]
    fn derives_staged_300_dpi_analog_front_end_values() {
        let preliminary_lower = synthetic_optical_black_reference([6_539, 6_800, 7_058]);
        let preliminary_upper = synthetic_optical_black_reference([11_509, 11_760, 12_011]);
        let final_lower = synthetic_optical_black_reference([13_746, 8_865, 8_959]);
        let final_upper = synthetic_optical_black_reference([25_096, 15_493, 15_490]);
        let white = synthetic_white_reference([28_993, 48_921, 49_734]);

        assert_eq!(
            derive_z300_optical_black_offsets(&preliminary_lower, &preliminary_upper, 0),
            Ok([295, 302, 308])
        );
        assert_eq!(
            derive_z300_optical_black_offsets(&final_lower, &final_upper, 0),
            Ok([281, 297, 302])
        );
        assert_eq!(
            derive_z300_optical_black_offsets(&final_lower, &final_upper, 1),
            Ok([279, 293, 298])
        );
        assert_eq!(
            derive_z300_optical_black_offsets(&final_lower, &final_upper, 2),
            Ok([277, 289, 294])
        );
        assert_eq!(derive_z300_white_gains(&white), Ok([42, 19, 18]));
    }

    #[test]
    fn builds_exact_600_dpi_calibration_header_from_derived_algorithm() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi600);

        assert_eq!(artifact.header.channel_offsets, [278, 285, 293]);
        assert_eq!(artifact.header.channel_gains, [36, 8, 7]);
        assert_eq!(artifact.flash_address, 0x0003_0000);
        assert_eq!(artifact.flash_capacity, 65_536);
        assert_eq!(artifact.flash_sector_count, 16);
        assert_eq!(artifact.table_data.len(), 61_232);
        assert_eq!(artifact.packed_upload.len(), 62_168);
        assert_eq!(
            &artifact.table_data[..32],
            &[
                0x16, 0x01, 0x1d, 0x01, 0x25, 0x01, 0x24, 0x00, 0x08, 0x00, 0x07, 0x00, 0x58, 0x02,
                0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0xc4, 0x3b, 0x00, 0x00, 0xec, 0x13, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00,
            ]
        );
    }

    #[test]
    fn plans_exact_flash_boundaries_for_both_resolutions() {
        for (resolution, sector_count, write_count, final_write_length, operation_count) in [
            (
                Z300ScanResolution::Dpi300,
                8_u32,
                479_usize,
                40_u32,
                489_usize,
            ),
            (
                Z300ScanResolution::Dpi600,
                16_u32,
                957_usize,
                48_u32,
                975_usize,
            ),
        ] {
            let artifact = synthetic_calibration_artifact(resolution);
            let plan = plan_z300_calibration_flash_transaction(resolution, &artifact)
                .expect("synthetic artifact must produce a safe plan");
            let operations = plan.operations();

            assert_eq!(plan.resolution(), resolution);
            assert_eq!(plan.bank_address(), artifact.flash_address);
            assert_eq!(plan.bank_length(), artifact.flash_capacity);
            assert_eq!(plan.used_table_length(), artifact.table_data.len() as u32);
            assert_eq!(plan.sector_length(), 4_096);
            assert_eq!(plan.erase_sector_count(), sector_count);
            assert_eq!(plan.write_chunk_length(), 64);
            assert_eq!(operations.len(), operation_count);
            assert_eq!(
                operations.first(),
                Some(&Z300CalibrationFlashOperation {
                    kind: Z300CalibrationFlashOperationKind::BackupBank,
                    address: artifact.flash_address,
                    length: artifact.flash_capacity,
                    table_offset: 0,
                })
            );

            let erase_end = 1 + sector_count as usize;
            let erase_operations = &operations[1..erase_end];
            assert_eq!(erase_operations.len(), sector_count as usize);
            for (sector_index, operation) in erase_operations.iter().enumerate() {
                assert_eq!(
                    operation.kind,
                    Z300CalibrationFlashOperationKind::EraseSector
                );
                assert_eq!(operation.length, 4_096);
                assert_eq!(operation.address % 4_096, 0);
                assert_eq!(
                    operation.address,
                    artifact.flash_address + sector_index as u32 * 4_096
                );
            }
            assert_eq!(
                erase_operations
                    .last()
                    .expect("erase operations must exist")
                    .address
                    + 4_096,
                artifact.flash_address + artifact.flash_capacity
            );

            let write_operations = &operations[erase_end..operations.len() - 1];
            assert_eq!(write_operations.len(), write_count);
            assert_eq!(
                write_operations.last().expect("write must exist").length,
                final_write_length
            );
            for (write_index, operation) in write_operations.iter().enumerate() {
                let expected_offset = write_index as u32 * 64;
                assert_eq!(
                    operation.kind,
                    Z300CalibrationFlashOperationKind::WriteChunk
                );
                assert_eq!(operation.table_offset, expected_offset);
                assert_eq!(operation.address, artifact.flash_address + expected_offset);
                assert!(operation.length <= 64);
                assert!(
                    operation.address + operation.length
                        <= artifact.flash_address + artifact.flash_capacity
                );
            }
            assert_eq!(
                write_operations
                    .iter()
                    .map(|operation| operation.length)
                    .sum::<u32>(),
                artifact.table_data.len() as u32
            );
            assert_eq!(
                operations.last(),
                Some(&Z300CalibrationFlashOperation {
                    kind: Z300CalibrationFlashOperationKind::VerifyBank,
                    address: artifact.flash_address,
                    length: artifact.flash_capacity,
                    table_offset: 0,
                })
            );
        }
    }

    #[test]
    fn rejects_artifacts_that_do_not_match_fixed_flash_geometry() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi300);

        let mut changed = artifact.clone();
        changed.header.channel_offsets[0] ^= 1;
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::HeaderMismatch)
        );

        let mut changed = artifact.clone();
        changed.flash_address += 4_096;
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::FlashAddressMismatch)
        );

        let mut changed = artifact.clone();
        changed.flash_capacity -= 4_096;
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::FlashCapacityMismatch)
        );

        let mut changed = artifact.clone();
        changed.flash_sector_count -= 1;
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::FlashSectorCountMismatch)
        );

        let mut changed = artifact.clone();
        changed.table_data.push(0);
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::TableLengthMismatch)
        );

        let mut changed = artifact;
        changed.packed_upload[0] ^= 1;
        assert_eq!(
            plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &changed),
            Err(Z300CalibrationFlashPlanError::PackedUploadMismatch)
        );
    }

    #[test]
    fn every_flash_operation_failure_has_a_safe_recovery_state() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi600);
        let plan = plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi600, &artifact)
            .expect("synthetic artifact must produce a safe plan");
        let mut progress = initial_z300_calibration_flash_progress();

        for operation_index in 0..plan.operations.len() {
            let operation = plan.operations[operation_index];
            let in_flight = begin_z300_calibration_flash_operation(&plan, progress)
                .expect("each planned operation must begin");
            assert_eq!(in_flight.next_operation_index as usize, operation_index);

            let failed = advance_z300_calibration_flash_transaction(
                &plan,
                in_flight,
                Z300CalibrationFlashOperationOutcome::Failed,
            )
            .expect("transport failure must produce a safety state");
            assert_eq!(
                failed.status,
                Z300CalibrationFlashAdvanceStatus::OperationFailed
            );
            assert_eq!(
                failed.progress.state,
                if operation.kind == Z300CalibrationFlashOperationKind::BackupBank {
                    Z300CalibrationFlashTransactionState::OriginalCalibrationIntact
                } else {
                    Z300CalibrationFlashTransactionState::RecoveryRequired
                }
            );

            let interrupted_in_flight = interrupt_z300_calibration_flash_transaction(in_flight);
            assert_eq!(interrupted_in_flight.state, failed.progress.state);

            let outcome = match operation.kind {
                Z300CalibrationFlashOperationKind::BackupBank
                | Z300CalibrationFlashOperationKind::VerifyBank => {
                    Z300CalibrationFlashOperationOutcome::Readback(&plan.expected_bank_data)
                }
                Z300CalibrationFlashOperationKind::EraseSector
                | Z300CalibrationFlashOperationKind::WriteChunk => {
                    Z300CalibrationFlashOperationOutcome::Completed
                }
            };
            progress = advance_z300_calibration_flash_transaction(&plan, in_flight, outcome)
                .expect("successful fake operation must advance")
                .progress;

            let interrupted_after = interrupt_z300_calibration_flash_transaction(progress);
            assert_eq!(
                interrupted_after.state,
                match operation.kind {
                    Z300CalibrationFlashOperationKind::BackupBank => {
                        Z300CalibrationFlashTransactionState::OriginalCalibrationIntact
                    }
                    Z300CalibrationFlashOperationKind::EraseSector
                    | Z300CalibrationFlashOperationKind::WriteChunk => {
                        Z300CalibrationFlashTransactionState::RecoveryRequired
                    }
                    Z300CalibrationFlashOperationKind::VerifyBank => {
                        Z300CalibrationFlashTransactionState::Verified
                    }
                }
            );
        }

        assert_eq!(
            progress.state,
            Z300CalibrationFlashTransactionState::Verified
        );
        assert_eq!(
            progress.next_operation_index as usize,
            plan.operations.len()
        );
    }

    #[test]
    fn requires_a_valid_backup_and_full_bank_verification() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi300);
        let plan = plan_z300_calibration_flash_transaction(Z300ScanResolution::Dpi300, &artifact)
            .expect("synthetic artifact must produce a safe plan");

        let backup_in_flight = begin_z300_calibration_flash_operation(
            &plan,
            initial_z300_calibration_flash_progress(),
        )
        .expect("backup must begin");
        let rejected_backup = advance_z300_calibration_flash_transaction(
            &plan,
            backup_in_flight,
            Z300CalibrationFlashOperationOutcome::Readback(&plan.expected_bank_data[..32]),
        )
        .expect("short backup must be classified");
        assert_eq!(
            rejected_backup.status,
            Z300CalibrationFlashAdvanceStatus::BackupRejected
        );
        assert_eq!(
            rejected_backup.progress.state,
            Z300CalibrationFlashTransactionState::OriginalCalibrationIntact
        );
        assert_eq!(rejected_backup.progress.next_operation_index, 0);

        let mut progress = initial_z300_calibration_flash_progress();
        while progress.next_operation_index as usize + 1 < plan.operations.len() {
            progress = complete_planned_flash_operation(&plan, progress);
        }
        assert_eq!(
            plan.operations[progress.next_operation_index as usize].kind,
            Z300CalibrationFlashOperationKind::VerifyBank
        );

        let mut mismatched_readback = plan.expected_bank_data.clone();
        let trailing_index = plan.used_table_length as usize + 1;
        mismatched_readback[trailing_index] = 0;
        assert!(!z300_calibration_flash_readback_matches(
            &plan,
            &mismatched_readback
        ));

        let verify_in_flight = begin_z300_calibration_flash_operation(&plan, progress)
            .expect("verification must begin");
        let rejected_verification = advance_z300_calibration_flash_transaction(
            &plan,
            verify_in_flight,
            Z300CalibrationFlashOperationOutcome::Readback(&mismatched_readback),
        )
        .expect("mismatched verification must be classified");
        assert_eq!(
            rejected_verification.status,
            Z300CalibrationFlashAdvanceStatus::VerificationFailed
        );
        assert_eq!(
            rejected_verification.progress.state,
            Z300CalibrationFlashTransactionState::RecoveryRequired
        );

        assert!(z300_calibration_flash_readback_matches(
            &plan,
            &plan.expected_bank_data
        ));
        let verified = advance_z300_calibration_flash_transaction(
            &plan,
            verify_in_flight,
            Z300CalibrationFlashOperationOutcome::Readback(&plan.expected_bank_data),
        )
        .expect("matching verification must advance");
        assert_eq!(verified.status, Z300CalibrationFlashAdvanceStatus::Advanced);
        assert_eq!(
            verified.progress.state,
            Z300CalibrationFlashTransactionState::Verified
        );
    }

    #[test]
    fn trims_four_dark_samples_from_each_end() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi300);
        let first_word = read_u32(&artifact.table_data, CALIBRATION_HEADER_LENGTH);
        let last_word = read_u32(
            &artifact.table_data,
            artifact.table_data.len() - CALIBRATION_WORD_LENGTH,
        );

        assert_eq!(first_word, 0x4000_0007);
        assert_eq!(last_word, 0x4000_1de8);
    }

    #[test]
    fn rejects_malformed_calibration_acquisition_inputs() {
        let dark_references = synthetic_dark_references(Z300ScanResolution::Dpi300);
        let lower = synthetic_optical_black_reference([100, 100, 100]);
        let upper = synthetic_optical_black_reference([100, 100, 100]);
        let white = synthetic_white_reference([1, 1, 1]);

        assert_eq!(
            build_z300_calibration_artifact(
                Z300ScanResolution::Dpi300,
                &[0; 4],
                &upper,
                &white,
                &dark_references,
            ),
            Err(Z300CalibrationTableError::InvalidOpticalBlackReference)
        );
        assert_eq!(
            build_z300_calibration_artifact(
                Z300ScanResolution::Dpi300,
                &lower,
                &upper,
                &white,
                &dark_references,
            ),
            Err(Z300CalibrationTableError::InvalidOpticalBlackRange)
        );
        assert_eq!(
            build_z300_calibration_artifact(
                Z300ScanResolution::Dpi300,
                &lower,
                &synthetic_optical_black_reference([200, 200, 200]),
                &[],
                &dark_references,
            ),
            Err(Z300CalibrationTableError::InvalidWhiteReference)
        );
        assert_eq!(
            build_z300_calibration_artifact(
                Z300ScanResolution::Dpi300,
                &lower,
                &synthetic_optical_black_reference([200, 200, 200]),
                &white,
                &dark_references[..dark_references.len() - 1],
            ),
            Err(Z300CalibrationTableError::InvalidDarkReferences)
        );
    }

    #[test]
    fn compares_generated_calibration_with_full_flash_readback() {
        let artifact = synthetic_calibration_artifact(Z300ScanResolution::Dpi600);
        let mut readback = artifact.table_data.clone();
        readback.resize(artifact.flash_capacity as usize, 0xff);

        assert_eq!(
            z300_calibration_readback_matches(
                &artifact.table_data,
                &readback,
                Z300ScanResolution::Dpi600,
            ),
            Ok(true)
        );
        readback[CALIBRATION_HEADER_LENGTH + 100] ^= 1;
        assert_eq!(
            z300_calibration_readback_matches(
                &artifact.table_data,
                &readback,
                Z300ScanResolution::Dpi600,
            ),
            Ok(false)
        );
    }

    #[test]
    fn packs_300_dpi_calibration_into_observed_usb_length() {
        let data = synthetic_calibration_table(300, 2_550);
        let packed = pack_z300_calibration_table(&data).expect("table must pack");

        assert_eq!(packed.len(), 31_080);
        assert_eq!(&packed[0..504], &data[32..536]);
        assert_eq!(&packed[504..512], &[0; 8]);
        assert_eq!(&packed[512..1_016], &data[536..1_040]);
    }

    #[test]
    fn packs_600_dpi_calibration_into_observed_usb_length() {
        let data = synthetic_calibration_table(600, 5_100);
        let packed = pack_z300_calibration_table(&data).expect("table must pack");

        assert_eq!(packed.len(), 62_168);
    }

    #[test]
    fn rejects_calibration_for_a_different_scan_mode() {
        let data = synthetic_calibration_table(300, 2_550);

        assert_eq!(
            pack_z300_calibration_table_for_resolution(&data, Z300ScanResolution::Dpi600),
            Err(Z300CalibrationTableError::ResolutionMismatch)
        );
    }

    #[test]
    fn packs_calibration_for_the_matching_scan_mode() {
        let data = synthetic_calibration_table(600, 5_100);
        let packed = pack_z300_calibration_table_for_resolution(&data, Z300ScanResolution::Dpi600)
            .expect("matching calibration must pack");

        assert_eq!(packed.len(), 62_168);
    }

    #[test]
    fn rejects_inconsistent_calibration_header() {
        let mut data = synthetic_calibration_table(300, 2_550);
        data[20..24].copy_from_slice(&7_649_u32.to_le_bytes());

        assert_eq!(
            pack_z300_calibration_table(&data),
            Err(Z300CalibrationTableError::InvalidSampleCount)
        );
    }
}
