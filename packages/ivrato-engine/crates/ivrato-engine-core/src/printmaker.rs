use thiserror::Error;

/// HPLPP service used by the verified handheld PrintMaker family.
pub const PRINTMAKER_SERVICE_IDENTIFIER: &str = "6822D239-7B61-4718-BDC1-189221946209";

/// Host-to-printer characteristic used for acknowledged HPLPP writes.
pub const PRINTMAKER_TRANSMIT_IDENTIFIER: &str = "6822D239-7B61-4718-BDC1-DE55B3F9051E";

/// Printer-to-host characteristic used for HPLPP notifications.
pub const PRINTMAKER_RECEIVE_IDENTIFIER: &str = "6822D239-7B61-4718-BDC1-772FA9983658";

/// Read-only pairing-control characteristic exposed by the verified profile.
pub const PRINTMAKER_PAIRING_IDENTIFIER: &str = "6822D239-7B61-4718-BDC1-3DD5ACDD2EEE";

/// Super-model identifier physically observed on the handheld PrintMaker.
pub const PRINTMAKER_SUPER_MODEL: u16 = 19_944;

const COMMAND_ERROR: u8 = 0x01;
const COMMAND_TARGET_EVENT: u8 = 0x03;
const COMMAND_READ_SYSTEM_ATTRIBUTES_REQUEST: u8 = 0x04;
const COMMAND_READ_SYSTEM_ATTRIBUTES_RESPONSE: u8 = 0x05;
const COMMAND_READ_STATUS_REQUEST: u8 = 0x08;
const COMMAND_READ_STATUS_RESPONSE: u8 = 0x09;
const COMMAND_INTERFACE_CONFIGURATION_REQUEST: u8 = 0x0A;
const COMMAND_INTERFACE_CONFIGURATION_RESPONSE: u8 = 0x0B;
const COMMAND_PRINT_START_REQUEST: u8 = 0x0C;
const COMMAND_PRINT_START_RESPONSE: u8 = 0x0D;
const COMMAND_FILE_WRITE_REQUEST: u8 = 0x0E;
const COMMAND_FILE_WRITE_RESPONSE: u8 = 0x0F;
const COMMAND_CONNECTION_SETUP_REQUEST: u8 = 0x24;
const COMMAND_CONNECTION_SETUP_RESPONSE: u8 = 0x25;
const COMMAND_LIST_JOBS_REQUEST: u8 = 0x2C;
const COMMAND_LIST_JOBS_RESPONSE: u8 = 0x2D;
const COMMAND_WRITE_JOB_PROPERTY_REQUEST: u8 = 0x30;
const COMMAND_WRITE_JOB_PROPERTY_RESPONSE: u8 = 0x31;
const COMMAND_DROP_JOB_REQUEST: u8 = 0x32;
const COMMAND_DROP_JOB_RESPONSE: u8 = 0x33;

/// Errors produced by portable PrintMaker HPLPP validation and state rules.
#[derive(Clone, Debug, Eq, Error, PartialEq)]
pub enum PrintMakerProtocolError {
    /// A message was empty, truncated, or had an unexpected fixed size.
    #[error("the PrintMaker message is malformed")]
    MalformedMessage,

    /// A response command did not match the parser selected by the caller.
    #[error("the PrintMaker response command is unexpected")]
    UnexpectedCommand,

    /// A field identifier is not part of the physically qualified profile.
    #[error("the PrintMaker response contains an unsupported field")]
    UnsupportedField,

    /// A UTF-8 field or its HPLPP variable-length prefix is malformed.
    #[error("the PrintMaker string field is malformed")]
    MalformedString,

    /// A printer-originated HPLPP error response was received.
    #[error("the PrintMaker returned error {error_code:#04X} for command {command:#04X}")]
    DeviceError {
        /// Command rejected by the printer.
        command: u8,

        /// Printer-originated HPLPP error code.
        error_code: u8,
    },

    /// A BLE envelope fragment arrived out of order.
    #[error("the PrintMaker BLE fragment sequence is invalid")]
    InvalidFragmentSequence,

    /// A negotiated or platform packet limit cannot carry an envelope.
    #[error("the PrintMaker BLE packet limit is invalid")]
    InvalidPacketLimit,

    /// A complete message exceeded its negotiated or envelope capacity.
    #[error("the PrintMaker HPLPP message exceeds its negotiated limit")]
    MessageTooLarge,

    /// A print request had no JPEG bytes to allocate or transfer.
    #[error("the PrintMaker JPEG payload cannot be empty")]
    EmptyPrintData,

    /// A state transition would bypass required negotiation or job cleanup.
    #[error("the PrintMaker session transition is invalid")]
    InvalidSessionTransition,

    /// A transfer acknowledgement disagreed with the active allocation.
    #[error("the PrintMaker transfer acknowledgement is inconsistent")]
    InvalidTransferAcknowledgement,
}

/// Parsed HPLPP advertisement service data without a transport identifier.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PrintMakerAdvertisement {
    /// Device-family super-model identifier.
    pub super_model: u16,

    /// Public availability and connection flags.
    pub flags: u16,

    /// Optional hardware-family sub-model identifier.
    pub sub_model: Option<u16>,
}

/// Negotiated BLE envelope settings returned by interface configuration.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PrintMakerInterfaceConfiguration {
    /// Maximum BLE packet size declared by the printer.
    pub packet_size: u16,

    /// Number of response fragments between host acknowledgements.
    pub upstream_acknowledgement_period: u8,
}

/// Negotiated HPLPP message settings returned by connection setup.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PrintMakerConnectionConfiguration {
    /// Maximum complete HPLPP message accepted by the printer.
    pub maximum_target_message_size: u16,

    /// HPLPP security level selected by the printer.
    pub security_level: u8,
}

