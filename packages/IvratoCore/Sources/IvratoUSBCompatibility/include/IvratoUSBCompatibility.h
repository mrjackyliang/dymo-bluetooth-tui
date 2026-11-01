#ifndef IVRATO_USB_COMPATIBILITY_H
#define IVRATO_USB_COMPATIBILITY_H

#include <IOKit/IOKitLib.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef void *IvratoZ300LegacyConnection;

IOReturn ivrato_z300_legacy_configure_device(io_service_t service);

IOReturn ivrato_z300_legacy_open(
    io_service_t service,
    IvratoZ300LegacyConnection *connection
);

void ivrato_z300_legacy_close(IvratoZ300LegacyConnection connection);

uint16_t ivrato_z300_legacy_bulk_input_packet_size(
    IvratoZ300LegacyConnection connection
);

IOReturn ivrato_z300_legacy_control_transfer(
    IvratoZ300LegacyConnection connection,
    uint8_t request_type,
    uint8_t request,
    uint16_t value,
    uint16_t index,
    void *data,
    uint16_t length,
    uint32_t timeout_milliseconds,
    uint32_t *bytes_transferred
);

IOReturn ivrato_z300_legacy_read_bulk(
    IvratoZ300LegacyConnection connection,
    uint8_t endpoint_address,
    void *data,
    uint32_t *length,
    uint32_t timeout_milliseconds
);

IOReturn ivrato_z300_legacy_write_bulk(
    IvratoZ300LegacyConnection connection,
    uint8_t endpoint_address,
    void *data,
    uint32_t length,
    uint32_t timeout_milliseconds
);

#ifdef __cplusplus
}
#endif

#endif
