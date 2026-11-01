//! UniFFI boundary for Ivrato's Swift and Kotlin clients.

use ivrato_engine_core as core;
use std::sync::{Arc, Mutex};
use thiserror::Error;

#[derive(Clone, Debug, PartialEq, uniffi::Record)]
pub struct EngineInfo {
    pub schema_version: u32,
    pub engine_version: String,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum DeviceCapability {
    Printing,
    Scanning,
    Calibration,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum DesignCategory {
    Label,
    Image,
    Custom,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintColorMode {
    Color,
    Monochrome,
}

#[derive(Clone, Copy, Debug, PartialEq, uniffi::Record)]
pub struct RgbColor {
    pub red: f64,
    pub green: f64,
    pub blue: f64,
}

#[derive(Clone, Debug, PartialEq, uniffi::Record)]
pub struct PrintMediaOption {
    pub id: String,
    pub name: String,
    pub preview_color: RgbColor,
    pub is_transparent: bool,
}

#[derive(Clone, Debug, PartialEq, uniffi::Record)]
pub struct PrintMediaLayout {
    pub width_millimeters: f64,
    pub height_millimeters: f64,
    pub leading_margin_millimeters: f64,
    pub trailing_margin_millimeters: f64,
    pub alignment_notice: Option<String>,
    pub options: Vec<PrintMediaOption>,
    pub default_option_id: Option<String>,
}

#[derive(Clone, Copy, Debug, PartialEq, uniffi::Record)]
pub struct PrintWidthRange {
    pub minimum_millimeters: f64,
    pub maximum_millimeters: f64,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct RasterGeometry {
    pub width_pixels: u32,
    pub height_pixels: u32,
    pub horizontal_feed_repeat: u32,
}

#[derive(Clone, Debug, PartialEq, uniffi::Record)]
pub struct PrintArea {
    pub id: String,
    pub name: String,
    pub width_millimeters: f64,
    pub height_millimeters: f64,
    pub default_design_category: DesignCategory,
    pub render_pixels_per_millimeter: f64,
    pub color_mode: PrintColorMode,
    pub raster_geometry: RasterGeometry,
    pub media_layout: Option<PrintMediaLayout>,
    pub width_range: Option<PrintWidthRange>,
}

#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct ScanMode {
    pub id: String,
    pub name: String,
    pub horizontal_dots_per_inch: u32,
    pub vertical_dots_per_inch: u32,
}

#[derive(Clone, Debug, PartialEq, uniffi::Record)]
pub struct DeviceProfile {
    pub adapter_identifier: String,
    pub display_name: String,
    pub capabilities: Vec<DeviceCapability>,
    pub print_areas: Vec<PrintArea>,
    pub scan_modes: Vec<ScanMode>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum DeviceSupportStatus {
    Recognized,
    Qualification,
    Verified,
    Supported,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct UsbDeviceIdentity {
    pub vendor_identifier: u16,
    pub product_identifier: u16,
}

#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct Z300Variant {
    pub id: String,
    pub display_name: String,
    pub module_identifier: String,
    pub usb_identity: UsbDeviceIdentity,
    pub support_status: DeviceSupportStatus,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum Z300ScanResolution {
    Dpi300,
    Dpi600,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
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

#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct Z300CalibrationHeader {
    pub channel_offsets: Vec<u16>,
    pub channel_gains: Vec<u16>,
    pub resolution_dots_per_inch: u16,
    pub format_version: u32,
    pub sample_word_count: u32,
    pub pixels_per_channel: u32,
}

#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct Z300CalibrationArtifact {
    pub header: Z300CalibrationHeader,
    pub flash_address: u32,
    pub flash_capacity: u32,
    pub flash_sector_count: u32,
    pub table_data: Vec<u8>,
    pub packed_upload: Vec<u8>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum Z300SessionState {
    Idle,
    Initializing,
    Ready,
    Scanning,
    Calibrating,
    CleaningUp,
    RecoveryRequired,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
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

/// Bluetooth identifiers and family discriminator for the qualified PrintMaker profile.
#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerGattProfile {
    /// HPLPP service identifier.
    pub service_identifier: String,

    /// Host-to-printer characteristic identifier.
    pub transmit_identifier: String,

    /// Printer-to-host characteristic identifier.
    pub receive_identifier: String,

    /// Read-only pairing-control characteristic identifier.
    pub pairing_identifier: String,

    /// Physically observed PrintMaker family identifier.
    pub super_model: u16,
}

/// Parsed PrintMaker service data from one Bluetooth advertisement.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerAdvertisement {
    /// Advertised device-family identifier.
    pub super_model: u16,

    /// Advertised connection and availability flags.
    pub flags: u16,

    /// Optional advertised hardware-family identifier.
    pub sub_model: Option<u16>,
}

/// Negotiated BLE-envelope settings returned by interface configuration.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerInterfaceConfiguration {
    /// Maximum BLE packet size declared by the printer.
    pub packet_size: u16,

    /// Number of response fragments between host acknowledgements.
    pub upstream_acknowledgement_period: u8,
}

/// Negotiated HPLPP settings returned by connection setup.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerConnectionConfiguration {
    /// Maximum complete HPLPP message accepted by the printer.
    pub maximum_target_message_size: u16,

    /// HPLPP security level selected by the printer.
    pub security_level: u8,
}

/// Non-secret identity fields used to qualify a PrintMaker profile.
#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerIdentity {
    /// Printer firmware version.
    pub software_version: Option<String>,

    /// HPLPP protocol version.
    pub protocol_version: Option<u16>,

    /// Firmware-owned device-family name.
    pub immutable_name: Option<String>,

    /// Whether a custom name exists without exposing its value.
    pub custom_name_present: bool,

    /// HPLPP identity security mode.
    pub security_mode: Option<u8>,

    /// Feature-table version.
    pub feature_set_version: Option<u16>,

    /// Identity device-family identifier.
    pub super_model: Option<u16>,

    /// Identity hardware-family identifier.
    pub sub_model: Option<u16>,

    /// Printer hardware revision.
    pub hardware_version: Option<String>,

    /// Firmware setup-state value.
    pub setup_state: Option<u8>,

    /// Whether the printer supplied its born-on timestamp.
    pub born_on_date_present: bool,
}

/// Qualified fixed-width PrintMaker status fields.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerStatus {
    /// Printer-wide status flags.
    pub system_flags: Option<u32>,

    /// Current print-state identifier.
    pub print_status: Option<u8>,

    /// Battery percentage.
    pub battery_level: Option<u8>,

    /// Current print progress percentage.
    pub print_progress: Option<u8>,

    /// Current job identifier, where zero means no active job.
    pub current_job: Option<u16>,

    /// Battery-state identifier.
    pub battery_status: Option<u8>,

    /// Supply-type identifier.
    pub supply_type: Option<u8>,

    /// Supply percentage, physically observed as zero when disconnected.
    pub supply_level: Option<u8>,
}

/// File handle and job identifier allocated by Print Start.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerPrintAllocation {
    /// Ephemeral file handle used for subsequent writes.
    pub file_handle: u8,

    /// Job identifier required for properties and cancellation.
    pub job_identifier: u16,
}