/// Non-secret identity fields used to qualify a PrintMaker hardware profile.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct PrintMakerIdentity {
    /// Printer firmware version.
    pub software_version: Option<String>,

    /// HPLPP protocol version.
    pub protocol_version: Option<u16>,

    /// Firmware-owned device-family name.
    pub immutable_name: Option<String>,

    /// Whether a user-editable name is present without retaining its value.
    pub custom_name_present: bool,

    /// HPLPP identity security mode.
    pub security_mode: Option<u8>,

    /// Device feature-table version.
    pub feature_set_version: Option<u16>,

    /// Device-family super-model identifier.
    pub super_model: Option<u16>,

    /// Device-family sub-model identifier.
    pub sub_model: Option<u16>,

    /// Printer hardware revision.
    pub hardware_version: Option<String>,

    /// Firmware setup-state value.
    pub setup_state: Option<u8>,

    /// Whether the printer supplied its born-on timestamp.
    pub born_on_date_present: bool,
}

/// Qualified fixed-width status fields returned by the tested firmware.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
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

/// Printer allocation returned by `Print Start` before JPEG transfer begins.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PrintMakerPrintAllocation {
    /// Ephemeral file handle used by subsequent file writes.
    pub file_handle: u8,

    /// Job identifier required for properties and cancellation.
    pub job_identifier: u16,
}

/// File-write status returned by the printer for one JPEG chunk.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PrintMakerFileWriteStatus {
    /// The chunk was accepted and more bytes are expected.
    Continue,

    /// The declared JPEG was received completely.
    Complete,

    /// The transfer was cancelled or paused.
    Cancelled,

    /// The transfer failed inside the printer.
    Failed,
}

/// Parsed acknowledgement for one JPEG file-write request.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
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

/// Printer-originated error details preserved without assigning UI semantics.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct PrintMakerDeviceError {
    /// Command rejected by the printer.
    pub command: u8,

    /// Device-defined reason code returned for the rejected command.
    pub error_code: u8,
}

/// Unsolicited target event interleaved with request responses.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PrintMakerTargetEvent {
    /// Device-defined target-event identifier.
    pub identifier: u16,

    /// Event-specific payload preserved for adapter-level interpretation.
    pub payload: Vec<u8>,
}

/// Protocol-level classification for one complete incoming HPLPP message.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PrintMakerIncomingMessageKind {
    /// Response matching the active request.
    ExpectedResponse,

    /// Printer-originated error for a request.
    DeviceError,

    /// Unsolicited target event that may interleave with a response.
    TargetEvent,
}

/// Result of consuming one BLE envelope packet.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum PrintMakerEnvelopeEvent {
    /// The printer sent a standalone transport acknowledgement.
    Acknowledgement,

    /// A non-final fragment was retained and may require host acknowledgement.
    FragmentAccepted {
        /// Whether the native transport should send the one-byte acknowledgement.
        acknowledgement_required: bool,
    },

    /// A complete HPLPP message was reassembled.
    Message(Vec<u8>),
}

/// Stateful BLE-envelope assembler bounded by the negotiated HPLPP limit.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PrintMakerEnvelopeAssembler {
    maximum_message_size: usize,
    upstream_acknowledgement_period: u8,
    expected_sequence: u8,
    message: Vec<u8>,
}

impl PrintMakerEnvelopeAssembler {
    /// Creates an empty assembler for one negotiated PrintMaker session.
    pub fn new(
        maximum_message_size: usize,
        upstream_acknowledgement_period: u8,
    ) -> Result<Self, PrintMakerProtocolError> {
        if maximum_message_size == 0 {
            return Err(PrintMakerProtocolError::InvalidPacketLimit);
        }

        Ok(Self {
            maximum_message_size,
            upstream_acknowledgement_period,
            expected_sequence: 1,
            message: Vec::new(),
        })
    }

    /// Consumes one BLE packet and yields acknowledgement, progress, or message.
    pub fn consume(
        &mut self,
        packet: &[u8],
    ) -> Result<PrintMakerEnvelopeEvent, PrintMakerProtocolError> {
        if packet == [0] {
            return Ok(PrintMakerEnvelopeEvent::Acknowledgement);
        }

        let header = *packet
            .first()
            .ok_or(PrintMakerProtocolError::MalformedMessage)?;
        let sequence = header & 0x7F;
        let is_final = header & 0x80 != 0;

        if sequence != self.expected_sequence || sequence == 0 {
            return Err(PrintMakerProtocolError::InvalidFragmentSequence);
        }

        self.message.extend_from_slice(&packet[1..]);
        if self.message.len() > self.maximum_message_size {
            self.reset();
            return Err(PrintMakerProtocolError::MessageTooLarge);
        }

        if is_final {
            let message = core::mem::take(&mut self.message);
            self.expected_sequence = 1;
            return Ok(PrintMakerEnvelopeEvent::Message(message));
        }

        let acknowledgement_required = self.upstream_acknowledgement_period != 0
            && sequence % self.upstream_acknowledgement_period == 0;
        self.expected_sequence = self
            .expected_sequence
            .checked_add(1)
            .ok_or(PrintMakerProtocolError::MessageTooLarge)?;

        Ok(PrintMakerEnvelopeEvent::FragmentAccepted {
            acknowledgement_required,
        })
    }

    /// Clears an incomplete response after disconnect or protocol failure.
    pub fn reset(&mut self) {
        self.expected_sequence = 1;
        self.message.clear();
    }
}

