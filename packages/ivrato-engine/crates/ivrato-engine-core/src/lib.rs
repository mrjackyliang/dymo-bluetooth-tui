//! Portable rules shared by Ivrato's native clients.

mod device_profile;
mod dymo;
mod printmaker;
mod z300;

pub use device_profile::{
    DesignCategory, DeviceCapability, DeviceProfile, PrintArea, PrintColorMode, PrintMediaLayout,
    PrintMediaOption, PrintWidthRange, RasterGeometry, RgbColor, ScanMode, ValidationError,
};
pub use dymo::{dymo_letratag_200b_profile, parse_dymo_letratag_mac_address};
pub use printmaker::{
    PRINTMAKER_PAIRING_IDENTIFIER, PRINTMAKER_RECEIVE_IDENTIFIER, PRINTMAKER_SERVICE_IDENTIFIER,
    PRINTMAKER_SUPER_MODEL, PRINTMAKER_TRANSMIT_IDENTIFIER, PrintMakerAdvertisement,
    PrintMakerConnectionConfiguration, PrintMakerDeviceError, PrintMakerEnvelopeAssembler,
    PrintMakerEnvelopeEvent, PrintMakerFileWriteAcknowledgement, PrintMakerFileWriteStatus,
    PrintMakerIdentity, PrintMakerIncomingMessageKind, PrintMakerInterfaceConfiguration,
    PrintMakerPrintAllocation, PrintMakerProtocolError, PrintMakerSessionEvent,
    PrintMakerSessionState, PrintMakerStatus, PrintMakerTargetEvent,
    classify_printmaker_incoming_message, encode_printmaker_connection_setup_request,
    encode_printmaker_drop_job_request, encode_printmaker_file_write_request,
    encode_printmaker_identity_request, encode_printmaker_interface_configuration_request,
    encode_printmaker_list_jobs_request, encode_printmaker_print_start_request,
    encode_printmaker_single_copy_property_request, encode_printmaker_status_request,
    expected_printmaker_response_command, fragment_printmaker_message,
    parse_printmaker_advertisement, parse_printmaker_connection_setup_response,
    parse_printmaker_drop_job_response, parse_printmaker_error,
    parse_printmaker_file_write_response, parse_printmaker_identity_response,
    parse_printmaker_interface_configuration_response, parse_printmaker_job_property_response,
    parse_printmaker_list_jobs_response, parse_printmaker_print_start_response,
    parse_printmaker_status_response, parse_printmaker_target_event, transition_printmaker_session,
    validate_printmaker_file_write_acknowledgement,
};
pub use z300::{
    DeviceSupportStatus, UsbDeviceIdentity, Z300CalibrationArtifact, Z300CalibrationFlashAdvance,
    Z300CalibrationFlashAdvanceStatus, Z300CalibrationFlashOperation,
    Z300CalibrationFlashOperationKind, Z300CalibrationFlashOperationOutcome,
    Z300CalibrationFlashPlan, Z300CalibrationFlashPlanError, Z300CalibrationFlashProgress,
    Z300CalibrationFlashTransactionState, Z300CalibrationHeader, Z300CalibrationTableError,
    Z300DocumentSensorError, Z300ScanParameters, Z300ScanResolution, Z300SessionEvent,
    Z300SessionState, Z300SessionTransitionError, Z300TransferDescriptor, Z300Variant,
    advance_z300_calibration_flash_transaction, begin_z300_calibration_flash_operation,
    build_z300_calibration_artifact, derive_z300_optical_black_offsets, derive_z300_white_gains,
    encode_z300_transfer_descriptor, initial_z300_calibration_flash_progress,
    interrupt_z300_calibration_flash_transaction, pack_z300_calibration_table,
    pack_z300_calibration_table_for_resolution, parse_z300_calibration_header,
    parse_z300_document_presence, parse_z300_scan_end_signal,
    plan_z300_calibration_flash_transaction, plustek_ephoto_z300_profile,
    plustek_ephoto_z300_variant, transition_z300_session, z300_calibration_flash_readback_matches,
    z300_calibration_readback_matches, z300_linear_gamma_ramp, z300_scan_parameters,
    z300_scan_timing_table,
};

/// Version of the records exposed through Ivrato's foreign function boundary.
pub const ENGINE_SCHEMA_VERSION: u32 = 9;