/// Device transfer state returned by a file-write acknowledgement.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintMakerFileWriteStatus {
    /// More JPEG bytes are expected.
    Continue,

    /// The declared JPEG was received completely.
    Complete,

    /// The transfer was cancelled or paused.
    Cancelled,

    /// The transfer failed inside the printer.
    Failed,
}

/// Parsed acknowledgement for one JPEG file-write request.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerFileWriteAcknowledgement {
    /// File handle acknowledged by the printer.
    pub file_handle: u8,

    /// Transfer status returned by the printer.
    pub status: PrintMakerFileWriteStatus,

    /// Authoritative cumulative byte count received by the printer.
    pub received_length: u32,

    /// Total JPEG length expected by the printer.
    pub total_length: u32,
}

/// Printer-originated error details preserved for adapter policy.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerDeviceError {
    /// Command rejected by the printer.
    pub command: u8,

    /// Device-defined reason code.
    pub error_code: u8,
}

/// Unsolicited target event interleaved with request responses.
#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerTargetEvent {
    /// Device-defined target-event identifier.
    pub identifier: u16,

    /// Event-specific bytes retained without unverified interpretation.
    pub payload: Vec<u8>,
}

/// Protocol-level classification for one complete incoming HPLPP message.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintMakerIncomingMessageKind {
    /// Response matching the active request.
    ExpectedResponse,

    /// Printer-originated error for a request.
    DeviceError,

    /// Unsolicited target event interleaved with a response.
    TargetEvent,
}

/// Kind of event emitted while consuming a PrintMaker BLE envelope.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintMakerEnvelopeEventKind {
    /// A standalone transport acknowledgement was received.
    Acknowledgement,

    /// A non-final fragment was accepted.
    FragmentAccepted,

    /// A complete HPLPP message was reassembled.
    Message,
}

/// UniFFI-safe representation of one BLE-envelope decoder event.
#[derive(Clone, Debug, Eq, PartialEq, uniffi::Record)]
pub struct PrintMakerEnvelopeEvent {
    /// Event discriminator.
    pub kind: PrintMakerEnvelopeEventKind,

    /// Whether the native transport must acknowledge this fragment.
    pub acknowledgement_required: bool,

    /// Complete HPLPP message, populated only for `Message`.
    pub message: Option<Vec<u8>>,
}

/// Portable PrintMaker connection and cleanup state.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintMakerSessionState {
    /// No native connection is owned.
    Disconnected,

    /// BLE is connected and interface negotiation is pending.
    ConfiguringInterface,

    /// Interface configuration passed and connection setup is pending.
    ConfiguringConnection,

    /// Identity, status, or print operations may begin.
    Ready,

    /// A print-start response is pending and may already own a device job.
    AllocatingJob,

    /// A known job exists and requires transfer or explicit cleanup.
    JobAllocated,

    /// JPEG bytes are being transferred.
    Transferring,

    /// Transfer completed, but physical completion is not yet proven.
    AwaitingPhysicalCompletion,

    /// A drop acknowledgement and post-drop status are pending.
    DroppingJob,

    /// Cleanup is required before the cartridge can safely be used.
    RecoveryRequired,
}

/// Events accepted by the portable PrintMaker lifecycle.
#[derive(Clone, Copy, Debug, Eq, PartialEq, uniffi::Enum)]
pub enum PrintMakerSessionEvent {
    /// Native transport began connecting.
    BeginConnection,

    /// Interface configuration completed.
    InterfaceConfigured,

    /// HPLPP connection setup completed.
    ConnectionConfigured,

    /// Print allocation began.
    BeginAllocation,

    /// Print allocation returned a file handle and job identifier.
    AllocationSucceeded,

    /// JPEG transfer began.
    BeginTransfer,

    /// JPEG transfer reached its complete acknowledgement.
    TransferSucceeded,

    /// Status polling proved that the physical job is no longer active.
    PhysicalCompletionVerified,

    /// Explicit job cleanup began.
    BeginDrop,

    /// Drop completed and post-drop status proved no current job.
    DropVerified,

    /// The current operation failed.
    OperationFailed,

    /// Native transport disconnected.
    Disconnected,
}

#[derive(Debug, Error, uniffi::Error)]
pub enum EngineError {
    #[error("the requested device profile is not built into this engine")]
    UnknownDeviceProfile,
    #[error("the requested print area is not declared by this device")]
    UnknownPrintArea,
    #[error("the requested dimensions are not declared by this device")]
    UnsupportedDimensions,
    #[error("a built-in device profile failed validation")]
    InvalidBuiltInProfile,
    #[error("the scanner lifecycle event is invalid for its current state")]
    InvalidSessionTransition,
    #[error("the scanner calibration table is malformed or unsupported")]
    InvalidCalibrationTable,
    #[error("the scanner document sensor response is malformed")]
    InvalidDocumentSensorResponse,
    #[error("the PrintMaker protocol message or lifecycle transition is invalid")]
    InvalidPrintMakerProtocol,
}

/// Stateful decoder that keeps incomplete BLE fragments inside the Rust engine.
#[derive(uniffi::Object)]
pub struct PrintMakerEnvelopeAssembler {
    /// Portable decoder protected for calls from native client queues.
    inner: Mutex<core::PrintMakerEnvelopeAssembler>,
}

#[uniffi::export]
impl PrintMakerEnvelopeAssembler {
    /// Creates a decoder bounded by the negotiated complete-message limit.
    #[uniffi::constructor]
    pub fn new(
        maximum_message_size: u32,
        upstream_acknowledgement_period: u8,
    ) -> Result<Arc<Self>, EngineError> {
        let maximum_message_size = usize::try_from(maximum_message_size)
            .map_err(|_| EngineError::InvalidPrintMakerProtocol)?;
        let inner = core::PrintMakerEnvelopeAssembler::new(
            maximum_message_size,
            upstream_acknowledgement_period,
        )
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)?;

        Ok(Arc::new(Self {
            inner: Mutex::new(inner),
        }))
    }

    /// Consumes one notification packet and returns protocol-level progress.
    pub fn consume(&self, packet: Vec<u8>) -> Result<PrintMakerEnvelopeEvent, EngineError> {
        self.inner
            .lock()
            .map_err(|_| EngineError::InvalidPrintMakerProtocol)?
            .consume(&packet)
            .map(Into::into)
            .map_err(|_| EngineError::InvalidPrintMakerProtocol)
    }

    /// Discards an incomplete response after disconnect or protocol failure.
    pub fn reset(&self) -> Result<(), EngineError> {
        self.inner
            .lock()
            .map_err(|_| EngineError::InvalidPrintMakerProtocol)?
            .reset();
        Ok(())
    }
}

#[uniffi::export]
pub fn engine_info() -> EngineInfo {
    EngineInfo {
        schema_version: core::ENGINE_SCHEMA_VERSION,
        engine_version: env!("CARGO_PKG_VERSION").to_owned(),
    }
}