/// Portable PrintMaker connection and cleanup state.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PrintMakerSessionState {
    /// No native connection is owned.
    Disconnected,

    /// BLE is connected and interface negotiation is pending.
    ConfiguringInterface,

    /// Interface configuration passed and connection setup is pending.
    ConfiguringConnection,

    /// The session can issue identity, status, or print operations.
    Ready,

    /// A print-start response is pending.
    AllocatingJob,

    /// A job exists and must be transferred or explicitly dropped.
    JobAllocated,

    /// JPEG bytes are being transferred.
    Transferring,

    /// JPEG transfer completed, but physical job completion is not yet proven.
    AwaitingPhysicalCompletion,

    /// A drop-job acknowledgement is pending.
    DroppingJob,

    /// Cleanup is required before the cartridge can safely be used.
    RecoveryRequired,
}

/// Events accepted by the portable PrintMaker session state machine.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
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

    /// JPEG transfer began for the allocated job.
    BeginTransfer,

    /// JPEG transfer reached its complete acknowledgement.
    TransferSucceeded,

    /// Status polling proved that the physical job is no longer active.
    PhysicalCompletionVerified,

    /// Explicit drop began for the allocated job.
    BeginDrop,

    /// Explicit drop completed and post-drop status proved no current job.
    DropVerified,

    /// The current operation failed.
    OperationFailed,

    /// Native transport disconnected.
    Disconnected,
}

/// Advances the portable PrintMaker lifecycle without performing native I/O.
pub fn transition_printmaker_session(
    state: PrintMakerSessionState,
    event: PrintMakerSessionEvent,
) -> Result<PrintMakerSessionState, PrintMakerProtocolError> {
    let next_state = match (state, event) {
        (PrintMakerSessionState::Disconnected, PrintMakerSessionEvent::BeginConnection) => {
            PrintMakerSessionState::ConfiguringInterface
        }
        (
            PrintMakerSessionState::ConfiguringInterface,
            PrintMakerSessionEvent::InterfaceConfigured,
        ) => PrintMakerSessionState::ConfiguringConnection,
        (
            PrintMakerSessionState::ConfiguringConnection,
            PrintMakerSessionEvent::ConnectionConfigured,
        ) => PrintMakerSessionState::Ready,
        (PrintMakerSessionState::Ready, PrintMakerSessionEvent::BeginAllocation) => {
            PrintMakerSessionState::AllocatingJob
        }
        (PrintMakerSessionState::AllocatingJob, PrintMakerSessionEvent::AllocationSucceeded) => {
            PrintMakerSessionState::JobAllocated
        }
        (PrintMakerSessionState::JobAllocated, PrintMakerSessionEvent::BeginTransfer) => {
            PrintMakerSessionState::Transferring
        }
        (PrintMakerSessionState::Transferring, PrintMakerSessionEvent::TransferSucceeded) => {
            PrintMakerSessionState::AwaitingPhysicalCompletion
        }
        (
            PrintMakerSessionState::AwaitingPhysicalCompletion,
            PrintMakerSessionEvent::PhysicalCompletionVerified,
        ) => PrintMakerSessionState::Ready,
        (PrintMakerSessionState::AwaitingPhysicalCompletion, PrintMakerSessionEvent::BeginDrop) => {
            PrintMakerSessionState::DroppingJob
        }
        (PrintMakerSessionState::JobAllocated, PrintMakerSessionEvent::BeginDrop)
        | (PrintMakerSessionState::Transferring, PrintMakerSessionEvent::BeginDrop)
        | (PrintMakerSessionState::RecoveryRequired, PrintMakerSessionEvent::BeginDrop) => {
            PrintMakerSessionState::DroppingJob
        }
        (PrintMakerSessionState::DroppingJob, PrintMakerSessionEvent::DropVerified) => {
            PrintMakerSessionState::Ready
        }
        (PrintMakerSessionState::ConfiguringInterface, PrintMakerSessionEvent::OperationFailed)
        | (
            PrintMakerSessionState::ConfiguringConnection,
            PrintMakerSessionEvent::OperationFailed,
        )
        | (PrintMakerSessionState::Ready, PrintMakerSessionEvent::OperationFailed) => {
            PrintMakerSessionState::Disconnected
        }
        (PrintMakerSessionState::AllocatingJob, PrintMakerSessionEvent::OperationFailed)
        | (PrintMakerSessionState::JobAllocated, PrintMakerSessionEvent::OperationFailed)
        | (PrintMakerSessionState::Transferring, PrintMakerSessionEvent::OperationFailed)
        | (
            PrintMakerSessionState::AwaitingPhysicalCompletion,
            PrintMakerSessionEvent::OperationFailed,
        )
        | (PrintMakerSessionState::DroppingJob, PrintMakerSessionEvent::OperationFailed) => {
            PrintMakerSessionState::RecoveryRequired
        }
        (PrintMakerSessionState::Ready, PrintMakerSessionEvent::Disconnected)
        | (PrintMakerSessionState::ConfiguringInterface, PrintMakerSessionEvent::Disconnected)
        | (PrintMakerSessionState::ConfiguringConnection, PrintMakerSessionEvent::Disconnected) => {
            PrintMakerSessionState::Disconnected
        }
        (PrintMakerSessionState::AllocatingJob, PrintMakerSessionEvent::Disconnected)
        | (PrintMakerSessionState::JobAllocated, PrintMakerSessionEvent::Disconnected)
        | (PrintMakerSessionState::Transferring, PrintMakerSessionEvent::Disconnected)
        | (
            PrintMakerSessionState::AwaitingPhysicalCompletion,
            PrintMakerSessionEvent::Disconnected,
        )
        | (PrintMakerSessionState::DroppingJob, PrintMakerSessionEvent::Disconnected) => {
            PrintMakerSessionState::RecoveryRequired
        }
        (PrintMakerSessionState::RecoveryRequired, PrintMakerSessionEvent::Disconnected) => {
            PrintMakerSessionState::RecoveryRequired
        }
        _ => return Err(PrintMakerProtocolError::InvalidSessionTransition),
    };

    Ok(next_state)
}

/// Parses HPLPP service data from a PrintMaker advertisement.
pub fn parse_printmaker_advertisement(
    data: &[u8],
) -> Result<PrintMakerAdvertisement, PrintMakerProtocolError> {
    if data.len() != 4 && data.len() != 6 {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    Ok(PrintMakerAdvertisement {
        super_model: u16::from_le_bytes([data[0], data[1]]),
        flags: u16::from_le_bytes([data[2], data[3]]),
        sub_model: data
            .get(4..6)
            .map(|bytes| u16::from_le_bytes([bytes[0], bytes[1]])),
    })
}

/// Creates the read-only BLE interface-configuration request.
pub fn encode_printmaker_interface_configuration_request() -> Vec<u8> {
    vec![COMMAND_INTERFACE_CONFIGURATION_REQUEST, 0x01, 0x00]
}

/// Parses the BLE interface-configuration response.
pub fn parse_printmaker_interface_configuration_response(
    message: &[u8],
) -> Result<PrintMakerInterfaceConfiguration, PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_INTERFACE_CONFIGURATION_RESPONSE, 5)?;
    if message[1] != 0x01 {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    Ok(PrintMakerInterfaceConfiguration {
        packet_size: u16::from_le_bytes([message[2], message[3]]),
        upstream_acknowledgement_period: message[4],
    })
}

/// Creates an HPLPP connection-setup request for the host message limit.
pub fn encode_printmaker_connection_setup_request(
    maximum_host_message_size: u16,
) -> Result<Vec<u8>, PrintMakerProtocolError> {
    if maximum_host_message_size == 0 {
        return Err(PrintMakerProtocolError::InvalidPacketLimit);
    }

    let size = maximum_host_message_size.to_le_bytes();
    Ok(vec![COMMAND_CONNECTION_SETUP_REQUEST, size[0], size[1]])
}

/// Parses the HPLPP connection-setup response.
pub fn parse_printmaker_connection_setup_response(
    message: &[u8],
) -> Result<PrintMakerConnectionConfiguration, PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_CONNECTION_SETUP_RESPONSE, 4)?;

    Ok(PrintMakerConnectionConfiguration {
        maximum_target_message_size: u16::from_le_bytes([message[1], message[2]]),
        security_level: message[3],
    })
}

/// Creates the redacted identity request qualified on the tested firmware.
pub fn encode_printmaker_identity_request() -> Vec<u8> {
    vec![
        COMMAND_READ_SYSTEM_ATTRIBUTES_REQUEST,
        0x01,
        0x02,
        0x03,
        0x04,
        0x07,
        0x08,
        0x09,
        0x0A,
        0x0C,
        0x0D,
        0x0E,
    ]
}

/// Parses the non-secret identity response qualified on the tested firmware.
pub fn parse_printmaker_identity_response(
    message: &[u8],
) -> Result<PrintMakerIdentity, PrintMakerProtocolError> {
    require_command(message, COMMAND_READ_SYSTEM_ATTRIBUTES_RESPONSE)?;
    let mut cursor = ByteCursor::new(&message[1..]);
    let mut identity = PrintMakerIdentity::default();

    while cursor.has_remaining() {
        match cursor.read_u8()? {
            0x01 => identity.software_version = Some(cursor.read_string()?),
            0x02 => identity.protocol_version = Some(cursor.read_u16()?),
            0x03 => identity.immutable_name = Some(cursor.read_string()?),
            0x04 => identity.custom_name_present = !cursor.read_string()?.is_empty(),
            0x07 => identity.security_mode = Some(cursor.read_u8()?),
            0x08 => identity.feature_set_version = Some(cursor.read_u16()?),
            0x09 => identity.super_model = Some(cursor.read_u16()?),
            0x0A => identity.sub_model = Some(cursor.read_u16()?),
            0x0C => identity.hardware_version = Some(cursor.read_string()?),
            0x0D => identity.setup_state = Some(cursor.read_u8()?),
            0x0E => {
                cursor.read_u32()?;
                identity.born_on_date_present = true;
            }
            _ => return Err(PrintMakerProtocolError::UnsupportedField),
        }
    }

    Ok(identity)
}

/// Creates the exact eight-field status request accepted by tested firmware.
pub fn encode_printmaker_status_request() -> Vec<u8> {
    vec![
        COMMAND_READ_STATUS_REQUEST,
        0x01,
        0x02,
        0x03,
        0x04,
        0x05,
        0x06,
        0x0A,
        0x0B,
    ]
}

/// Parses the exact fixed-width status fields accepted by tested firmware.
pub fn parse_printmaker_status_response(
    message: &[u8],
) -> Result<PrintMakerStatus, PrintMakerProtocolError> {
    require_command(message, COMMAND_READ_STATUS_RESPONSE)?;
    let mut cursor = ByteCursor::new(&message[1..]);
    let mut status = PrintMakerStatus::default();

    while cursor.has_remaining() {
        match cursor.read_u8()? {
            0x01 => status.system_flags = Some(cursor.read_u32()?),
            0x02 => status.print_status = Some(cursor.read_u8()?),
            0x03 => status.battery_level = Some(cursor.read_u8()?),
            0x04 => status.print_progress = Some(cursor.read_u8()?),
            0x05 => status.current_job = Some(cursor.read_u16()?),
            0x06 => status.battery_status = Some(cursor.read_u8()?),
            0x0A => status.supply_type = Some(cursor.read_u8()?),
            0x0B => status.supply_level = Some(cursor.read_u8()?),
            _ => return Err(PrintMakerProtocolError::UnsupportedField),
        }
    }

    Ok(status)
}