/// Returns the qualified PrintMaker family and GATT identifiers.
#[uniffi::export]
pub fn printmaker_gatt_profile() -> PrintMakerGattProfile {
    PrintMakerGattProfile {
        service_identifier: core::PRINTMAKER_SERVICE_IDENTIFIER.to_owned(),
        transmit_identifier: core::PRINTMAKER_TRANSMIT_IDENTIFIER.to_owned(),
        receive_identifier: core::PRINTMAKER_RECEIVE_IDENTIFIER.to_owned(),
        pairing_identifier: core::PRINTMAKER_PAIRING_IDENTIFIER.to_owned(),
        super_model: core::PRINTMAKER_SUPER_MODEL,
    }
}

/// Parses PrintMaker HPLPP service data without retaining a Bluetooth address.
#[uniffi::export]
pub fn parse_printmaker_advertisement(
    service_data: Vec<u8>,
) -> Result<PrintMakerAdvertisement, EngineError> {
    core::parse_printmaker_advertisement(&service_data)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the initial read-only interface-configuration request.
#[uniffi::export]
pub fn encode_printmaker_interface_configuration_request() -> Vec<u8> {
    core::encode_printmaker_interface_configuration_request()
}

/// Parses the negotiated BLE-envelope settings.
#[uniffi::export]
pub fn parse_printmaker_interface_configuration_response(
    message: Vec<u8>,
) -> Result<PrintMakerInterfaceConfiguration, EngineError> {
    core::parse_printmaker_interface_configuration_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the HPLPP connection-setup request for a native host limit.
#[uniffi::export]
pub fn encode_printmaker_connection_setup_request(
    maximum_host_message_size: u16,
) -> Result<Vec<u8>, EngineError> {
    core::encode_printmaker_connection_setup_request(maximum_host_message_size)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Parses the negotiated complete-message limit and security mode.
#[uniffi::export]
pub fn parse_printmaker_connection_setup_response(
    message: Vec<u8>,
) -> Result<PrintMakerConnectionConfiguration, EngineError> {
    core::parse_printmaker_connection_setup_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the redacted identity request qualified on tested firmware.
#[uniffi::export]
pub fn encode_printmaker_identity_request() -> Vec<u8> {
    core::encode_printmaker_identity_request()
}

/// Parses non-secret PrintMaker identity fields.
#[uniffi::export]
pub fn parse_printmaker_identity_response(
    message: Vec<u8>,
) -> Result<PrintMakerIdentity, EngineError> {
    core::parse_printmaker_identity_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the exact eight-field status request accepted by tested firmware.
#[uniffi::export]
pub fn encode_printmaker_status_request() -> Vec<u8> {
    core::encode_printmaker_status_request()
}

/// Parses the qualified fixed-width PrintMaker status fields.
#[uniffi::export]
pub fn parse_printmaker_status_response(message: Vec<u8>) -> Result<PrintMakerStatus, EngineError> {
    core::parse_printmaker_status_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates a Print Start request for a non-empty JPEG payload.
#[uniffi::export]
pub fn encode_printmaker_print_start_request(jpeg_length: u32) -> Result<Vec<u8>, EngineError> {
    core::encode_printmaker_print_start_request(jpeg_length)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Parses the file handle and job identifier allocated by Print Start.
#[uniffi::export]
pub fn parse_printmaker_print_start_response(
    message: Vec<u8>,
) -> Result<PrintMakerPrintAllocation, EngineError> {
    core::parse_printmaker_print_start_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the initially qualified one-copy job property.
#[uniffi::export]
pub fn encode_printmaker_single_copy_property_request(job_identifier: u16) -> Vec<u8> {
    core::encode_printmaker_single_copy_property_request(job_identifier)
}

/// Validates the write-job-property acknowledgement.
#[uniffi::export]
pub fn parse_printmaker_job_property_response(message: Vec<u8>) -> Result<(), EngineError> {
    core::parse_printmaker_job_property_response(&message)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates one JPEG file-write request for an allocated file handle.
#[uniffi::export]
pub fn encode_printmaker_file_write_request(
    file_handle: u8,
    chunk: Vec<u8>,
) -> Result<Vec<u8>, EngineError> {
    core::encode_printmaker_file_write_request(file_handle, &chunk)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Parses one authoritative file-write acknowledgement.
#[uniffi::export]
pub fn parse_printmaker_file_write_response(
    message: Vec<u8>,
) -> Result<PrintMakerFileWriteAcknowledgement, EngineError> {
    core::parse_printmaker_file_write_response(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Validates file identity, monotonic progress, and total JPEG length.
#[uniffi::export]
pub fn validate_printmaker_file_write_acknowledgement(
    acknowledgement: PrintMakerFileWriteAcknowledgement,
    expected_file_handle: u8,
    expected_total_length: u32,
    previous_received_length: u32,
) -> Result<(), EngineError> {
    core::validate_printmaker_file_write_acknowledgement(
        acknowledgement.into(),
        expected_file_handle,
        expected_total_length,
        previous_received_length,
    )
    .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates a request to drop exactly one known job identifier.
#[uniffi::export]
pub fn encode_printmaker_drop_job_request(job_identifier: u16) -> Vec<u8> {
    core::encode_printmaker_drop_job_request(job_identifier)
}

/// Validates the empty drop-job acknowledgement.
#[uniffi::export]
pub fn parse_printmaker_drop_job_response(message: Vec<u8>) -> Result<(), EngineError> {
    core::parse_printmaker_drop_job_response(&message)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Creates the optional diagnostic job-list request.
#[uniffi::export]
pub fn encode_printmaker_list_jobs_request() -> Vec<u8> {
    core::encode_printmaker_list_jobs_request()
}

/// Parses little-endian job identifiers from a diagnostic response.
#[uniffi::export]
pub fn parse_printmaker_list_jobs_response(message: Vec<u8>) -> Result<Vec<u16>, EngineError> {
    core::parse_printmaker_list_jobs_response(&message)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Parses a printer-originated error without assigning UI semantics.
#[uniffi::export]
pub fn parse_printmaker_error(message: Vec<u8>) -> Result<PrintMakerDeviceError, EngineError> {
    core::parse_printmaker_error(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Parses an unsolicited target event without guessing its payload meaning.
#[uniffi::export]
pub fn parse_printmaker_target_event(
    message: Vec<u8>,
) -> Result<PrintMakerTargetEvent, EngineError> {
    core::parse_printmaker_target_event(&message)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Returns the response command paired with a supported request message.
#[uniffi::export]
pub fn expected_printmaker_response_command(request: Vec<u8>) -> Result<u8, EngineError> {
    core::expected_printmaker_response_command(&request)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Classifies an incoming response, device error, or interleaved target event.
#[uniffi::export]
pub fn classify_printmaker_incoming_message(
    message: Vec<u8>,
    expected_response_command: u8,
) -> Result<PrintMakerIncomingMessageKind, EngineError> {
    core::classify_printmaker_incoming_message(&message, expected_response_command)
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Fragments one complete HPLPP message for serialized native BLE writes.
#[uniffi::export]
pub fn fragment_printmaker_message(
    message: Vec<u8>,
    negotiated_packet_size: u32,
    native_write_limit: u32,
) -> Result<Vec<Vec<u8>>, EngineError> {
    let negotiated_packet_size = usize::try_from(negotiated_packet_size)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)?;
    let native_write_limit =
        usize::try_from(native_write_limit).map_err(|_| EngineError::InvalidPrintMakerProtocol)?;

    core::fragment_printmaker_message(&message, negotiated_packet_size, native_write_limit)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

/// Advances the portable lifecycle without performing native Bluetooth I/O.
#[uniffi::export]
pub fn transition_printmaker_session(
    state: PrintMakerSessionState,
    event: PrintMakerSessionEvent,
) -> Result<PrintMakerSessionState, EngineError> {
    core::transition_printmaker_session(state.into(), event.into())
        .map(Into::into)
        .map_err(|_| EngineError::InvalidPrintMakerProtocol)
}

#[uniffi::export]
pub fn dymo_letratag_200b_profile() -> Result<DeviceProfile, EngineError> {
    let profile = core::dymo_letratag_200b_profile();
    profile
        .validate()
        .map_err(|_| EngineError::InvalidBuiltInProfile)?;

    Ok(profile.into())
}

#[uniffi::export]
pub fn plustek_ephoto_z300_profile() -> Result<DeviceProfile, EngineError> {
    let profile = core::plustek_ephoto_z300_profile();
    profile
        .validate()
        .map_err(|_| EngineError::InvalidBuiltInProfile)?;

    Ok(profile.into())
}

#[uniffi::export]
pub fn plustek_ephoto_z300_variant(
    vendor_identifier: u16,
    product_identifier: u16,
) -> Option<Z300Variant> {
    core::plustek_ephoto_z300_variant(vendor_identifier, product_identifier).map(Into::into)
}

#[uniffi::export]
pub fn transition_z300_session(
    state: Z300SessionState,
    event: Z300SessionEvent,
) -> Result<Z300SessionState, EngineError> {
    core::transition_z300_session(state.into(), event.into())
        .map(Into::into)
        .map_err(|_| EngineError::InvalidSessionTransition)
}

#[uniffi::export]
pub fn pack_z300_calibration_table(flash_data: Vec<u8>) -> Result<Vec<u8>, EngineError> {
    core::pack_z300_calibration_table(&flash_data).map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn build_z300_calibration_artifact(
    resolution: Z300ScanResolution,
    optical_black_lower_reference: Vec<u8>,
    optical_black_upper_reference: Vec<u8>,
    white_reference: Vec<u8>,
    dark_references: Vec<u8>,
) -> Result<Z300CalibrationArtifact, EngineError> {
    core::build_z300_calibration_artifact(
        resolution.into(),
        &optical_black_lower_reference,
        &optical_black_upper_reference,
        &white_reference,
        &dark_references,
    )
    .map(Into::into)
    .map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn derive_z300_optical_black_offsets(
    lower_reference: Vec<u8>,
    upper_reference: Vec<u8>,
    dark_target_passes: u8,
) -> Result<Vec<u16>, EngineError> {
    core::derive_z300_optical_black_offsets(&lower_reference, &upper_reference, dark_target_passes)
        .map(Vec::from)
        .map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn derive_z300_white_gains(white_reference: Vec<u8>) -> Result<Vec<u16>, EngineError> {
    core::derive_z300_white_gains(&white_reference)
        .map(Vec::from)
        .map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn z300_calibration_readback_matches(
    expected_table: Vec<u8>,
    flash_readback: Vec<u8>,
    resolution: Z300ScanResolution,
) -> Result<bool, EngineError> {
    core::z300_calibration_readback_matches(&expected_table, &flash_readback, resolution.into())
        .map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn z300_scan_parameters(resolution: Z300ScanResolution) -> Z300ScanParameters {
    core::z300_scan_parameters(resolution.into()).into()
}

#[uniffi::export]
pub fn encode_z300_transfer_descriptor(address: u32, length: u32) -> Vec<u8> {
    core::encode_z300_transfer_descriptor(core::Z300TransferDescriptor { address, length }).to_vec()
}

#[uniffi::export]
pub fn z300_scan_timing_table(resolution: Z300ScanResolution) -> Vec<u8> {
    core::z300_scan_timing_table(resolution.into())
}

#[uniffi::export]
pub fn z300_linear_gamma_ramp() -> Vec<u8> {
    core::z300_linear_gamma_ramp()
}

#[uniffi::export]
pub fn parse_z300_document_presence(response: Vec<u8>) -> Result<bool, EngineError> {
    core::parse_z300_document_presence(&response)
        .map_err(|_| EngineError::InvalidDocumentSensorResponse)
}

#[uniffi::export]
pub fn parse_z300_scan_end_signal(response: Vec<u8>) -> Result<bool, EngineError> {
    core::parse_z300_scan_end_signal(&response)
        .map_err(|_| EngineError::InvalidDocumentSensorResponse)
}

#[uniffi::export]
pub fn pack_z300_calibration_table_for_resolution(
    flash_data: Vec<u8>,
    resolution: Z300ScanResolution,
) -> Result<Vec<u8>, EngineError> {
    core::pack_z300_calibration_table_for_resolution(&flash_data, resolution.into())
        .map_err(|_| EngineError::InvalidCalibrationTable)
}

#[uniffi::export]
pub fn validate_print_area(
    adapter_identifier: String,
    print_area_id: String,
    width_millimeters: f64,
    height_millimeters: f64,
) -> Result<(), EngineError> {
    let profile = built_in_profile(&adapter_identifier)?;
    let print_area = profile
        .print_area(&print_area_id)
        .map_err(|error| match error {
            core::ValidationError::UnknownPrintArea { .. } => EngineError::UnknownPrintArea,
            _ => EngineError::InvalidBuiltInProfile,
        })?;

    let resolved_print_area = profile
        .print_area_for_exact_dimensions(width_millimeters, height_millimeters)
        .map_err(|_| EngineError::UnsupportedDimensions)?;

    if resolved_print_area.id != print_area.id {
        return Err(EngineError::UnsupportedDimensions);
    }

    Ok(())
}

#[uniffi::export]
pub fn parse_dymo_letratag_mac_address(advertised_name: String) -> Option<String> {
    core::parse_dymo_letratag_mac_address(&advertised_name)
}

fn built_in_profile(adapter_identifier: &str) -> Result<core::DeviceProfile, EngineError> {
    let profile = match adapter_identifier {
        "ivrato.dymo.letratag" => core::dymo_letratag_200b_profile(),
        "ivrato.plustek.ephoto-z300" => core::plustek_ephoto_z300_profile(),
        _ => return Err(EngineError::UnknownDeviceProfile),
    };

    profile
        .validate()
        .map_err(|_| EngineError::InvalidBuiltInProfile)?;
    Ok(profile)
}

impl From<core::DeviceProfile> for DeviceProfile {
    fn from(profile: core::DeviceProfile) -> Self {
        Self {
            adapter_identifier: profile.adapter_identifier,
            display_name: profile.display_name,
            capabilities: profile.capabilities.into_iter().map(Into::into).collect(),
            print_areas: profile.print_areas.into_iter().map(Into::into).collect(),
            scan_modes: profile.scan_modes.into_iter().map(Into::into).collect(),
        }
    }
}

impl From<core::ScanMode> for ScanMode {
    fn from(scan_mode: core::ScanMode) -> Self {
        Self {
            id: scan_mode.id,
            name: scan_mode.name,
            horizontal_dots_per_inch: scan_mode.horizontal_dots_per_inch,
            vertical_dots_per_inch: scan_mode.vertical_dots_per_inch,
        }
    }
}

impl From<core::DeviceSupportStatus> for DeviceSupportStatus {
    fn from(status: core::DeviceSupportStatus) -> Self {
        match status {
            core::DeviceSupportStatus::Recognized => Self::Recognized,
            core::DeviceSupportStatus::Qualification => Self::Qualification,
            core::DeviceSupportStatus::Verified => Self::Verified,
            core::DeviceSupportStatus::Supported => Self::Supported,
        }
    }
}

impl From<core::UsbDeviceIdentity> for UsbDeviceIdentity {
    fn from(identity: core::UsbDeviceIdentity) -> Self {
        Self {
            vendor_identifier: identity.vendor_identifier,
            product_identifier: identity.product_identifier,
        }
    }
}

impl From<core::Z300Variant> for Z300Variant {
    fn from(variant: core::Z300Variant) -> Self {
        Self {
            id: variant.id,
            display_name: variant.display_name,
            module_identifier: variant.module_identifier,
            usb_identity: variant.usb_identity.into(),
            support_status: variant.support_status.into(),
        }
    }
}

impl From<Z300ScanResolution> for core::Z300ScanResolution {
    fn from(resolution: Z300ScanResolution) -> Self {
        match resolution {
            Z300ScanResolution::Dpi300 => Self::Dpi300,
            Z300ScanResolution::Dpi600 => Self::Dpi600,
        }
    }
}

impl From<core::Z300ScanParameters> for Z300ScanParameters {
    fn from(parameters: core::Z300ScanParameters) -> Self {
        Self {
            resolution_dots_per_inch: parameters.resolution_dots_per_inch,
            pixel_width: parameters.pixel_width,
            bytes_per_line: parameters.bytes_per_line,
            lines_per_bulk_read: parameters.lines_per_bulk_read,
            bulk_read_length: parameters.bulk_read_length,
            maximum_line_count: parameters.maximum_line_count,
            postfeed_line_count: parameters.postfeed_line_count,
            calibration_flash_address: parameters.calibration_flash_address,
            calibration_flash_length: parameters.calibration_flash_length,
            packed_calibration_length: parameters.packed_calibration_length,
            sampling_clock_value: parameters.sampling_clock_value,
            analog_front_end_gain: parameters.analog_front_end_gain,
        }
    }
}

impl From<core::Z300CalibrationHeader> for Z300CalibrationHeader {
    fn from(header: core::Z300CalibrationHeader) -> Self {
        Self {
            channel_offsets: header.channel_offsets.to_vec(),
            channel_gains: header.channel_gains.to_vec(),
            resolution_dots_per_inch: header.resolution_dots_per_inch,
            format_version: header.format_version,
            sample_word_count: header.sample_word_count,
            pixels_per_channel: header.pixels_per_channel,
        }
    }
}

impl From<core::Z300CalibrationArtifact> for Z300CalibrationArtifact {
    fn from(artifact: core::Z300CalibrationArtifact) -> Self {
        Self {
            header: artifact.header.into(),
            flash_address: artifact.flash_address,
            flash_capacity: artifact.flash_capacity,
            flash_sector_count: artifact.flash_sector_count,
            table_data: artifact.table_data,
            packed_upload: artifact.packed_upload,
        }
    }
}

impl From<Z300SessionState> for core::Z300SessionState {
    fn from(state: Z300SessionState) -> Self {
        match state {
            Z300SessionState::Idle => Self::Idle,
            Z300SessionState::Initializing => Self::Initializing,
            Z300SessionState::Ready => Self::Ready,
            Z300SessionState::Scanning => Self::Scanning,
            Z300SessionState::Calibrating => Self::Calibrating,
            Z300SessionState::CleaningUp => Self::CleaningUp,
            Z300SessionState::RecoveryRequired => Self::RecoveryRequired,
        }
    }
}

impl From<core::Z300SessionState> for Z300SessionState {
    fn from(state: core::Z300SessionState) -> Self {
        match state {
            core::Z300SessionState::Idle => Self::Idle,
            core::Z300SessionState::Initializing => Self::Initializing,
            core::Z300SessionState::Ready => Self::Ready,
            core::Z300SessionState::Scanning => Self::Scanning,
            core::Z300SessionState::Calibrating => Self::Calibrating,
            core::Z300SessionState::CleaningUp => Self::CleaningUp,
            core::Z300SessionState::RecoveryRequired => Self::RecoveryRequired,
        }
    }
}

impl From<Z300SessionEvent> for core::Z300SessionEvent {
    fn from(event: Z300SessionEvent) -> Self {
        match event {
            Z300SessionEvent::BeginInitialization => Self::BeginInitialization,
            Z300SessionEvent::InitializationSucceeded => Self::InitializationSucceeded,
            Z300SessionEvent::BeginScan => Self::BeginScan,
            Z300SessionEvent::BeginCalibration => Self::BeginCalibration,
            Z300SessionEvent::OperationSucceeded => Self::OperationSucceeded,
            Z300SessionEvent::BeginCleanup => Self::BeginCleanup,
            Z300SessionEvent::CleanupSucceeded => Self::CleanupSucceeded,
            Z300SessionEvent::OperationFailed => Self::OperationFailed,
            Z300SessionEvent::CleanupFailed => Self::CleanupFailed,
        }
    }
}

impl From<core::DeviceCapability> for DeviceCapability {
    fn from(capability: core::DeviceCapability) -> Self {
        match capability {
            core::DeviceCapability::Printing => Self::Printing,
            core::DeviceCapability::Scanning => Self::Scanning,
            core::DeviceCapability::Calibration => Self::Calibration,
        }
    }
}

impl From<core::DesignCategory> for DesignCategory {
    fn from(category: core::DesignCategory) -> Self {
        match category {
            core::DesignCategory::Label => Self::Label,
            core::DesignCategory::Image => Self::Image,
            core::DesignCategory::Custom => Self::Custom,
        }
    }
}

impl From<core::PrintColorMode> for PrintColorMode {
    fn from(color_mode: core::PrintColorMode) -> Self {
        match color_mode {
            core::PrintColorMode::Color => Self::Color,
            core::PrintColorMode::Monochrome => Self::Monochrome,
        }
    }
}

impl From<core::RgbColor> for RgbColor {
    fn from(color: core::RgbColor) -> Self {
        Self {
            red: color.red,
            green: color.green,
            blue: color.blue,
        }
    }
}

impl From<core::PrintMediaOption> for PrintMediaOption {
    fn from(option: core::PrintMediaOption) -> Self {
        Self {
            id: option.id,
            name: option.name,
            preview_color: option.preview_color.into(),
            is_transparent: option.is_transparent,
        }
    }
}

impl From<core::PrintMediaLayout> for PrintMediaLayout {
    fn from(layout: core::PrintMediaLayout) -> Self {
        Self {
            width_millimeters: layout.width_millimeters,
            height_millimeters: layout.height_millimeters,
            leading_margin_millimeters: layout.leading_margin_millimeters,
            trailing_margin_millimeters: layout.trailing_margin_millimeters,
            alignment_notice: layout.alignment_notice,
            options: layout.options.into_iter().map(Into::into).collect(),
            default_option_id: layout.default_option_id,
        }
    }
}

impl From<core::PrintWidthRange> for PrintWidthRange {
    fn from(width_range: core::PrintWidthRange) -> Self {
        Self {
            minimum_millimeters: width_range.minimum_millimeters,
            maximum_millimeters: width_range.maximum_millimeters,
        }
    }
}

impl From<core::RasterGeometry> for RasterGeometry {
    fn from(geometry: core::RasterGeometry) -> Self {
        Self {
            width_pixels: geometry.width_pixels,
            height_pixels: geometry.height_pixels,
            horizontal_feed_repeat: geometry.horizontal_feed_repeat,
        }
    }
}

impl From<core::PrintArea> for PrintArea {
    fn from(print_area: core::PrintArea) -> Self {
        Self {
            id: print_area.id,
            name: print_area.name,
            width_millimeters: print_area.width_millimeters,
            height_millimeters: print_area.height_millimeters,
            default_design_category: print_area.default_design_category.into(),
            render_pixels_per_millimeter: print_area.render_pixels_per_millimeter,
            color_mode: print_area.color_mode.into(),
            raster_geometry: print_area.raster_geometry.into(),
            media_layout: print_area.media_layout.map(Into::into),
            width_range: print_area.width_range.map(Into::into),
        }
    }
}

impl From<core::PrintMakerAdvertisement> for PrintMakerAdvertisement {
    fn from(advertisement: core::PrintMakerAdvertisement) -> Self {
        Self {
            super_model: advertisement.super_model,
            flags: advertisement.flags,
            sub_model: advertisement.sub_model,
        }
    }
}

impl From<core::PrintMakerInterfaceConfiguration> for PrintMakerInterfaceConfiguration {
    fn from(configuration: core::PrintMakerInterfaceConfiguration) -> Self {
        Self {
            packet_size: configuration.packet_size,
            upstream_acknowledgement_period: configuration.upstream_acknowledgement_period,
        }
    }
}

impl From<core::PrintMakerConnectionConfiguration> for PrintMakerConnectionConfiguration {
    fn from(configuration: core::PrintMakerConnectionConfiguration) -> Self {
        Self {
            maximum_target_message_size: configuration.maximum_target_message_size,
            security_level: configuration.security_level,
        }
    }
}

impl From<core::PrintMakerIdentity> for PrintMakerIdentity {
    fn from(identity: core::PrintMakerIdentity) -> Self {
        Self {
            software_version: identity.software_version,
            protocol_version: identity.protocol_version,
            immutable_name: identity.immutable_name,
            custom_name_present: identity.custom_name_present,
            security_mode: identity.security_mode,
            feature_set_version: identity.feature_set_version,
            super_model: identity.super_model,
            sub_model: identity.sub_model,
            hardware_version: identity.hardware_version,
            setup_state: identity.setup_state,
            born_on_date_present: identity.born_on_date_present,
        }
    }
}

impl From<core::PrintMakerStatus> for PrintMakerStatus {
    fn from(status: core::PrintMakerStatus) -> Self {
        Self {
            system_flags: status.system_flags,
            print_status: status.print_status,
            battery_level: status.battery_level,
            print_progress: status.print_progress,
            current_job: status.current_job,
            battery_status: status.battery_status,
            supply_type: status.supply_type,
            supply_level: status.supply_level,
        }
    }
}

impl From<core::PrintMakerPrintAllocation> for PrintMakerPrintAllocation {
    fn from(allocation: core::PrintMakerPrintAllocation) -> Self {
        Self {
            file_handle: allocation.file_handle,
            job_identifier: allocation.job_identifier,
        }
    }
}

impl From<core::PrintMakerFileWriteStatus> for PrintMakerFileWriteStatus {
    fn from(status: core::PrintMakerFileWriteStatus) -> Self {
        match status {
            core::PrintMakerFileWriteStatus::Continue => Self::Continue,
            core::PrintMakerFileWriteStatus::Complete => Self::Complete,
            core::PrintMakerFileWriteStatus::Cancelled => Self::Cancelled,
            core::PrintMakerFileWriteStatus::Failed => Self::Failed,
        }
    }
}

impl From<PrintMakerFileWriteStatus> for core::PrintMakerFileWriteStatus {
    fn from(status: PrintMakerFileWriteStatus) -> Self {
        match status {
            PrintMakerFileWriteStatus::Continue => Self::Continue,
            PrintMakerFileWriteStatus::Complete => Self::Complete,
            PrintMakerFileWriteStatus::Cancelled => Self::Cancelled,
            PrintMakerFileWriteStatus::Failed => Self::Failed,
        }
    }
}

impl From<core::PrintMakerFileWriteAcknowledgement> for PrintMakerFileWriteAcknowledgement {
    fn from(acknowledgement: core::PrintMakerFileWriteAcknowledgement) -> Self {
        Self {
            file_handle: acknowledgement.file_handle,
            status: acknowledgement.status.into(),
            received_length: acknowledgement.received_length,
            total_length: acknowledgement.total_length,
        }
    }
}

impl From<PrintMakerFileWriteAcknowledgement> for core::PrintMakerFileWriteAcknowledgement {
    fn from(acknowledgement: PrintMakerFileWriteAcknowledgement) -> Self {
        Self {
            file_handle: acknowledgement.file_handle,
            status: acknowledgement.status.into(),
            received_length: acknowledgement.received_length,
            total_length: acknowledgement.total_length,
        }
    }
}

impl From<core::PrintMakerDeviceError> for PrintMakerDeviceError {
    fn from(error: core::PrintMakerDeviceError) -> Self {
        Self {
            command: error.command,
            error_code: error.error_code,
        }
    }
}

impl From<core::PrintMakerTargetEvent> for PrintMakerTargetEvent {
    fn from(event: core::PrintMakerTargetEvent) -> Self {
        Self {
            identifier: event.identifier,
            payload: event.payload,
        }
    }
}

impl From<core::PrintMakerIncomingMessageKind> for PrintMakerIncomingMessageKind {
    fn from(kind: core::PrintMakerIncomingMessageKind) -> Self {
        match kind {
            core::PrintMakerIncomingMessageKind::ExpectedResponse => Self::ExpectedResponse,
            core::PrintMakerIncomingMessageKind::DeviceError => Self::DeviceError,
            core::PrintMakerIncomingMessageKind::TargetEvent => Self::TargetEvent,
        }
    }
}

impl From<core::PrintMakerEnvelopeEvent> for PrintMakerEnvelopeEvent {
    fn from(event: core::PrintMakerEnvelopeEvent) -> Self {
        match event {
            core::PrintMakerEnvelopeEvent::Acknowledgement => Self {
                kind: PrintMakerEnvelopeEventKind::Acknowledgement,
                acknowledgement_required: false,
                message: None,
            },
            core::PrintMakerEnvelopeEvent::FragmentAccepted {
                acknowledgement_required,
            } => Self {
                kind: PrintMakerEnvelopeEventKind::FragmentAccepted,
                acknowledgement_required,
                message: None,
            },
            core::PrintMakerEnvelopeEvent::Message(message) => Self {
                kind: PrintMakerEnvelopeEventKind::Message,
                acknowledgement_required: false,
                message: Some(message),
            },
        }
    }
}

impl From<PrintMakerSessionState> for core::PrintMakerSessionState {
    fn from(state: PrintMakerSessionState) -> Self {
        match state {
            PrintMakerSessionState::Disconnected => Self::Disconnected,
            PrintMakerSessionState::ConfiguringInterface => Self::ConfiguringInterface,
            PrintMakerSessionState::ConfiguringConnection => Self::ConfiguringConnection,
            PrintMakerSessionState::Ready => Self::Ready,
            PrintMakerSessionState::AllocatingJob => Self::AllocatingJob,
            PrintMakerSessionState::JobAllocated => Self::JobAllocated,
            PrintMakerSessionState::Transferring => Self::Transferring,
            PrintMakerSessionState::AwaitingPhysicalCompletion => Self::AwaitingPhysicalCompletion,
            PrintMakerSessionState::DroppingJob => Self::DroppingJob,
            PrintMakerSessionState::RecoveryRequired => Self::RecoveryRequired,
        }
    }
}

impl From<core::PrintMakerSessionState> for PrintMakerSessionState {
    fn from(state: core::PrintMakerSessionState) -> Self {
        match state {
            core::PrintMakerSessionState::Disconnected => Self::Disconnected,
            core::PrintMakerSessionState::ConfiguringInterface => Self::ConfiguringInterface,
            core::PrintMakerSessionState::ConfiguringConnection => Self::ConfiguringConnection,
            core::PrintMakerSessionState::Ready => Self::Ready,
            core::PrintMakerSessionState::AllocatingJob => Self::AllocatingJob,
            core::PrintMakerSessionState::JobAllocated => Self::JobAllocated,
            core::PrintMakerSessionState::Transferring => Self::Transferring,
            core::PrintMakerSessionState::AwaitingPhysicalCompletion => {
                Self::AwaitingPhysicalCompletion
            }
            core::PrintMakerSessionState::DroppingJob => Self::DroppingJob,
            core::PrintMakerSessionState::RecoveryRequired => Self::RecoveryRequired,
        }
    }
}

impl From<PrintMakerSessionEvent> for core::PrintMakerSessionEvent {
    fn from(event: PrintMakerSessionEvent) -> Self {
        match event {
            PrintMakerSessionEvent::BeginConnection => Self::BeginConnection,
            PrintMakerSessionEvent::InterfaceConfigured => Self::InterfaceConfigured,
            PrintMakerSessionEvent::ConnectionConfigured => Self::ConnectionConfigured,
            PrintMakerSessionEvent::BeginAllocation => Self::BeginAllocation,
            PrintMakerSessionEvent::AllocationSucceeded => Self::AllocationSucceeded,
            PrintMakerSessionEvent::BeginTransfer => Self::BeginTransfer,
            PrintMakerSessionEvent::TransferSucceeded => Self::TransferSucceeded,
            PrintMakerSessionEvent::PhysicalCompletionVerified => Self::PhysicalCompletionVerified,
            PrintMakerSessionEvent::BeginDrop => Self::BeginDrop,
            PrintMakerSessionEvent::DropVerified => Self::DropVerified,
            PrintMakerSessionEvent::OperationFailed => Self::OperationFailed,
            PrintMakerSessionEvent::Disconnected => Self::Disconnected,
        }
    }
}

uniffi::setup_scaffolding!();

#[cfg(test)]
mod tests {
    use super::*;

    fn synthetic_optical_black_reference(channel_values: [u16; 3]) -> Vec<u8> {
        let mut words = vec![0_u16; 512];
        for sample_index in 0..10 {
            for (channel_index, channel_value) in channel_values.into_iter().enumerate() {
                words[12 + sample_index * 3 + channel_index] = channel_value;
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

    fn synthetic_dark_references(pixel_width: u32) -> Vec<u8> {
        let sample_word_count = pixel_width * 3;
        let line_offsets = [15_u16, 0, 14, 1, 13, 2, 12, 3, 11, 4, 10, 5, 9, 6, 8, 7];
        let mut references = Vec::with_capacity(sample_word_count as usize * 2 * 16);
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

    #[test]
    fn exposes_printmaker_transport_profile_and_negotiation() {
        let profile = printmaker_gatt_profile();
        let advertisement =
            parse_printmaker_advertisement(vec![0xE8, 0x4D, 0x06, 0x00, 0x01, 0x00])
                .expect("advertisement must parse through UniFFI boundary");
        let interface =
            parse_printmaker_interface_configuration_response(vec![0x0B, 0x01, 0x02, 0x02, 0x00])
                .expect("interface configuration must parse through UniFFI boundary");
        let connection = parse_printmaker_connection_setup_response(vec![0x25, 0xE8, 0x03, 0x21])
            .expect("connection setup must parse through UniFFI boundary");

        assert_eq!(profile.super_model, 19_944);
        assert_eq!(advertisement.super_model, profile.super_model);
        assert_eq!(advertisement.sub_model, Some(1));
        assert_eq!(interface.packet_size, 514);
        assert_eq!(connection.maximum_target_message_size, 1_000);
    }

    #[test]
    fn reassembles_printmaker_packets_inside_rust_boundary() {
        let message = vec![0xA5; 1_000];
        let packets = fragment_printmaker_message(message.clone(), 514, 512)
            .expect("message must fragment through UniFFI boundary");
        let assembler = PrintMakerEnvelopeAssembler::new(1_000, 0)
            .expect("assembler must initialize through UniFFI boundary");

        let first = assembler
            .consume(packets[0].clone())
            .expect("first fragment must decode");
        let final_event = assembler
            .consume(packets[1].clone())
            .expect("final fragment must decode");

        assert_eq!(first.kind, PrintMakerEnvelopeEventKind::FragmentAccepted);
        assert_eq!(first.message, None);
        assert_eq!(final_event.kind, PrintMakerEnvelopeEventKind::Message);
        assert_eq!(final_event.message, Some(message));
    }

    #[test]
    fn preserves_printmaker_cleanup_invariants_through_ffi_boundary() {
        assert_eq!(
            transition_printmaker_session(
                PrintMakerSessionState::AllocatingJob,
                PrintMakerSessionEvent::OperationFailed,
            )
            .expect("allocation failure must transition"),
            PrintMakerSessionState::RecoveryRequired
        );
        assert_eq!(
            transition_printmaker_session(
                PrintMakerSessionState::Transferring,
                PrintMakerSessionEvent::TransferSucceeded,
            )
            .expect("transfer completion must transition"),
            PrintMakerSessionState::AwaitingPhysicalCompletion
        );
        assert_eq!(
            parse_printmaker_error(vec![0x01, 0x32, 0x05])
                .expect("device error must parse through UniFFI boundary"),
            PrintMakerDeviceError {
                command: 0x32,
                error_code: 0x05,
            }
        );

        let request = encode_printmaker_status_request();
        let expected = expected_printmaker_response_command(request)
            .expect("status response command must cross UniFFI boundary");
        assert_eq!(
            classify_printmaker_incoming_message(vec![0x03, 0x01, 0x00], expected)
                .expect("target event must classify through UniFFI boundary"),
            PrintMakerIncomingMessageKind::TargetEvent
        );
    }

    #[test]
    fn exposes_printmaker_allocation_and_exact_drop_commands() {
        let allocation = parse_printmaker_print_start_response(vec![0x0D, 0x07, 0x34, 0x12])
            .expect("allocation must parse through UniFFI boundary");

        assert_eq!(allocation.file_handle, 7);
        assert_eq!(allocation.job_identifier, 0x1234);
        assert_eq!(
            encode_printmaker_drop_job_request(allocation.job_identifier),
            [0x32, 0x34, 0x12]
        );
    }

    #[test]
    fn exposes_verified_dymo_geometry() {
        let profile = dymo_letratag_200b_profile().expect("built-in profile must validate");
        let print_area = &profile.print_areas[0];

        assert_eq!(print_area.raster_geometry.width_pixels, 100);
        assert_eq!(print_area.raster_geometry.height_pixels, 30);
        assert_eq!(print_area.raster_geometry.horizontal_feed_repeat, 2);
        assert_eq!(print_area.width_millimeters, 15.875);
        assert_eq!(print_area.height_millimeters, 4.7625);
        assert_eq!(
            print_area.width_range,
            Some(PrintWidthRange {
                minimum_millimeters: 15.875,
                maximum_millimeters: 50.64125,
            })
        );
    }

    #[test]
    fn rejects_custom_dimensions_through_ffi_boundary() {
        assert!(matches!(
            validate_print_area(
                "ivrato.dymo.letratag".to_owned(),
                "dymo-letratag-calibrated-34mm".to_owned(),
                20.0,
                4.7625,
            ),
            Err(EngineError::UnsupportedDimensions)
        ));
    }

    #[test]
    fn exposes_z300_variants_without_overstating_m11_support() {
        let m11 = plustek_ephoto_z300_variant(0x07b3, 0x131c).expect("M11 must be recognized");
        let m21 = plustek_ephoto_z300_variant(0x07b3, 0x143d).expect("M21 must be recognized");

        assert_eq!(m11.support_status, DeviceSupportStatus::Recognized);
        assert_eq!(m21.support_status, DeviceSupportStatus::Qualification);
    }

    #[test]
    fn exposes_z300_scan_modes_and_lifecycle() {
        let profile = plustek_ephoto_z300_profile().expect("built-in profile must validate");

        assert_eq!(profile.scan_modes.len(), 2);
        assert_eq!(profile.scan_modes[0].horizontal_dots_per_inch, 300);
        assert_eq!(profile.scan_modes[1].horizontal_dots_per_inch, 600);
        let state = transition_z300_session(
            Z300SessionState::Idle,
            Z300SessionEvent::BeginInitialization,
        )
        .expect("idle scanner must begin initialization");

        assert_eq!(state, Z300SessionState::Initializing);
    }

    #[test]
    fn exposes_z300_scan_protocol_rules() {
        let parameters = z300_scan_parameters(Z300ScanResolution::Dpi300);
        let descriptor = encode_z300_transfer_descriptor(0x1000_0000, 61_200);
        let timing_table = z300_scan_timing_table(Z300ScanResolution::Dpi600);
        let gamma_ramp = z300_linear_gamma_ramp();

        assert_eq!(parameters.pixel_width, 2_550);
        assert_eq!(parameters.lines_per_bulk_read, 8);
        assert_eq!(descriptor, [0, 0, 0, 0x10, 0x10, 0xef, 0, 0]);
        assert_eq!(timing_table.len(), 512);
        assert_eq!(gamma_ramp.len(), 512);
        assert!(
            parse_z300_document_presence(vec![0xd0, 0x55]).expect("document response must parse")
        );
        assert!(matches!(
            parse_z300_document_presence(vec![0xd0]),
            Err(EngineError::InvalidDocumentSensorResponse)
        ));
        assert!(parse_z300_scan_end_signal(vec![0xf3, 0x55]).expect("scan status must parse"));
    }

    #[test]
    fn packs_z300_calibration_table_through_ffi_boundary() {
        let pixel_count = 2_u32;
        let sample_word_count = pixel_count * 3;
        let mut data = vec![0; 32];
        data[12..14].copy_from_slice(&300_u16.to_le_bytes());
        data[16..20].copy_from_slice(&1_u32.to_le_bytes());
        data[20..24].copy_from_slice(&sample_word_count.to_le_bytes());
        data[24..28].copy_from_slice(&pixel_count.to_le_bytes());
        for sample_index in 0..sample_word_count {
            data.extend_from_slice(&sample_index.to_le_bytes());
        }

        let packed = pack_z300_calibration_table(data).expect("table must pack");

        assert_eq!(packed.len(), 24);
    }

    #[test]
    fn builds_and_compares_z300_calibration_through_ffi_boundary() {
        let artifact = build_z300_calibration_artifact(
            Z300ScanResolution::Dpi300,
            synthetic_optical_black_reference([13_746, 8_865, 8_959]),
            synthetic_optical_black_reference([25_096, 15_493, 15_490]),
            synthetic_white_reference([28_993, 48_921, 49_734]),
            synthetic_dark_references(2_550),
        )
        .expect("synthetic calibration must build through UniFFI boundary");
        let mut readback = artifact.table_data.clone();
        readback.resize(artifact.flash_capacity as usize, 0xff);

        assert_eq!(artifact.header.channel_offsets, [277, 289, 294]);
        assert_eq!(artifact.header.channel_gains, [42, 19, 18]);
        assert_eq!(artifact.table_data.len(), 30_632);
        assert_eq!(artifact.packed_upload.len(), 31_080);
        assert!(
            z300_calibration_readback_matches(
                artifact.table_data,
                readback,
                Z300ScanResolution::Dpi300,
            )
            .expect("synthetic readback must validate")
        );
    }

    #[test]
    fn derives_staged_z300_values_through_ffi_boundary() {
        let offsets = derive_z300_optical_black_offsets(
            synthetic_optical_black_reference([13_746, 8_865, 8_959]),
            synthetic_optical_black_reference([25_096, 15_493, 15_490]),
            1,
        )
        .expect("synthetic offsets must derive through UniFFI boundary");
        let gains = derive_z300_white_gains(synthetic_white_reference([28_993, 48_921, 49_734]))
            .expect("synthetic gains must derive through UniFFI boundary");

        assert_eq!(offsets, [279, 293, 298]);
        assert_eq!(gains, [42, 19, 18]);
    }
}