/// Creates a print-start request that allocates one non-empty JPEG file.
pub fn encode_printmaker_print_start_request(
    jpeg_length: u32,
) -> Result<Vec<u8>, PrintMakerProtocolError> {
    if jpeg_length == 0 {
        return Err(PrintMakerProtocolError::EmptyPrintData);
    }

    let length = jpeg_length.to_le_bytes();
    Ok(vec![
        COMMAND_PRINT_START_REQUEST,
        0x01,
        length[0],
        length[1],
        length[2],
        length[3],
    ])
}

/// Parses the file handle and job identifier allocated by print start.
pub fn parse_printmaker_print_start_response(
    message: &[u8],
) -> Result<PrintMakerPrintAllocation, PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_PRINT_START_RESPONSE, 4)?;

    Ok(PrintMakerPrintAllocation {
        file_handle: message[1],
        job_identifier: u16::from_le_bytes([message[2], message[3]]),
    })
}

/// Creates the only initially qualified job property: one physical copy.
pub fn encode_printmaker_single_copy_property_request(job_identifier: u16) -> Vec<u8> {
    let identifier = job_identifier.to_le_bytes();
    vec![
        COMMAND_WRITE_JOB_PROPERTY_REQUEST,
        identifier[0],
        identifier[1],
        0x03,
        0x01,
    ]
}

/// Validates the empty write-job-property acknowledgement.
pub fn parse_printmaker_job_property_response(
    message: &[u8],
) -> Result<(), PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_WRITE_JOB_PROPERTY_RESPONSE, 1)
}

/// Creates one non-empty JPEG file-write request for an allocated handle.
pub fn encode_printmaker_file_write_request(
    file_handle: u8,
    chunk: &[u8],
) -> Result<Vec<u8>, PrintMakerProtocolError> {
    if chunk.is_empty() {
        return Err(PrintMakerProtocolError::EmptyPrintData);
    }

    let mut message = Vec::with_capacity(chunk.len() + 2);
    message.push(COMMAND_FILE_WRITE_REQUEST);
    message.push(file_handle);
    message.extend_from_slice(chunk);

    Ok(message)
}

/// Parses and validates one file-write acknowledgement envelope.
pub fn parse_printmaker_file_write_response(
    message: &[u8],
) -> Result<PrintMakerFileWriteAcknowledgement, PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_FILE_WRITE_RESPONSE, 11)?;
    let status = match message[2] {
        0x01 => PrintMakerFileWriteStatus::Continue,
        0x02 => PrintMakerFileWriteStatus::Complete,
        0x03 => PrintMakerFileWriteStatus::Cancelled,
        0x04 => PrintMakerFileWriteStatus::Failed,
        _ => return Err(PrintMakerProtocolError::MalformedMessage),
    };

    Ok(PrintMakerFileWriteAcknowledgement {
        file_handle: message[1],
        status,
        received_length: u32::from_le_bytes([message[3], message[4], message[5], message[6]]),
        total_length: u32::from_le_bytes([message[7], message[8], message[9], message[10]]),
    })
}

/// Validates a transfer acknowledgement against the active file and JPEG size.
pub fn validate_printmaker_file_write_acknowledgement(
    acknowledgement: PrintMakerFileWriteAcknowledgement,
    expected_file_handle: u8,
    expected_total_length: u32,
    previous_received_length: u32,
) -> Result<(), PrintMakerProtocolError> {
    if acknowledgement.file_handle != expected_file_handle
        || acknowledgement.total_length != expected_total_length
        || acknowledgement.received_length < previous_received_length
        || acknowledgement.received_length > expected_total_length
    {
        return Err(PrintMakerProtocolError::InvalidTransferAcknowledgement);
    }

    if acknowledgement.status == PrintMakerFileWriteStatus::Complete
        && acknowledgement.received_length != expected_total_length
    {
        return Err(PrintMakerProtocolError::InvalidTransferAcknowledgement);
    }

    if acknowledgement.status == PrintMakerFileWriteStatus::Continue
        && acknowledgement.received_length == expected_total_length
    {
        return Err(PrintMakerProtocolError::InvalidTransferAcknowledgement);
    }

    Ok(())
}

/// Creates a request to drop exactly one known allocated job.
pub fn encode_printmaker_drop_job_request(job_identifier: u16) -> Vec<u8> {
    let identifier = job_identifier.to_le_bytes();
    vec![COMMAND_DROP_JOB_REQUEST, identifier[0], identifier[1]]
}

/// Validates the empty drop-job acknowledgement.
pub fn parse_printmaker_drop_job_response(message: &[u8]) -> Result<(), PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_DROP_JOB_RESPONSE, 1)
}

/// Creates the read-only job-list request used only as optional diagnostics.
pub fn encode_printmaker_list_jobs_request() -> Vec<u8> {
    vec![COMMAND_LIST_JOBS_REQUEST]
}

/// Parses a job-list response into little-endian identifiers.
pub fn parse_printmaker_list_jobs_response(
    message: &[u8],
) -> Result<Vec<u16>, PrintMakerProtocolError> {
    require_command(message, COMMAND_LIST_JOBS_RESPONSE)?;
    let (job_identifiers, remainder) = message[1..].as_chunks::<2>();
    if !remainder.is_empty() {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    Ok(job_identifiers
        .iter()
        .map(|bytes| u16::from_le_bytes(*bytes))
        .collect())
}

/// Parses a printer-originated HPLPP error response.
pub fn parse_printmaker_error(
    message: &[u8],
) -> Result<PrintMakerDeviceError, PrintMakerProtocolError> {
    require_command_and_length(message, COMMAND_ERROR, 3)?;
    Ok(PrintMakerDeviceError {
        command: message[1],
        error_code: message[2],
    })
}

/// Parses an unsolicited target event without assigning unverified semantics.
pub fn parse_printmaker_target_event(
    message: &[u8],
) -> Result<PrintMakerTargetEvent, PrintMakerProtocolError> {
    require_command(message, COMMAND_TARGET_EVENT)?;
    if message.len() < 3 {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    Ok(PrintMakerTargetEvent {
        identifier: u16::from_le_bytes([message[1], message[2]]),
        payload: message[3..].to_vec(),
    })
}

/// Returns the response command paired with a supported request message.
pub fn expected_printmaker_response_command(request: &[u8]) -> Result<u8, PrintMakerProtocolError> {
    let request_command = *request
        .first()
        .ok_or(PrintMakerProtocolError::MalformedMessage)?;
    match request_command {
        COMMAND_READ_SYSTEM_ATTRIBUTES_REQUEST => Ok(COMMAND_READ_SYSTEM_ATTRIBUTES_RESPONSE),
        COMMAND_READ_STATUS_REQUEST => Ok(COMMAND_READ_STATUS_RESPONSE),
        COMMAND_INTERFACE_CONFIGURATION_REQUEST => Ok(COMMAND_INTERFACE_CONFIGURATION_RESPONSE),
        COMMAND_PRINT_START_REQUEST => Ok(COMMAND_PRINT_START_RESPONSE),
        COMMAND_FILE_WRITE_REQUEST => Ok(COMMAND_FILE_WRITE_RESPONSE),
        COMMAND_CONNECTION_SETUP_REQUEST => Ok(COMMAND_CONNECTION_SETUP_RESPONSE),
        COMMAND_LIST_JOBS_REQUEST => Ok(COMMAND_LIST_JOBS_RESPONSE),
        COMMAND_WRITE_JOB_PROPERTY_REQUEST => Ok(COMMAND_WRITE_JOB_PROPERTY_RESPONSE),
        COMMAND_DROP_JOB_REQUEST => Ok(COMMAND_DROP_JOB_RESPONSE),
        _ => Err(PrintMakerProtocolError::UnsupportedField),
    }
}

/// Classifies an incoming message while allowing target events to interleave.
pub fn classify_printmaker_incoming_message(
    message: &[u8],
    expected_response_command: u8,
) -> Result<PrintMakerIncomingMessageKind, PrintMakerProtocolError> {
    let command = *message
        .first()
        .ok_or(PrintMakerProtocolError::MalformedMessage)?;
    match command {
        COMMAND_ERROR => Ok(PrintMakerIncomingMessageKind::DeviceError),
        COMMAND_TARGET_EVENT => Ok(PrintMakerIncomingMessageKind::TargetEvent),
        command if command == expected_response_command => {
            Ok(PrintMakerIncomingMessageKind::ExpectedResponse)
        }
        _ => Err(PrintMakerProtocolError::UnexpectedCommand),
    }
}

/// Fragments one complete HPLPP message into serialized BLE envelopes.
pub fn fragment_printmaker_message(
    message: &[u8],
    negotiated_packet_size: usize,
    native_write_limit: usize,
) -> Result<Vec<Vec<u8>>, PrintMakerProtocolError> {
    if message.is_empty() {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    let packet_size = negotiated_packet_size.min(native_write_limit);
    if packet_size < 2 {
        return Err(PrintMakerProtocolError::InvalidPacketLimit);
    }

    let payload_size = packet_size - 1;
    let packet_count = message.len().div_ceil(payload_size);
    if packet_count == 0 || packet_count > 127 {
        return Err(PrintMakerProtocolError::MessageTooLarge);
    }

    let mut packets = Vec::with_capacity(packet_count);
    for (index, chunk) in message.chunks(payload_size).enumerate() {
        let sequence =
            u8::try_from(index + 1).map_err(|_| PrintMakerProtocolError::MessageTooLarge)?;
        let is_final = index + 1 == packet_count;
        let header = if is_final { sequence | 0x80 } else { sequence };
        let mut packet = Vec::with_capacity(chunk.len() + 1);
        packet.push(header);
        packet.extend_from_slice(chunk);
        packets.push(packet);
    }

    Ok(packets)
}

fn require_command(message: &[u8], command: u8) -> Result<(), PrintMakerProtocolError> {
    let received_command = *message
        .first()
        .ok_or(PrintMakerProtocolError::MalformedMessage)?;
    if received_command != command {
        return Err(PrintMakerProtocolError::UnexpectedCommand);
    }

    Ok(())
}

fn require_command_and_length(
    message: &[u8],
    command: u8,
    length: usize,
) -> Result<(), PrintMakerProtocolError> {
    require_command(message, command)?;
    if message.len() != length {
        return Err(PrintMakerProtocolError::MalformedMessage);
    }

    Ok(())
}

struct ByteCursor<'a> {
    data: &'a [u8],
    index: usize,
}

impl<'a> ByteCursor<'a> {
    fn new(data: &'a [u8]) -> Self {
        Self { data, index: 0 }
    }

    fn has_remaining(&self) -> bool {
        self.index < self.data.len()
    }

    fn read_u8(&mut self) -> Result<u8, PrintMakerProtocolError> {
        let value = self
            .data
            .get(self.index)
            .copied()
            .ok_or(PrintMakerProtocolError::MalformedMessage)?;
        self.index += 1;
        Ok(value)
    }

    fn read_u16(&mut self) -> Result<u16, PrintMakerProtocolError> {
        Ok(u16::from_le_bytes([self.read_u8()?, self.read_u8()?]))
    }

    fn read_u32(&mut self) -> Result<u32, PrintMakerProtocolError> {
        Ok(u32::from_le_bytes([
            self.read_u8()?,
            self.read_u8()?,
            self.read_u8()?,
            self.read_u8()?,
        ]))
    }

    fn read_variable_length(&mut self) -> Result<usize, PrintMakerProtocolError> {
        let mut value = 0usize;
        for shift in (0..35).step_by(7) {
            let byte = self.read_u8()?;
            value |= usize::from(byte & 0x7F) << shift;
            if byte & 0x80 == 0 {
                return Ok(value);
            }
        }

        Err(PrintMakerProtocolError::MalformedString)
    }

    fn read_string(&mut self) -> Result<String, PrintMakerProtocolError> {
        let length = self.read_variable_length()?;
        let end = self
            .index
            .checked_add(length)
            .ok_or(PrintMakerProtocolError::MalformedString)?;
        let bytes = self
            .data
            .get(self.index..end)
            .ok_or(PrintMakerProtocolError::MalformedString)?;
        self.index = end;

        String::from_utf8(bytes.to_vec()).map_err(|_| PrintMakerProtocolError::MalformedString)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_physically_observed_advertisement() {
        let advertisement = parse_printmaker_advertisement(&[0xE8, 0x4D, 0x06, 0x00, 0x01, 0x00]);

        assert_eq!(
            advertisement,
            Ok(PrintMakerAdvertisement {
                super_model: PRINTMAKER_SUPER_MODEL,
                flags: 0x0006,
                sub_model: Some(1),
            })
        );
    }

    #[test]
    fn encodes_and_parses_physically_observed_negotiation() {
        assert_eq!(
            encode_printmaker_interface_configuration_request(),
            vec![0x0A, 0x01, 0x00]
        );
        assert_eq!(
            parse_printmaker_interface_configuration_response(&[0x0B, 0x01, 0x02, 0x02, 0x00]),
            Ok(PrintMakerInterfaceConfiguration {
                packet_size: 514,
                upstream_acknowledgement_period: 0,
            })
        );
        assert_eq!(
            encode_printmaker_connection_setup_request(4_096),
            Ok(vec![0x24, 0x00, 0x10])
        );
        assert_eq!(
            parse_printmaker_connection_setup_response(&[0x25, 0xE8, 0x03, 0x21]),
            Ok(PrintMakerConnectionConfiguration {
                maximum_target_message_size: 1_000,
                security_level: 33,
            })
        );
    }

    #[test]
    fn parses_synthetic_redacted_identity_fixture() {
        let mut message = vec![0x05, 0x01, 0x10];
        message.extend_from_slice(b"PRINTMAKER_2111D");
        message.extend_from_slice(&[0x02, 0x01, 0x00, 0x03, 0x0D]);
        message.extend_from_slice(b"PRINTMAKER QA");
        message.extend_from_slice(&[
            0x04, 0x00, 0x07, 0x01, 0x08, 0x01, 0x00, 0x09, 0xE8, 0x4D, 0x0A, 0x01, 0x00, 0x0C,
            0x05,
        ]);
        message.extend_from_slice(b"27154");
        message.extend_from_slice(&[0x0D, 0x00, 0x0E, 0x01, 0x02, 0x03, 0x04]);

        let identity = parse_printmaker_identity_response(&message).expect("identity");

        assert_eq!(
            identity.software_version.as_deref(),
            Some("PRINTMAKER_2111D")
        );
        assert_eq!(identity.immutable_name.as_deref(), Some("PRINTMAKER QA"));
        assert_eq!(identity.super_model, Some(PRINTMAKER_SUPER_MODEL));
        assert_eq!(identity.sub_model, Some(1));
        assert_eq!(identity.hardware_version.as_deref(), Some("27154"));
        assert!(identity.born_on_date_present);
        assert!(!identity.custom_name_present);
    }

    #[test]
    fn distinguishes_disconnected_and_connected_supply_status() {
        let disconnected = [
            0x09, 0x01, 0x01, 0x00, 0x00, 0x00, 0x02, 0x01, 0x03, 0x24, 0x04, 0x00, 0x05, 0x00,
            0x00, 0x06, 0x01, 0x0A, 0xFF, 0x0B, 0x00,
        ];
        let connected = [
            0x09, 0x01, 0x01, 0x00, 0x00, 0x00, 0x02, 0x01, 0x03, 0x22, 0x04, 0x00, 0x05, 0x00,
            0x00, 0x06, 0x01, 0x0A, 0xFF, 0x0B, 0x64,
        ];

        let disconnected_status =
            parse_printmaker_status_response(&disconnected).expect("disconnected status");
        let connected_status =
            parse_printmaker_status_response(&connected).expect("connected status");

        assert_eq!(disconnected_status.current_job, Some(0));
        assert_eq!(disconnected_status.supply_level, Some(0));
        assert_eq!(connected_status.current_job, Some(0));
        assert_eq!(connected_status.supply_level, Some(100));
        assert_eq!(
            disconnected_status.supply_type,
            connected_status.supply_type
        );
    }

    #[test]
    fn encodes_all_initial_print_and_cleanup_commands() {
        assert_eq!(
            encode_printmaker_print_start_request(1_000),
            Ok(vec![0x0C, 0x01, 0xE8, 0x03, 0x00, 0x00])
        );
        assert_eq!(
            parse_printmaker_print_start_response(&[0x0D, 0x07, 0x34, 0x12]),
            Ok(PrintMakerPrintAllocation {
                file_handle: 7,
                job_identifier: 0x1234,
            })
        );
        assert_eq!(
            encode_printmaker_single_copy_property_request(0x1234),
            vec![0x30, 0x34, 0x12, 0x03, 0x01]
        );
        assert_eq!(
            encode_printmaker_file_write_request(7, &[0xFF, 0xD8]),
            Ok(vec![0x0E, 0x07, 0xFF, 0xD8])
        );
        assert_eq!(
            encode_printmaker_drop_job_request(0x1234),
            vec![0x32, 0x34, 0x12]
        );
        assert_eq!(parse_printmaker_drop_job_response(&[0x33]), Ok(()));
    }

    #[test]
    fn validates_authoritative_file_write_progress() {
        let acknowledgement = parse_printmaker_file_write_response(&[
            0x0F, 0x07, 0x01, 0xE8, 0x03, 0x00, 0x00, 0xD0, 0x07, 0x00, 0x00,
        ])
        .expect("file write response");

        assert_eq!(
            validate_printmaker_file_write_acknowledgement(acknowledgement, 7, 2_000, 500),
            Ok(())
        );
        assert_eq!(
            validate_printmaker_file_write_acknowledgement(acknowledgement, 8, 2_000, 500),
            Err(PrintMakerProtocolError::InvalidTransferAcknowledgement)
        );

        let invalid_continue = PrintMakerFileWriteAcknowledgement {
            received_length: 2_000,
            ..acknowledgement
        };
        assert_eq!(
            validate_printmaker_file_write_acknowledgement(invalid_continue, 7, 2_000, 500),
            Err(PrintMakerProtocolError::InvalidTransferAcknowledgement)
        );
    }

    #[test]
    fn preserves_device_error_command_and_reason() {
        assert_eq!(
            parse_printmaker_error(&[0x01, 0x32, 0x05]),
            Ok(PrintMakerDeviceError {
                command: 0x32,
                error_code: 0x05,
            })
        );
    }

    #[test]
    fn routes_expected_responses_and_interleaved_events() {
        let request = encode_printmaker_status_request();
        let expected = expected_printmaker_response_command(&request)
            .expect("status request must declare its response");

        assert_eq!(expected, 0x09);
        assert_eq!(
            classify_printmaker_incoming_message(&[0x03, 0x01, 0x00], expected),
            Ok(PrintMakerIncomingMessageKind::TargetEvent)
        );
        assert_eq!(
            classify_printmaker_incoming_message(&[0x01, 0x08, 0x05], expected),
            Ok(PrintMakerIncomingMessageKind::DeviceError)
        );
        assert_eq!(
            classify_printmaker_incoming_message(&[0x09], expected),
            Ok(PrintMakerIncomingMessageKind::ExpectedResponse)
        );
    }

    #[test]
    fn fragments_at_native_limit_and_reassembles_message() {
        let message = vec![0xA5; 1_000];
        let packets = fragment_printmaker_message(&message, 514, 512).expect("packets");

        assert_eq!(packets.len(), 2);
        assert_eq!(packets[0].len(), 512);
        assert_eq!(packets[0][0], 0x01);
        assert_eq!(packets[1].len(), 490);
        assert_eq!(packets[1][0], 0x82);

        let mut assembler = PrintMakerEnvelopeAssembler::new(1_000, 0).expect("assembler");
        assert_eq!(
            assembler.consume(&packets[0]),
            Ok(PrintMakerEnvelopeEvent::FragmentAccepted {
                acknowledgement_required: false,
            })
        );
        assert_eq!(
            assembler.consume(&packets[1]),
            Ok(PrintMakerEnvelopeEvent::Message(message))
        );
    }

    #[test]
    fn job_owning_failures_require_verified_drop_before_ready() {
        let mut state = PrintMakerSessionState::Disconnected;
        for event in [
            PrintMakerSessionEvent::BeginConnection,
            PrintMakerSessionEvent::InterfaceConfigured,
            PrintMakerSessionEvent::ConnectionConfigured,
            PrintMakerSessionEvent::BeginAllocation,
            PrintMakerSessionEvent::AllocationSucceeded,
            PrintMakerSessionEvent::OperationFailed,
        ] {
            state = transition_printmaker_session(state, event).expect("transition");
        }

        assert_eq!(state, PrintMakerSessionState::RecoveryRequired);
        assert_eq!(
            transition_printmaker_session(state, PrintMakerSessionEvent::Disconnected),
            Ok(PrintMakerSessionState::RecoveryRequired)
        );
        state = transition_printmaker_session(state, PrintMakerSessionEvent::BeginDrop)
            .expect("begin drop");
        state = transition_printmaker_session(state, PrintMakerSessionEvent::DropVerified)
            .expect("drop verified");
        assert_eq!(state, PrintMakerSessionState::Ready);
    }

    #[test]
    fn rejects_disconnect_that_would_hide_an_allocated_job() {
        assert_eq!(
            transition_printmaker_session(
                PrintMakerSessionState::JobAllocated,
                PrintMakerSessionEvent::Disconnected,
            ),
            Ok(PrintMakerSessionState::RecoveryRequired)
        );
        assert_eq!(
            encode_printmaker_print_start_request(0),
            Err(PrintMakerProtocolError::EmptyPrintData)
        );
    }

    #[test]
    fn treats_an_ambiguous_allocation_failure_as_recovery_required() {
        assert_eq!(
            transition_printmaker_session(
                PrintMakerSessionState::AllocatingJob,
                PrintMakerSessionEvent::OperationFailed,
            ),
            Ok(PrintMakerSessionState::RecoveryRequired)
        );
        assert_eq!(
            transition_printmaker_session(
                PrintMakerSessionState::AllocatingJob,
                PrintMakerSessionEvent::Disconnected,
            ),
            Ok(PrintMakerSessionState::RecoveryRequired)
        );
    }

    #[test]
    fn requires_physical_completion_after_jpeg_transfer() {
        let awaiting_completion = transition_printmaker_session(
            PrintMakerSessionState::Transferring,
            PrintMakerSessionEvent::TransferSucceeded,
        )
        .expect("transfer completion");

        assert_eq!(
            awaiting_completion,
            PrintMakerSessionState::AwaitingPhysicalCompletion
        );
        assert_eq!(
            transition_printmaker_session(
                awaiting_completion,
                PrintMakerSessionEvent::PhysicalCompletionVerified,
            ),
            Ok(PrintMakerSessionState::Ready)
        );
    }
}
