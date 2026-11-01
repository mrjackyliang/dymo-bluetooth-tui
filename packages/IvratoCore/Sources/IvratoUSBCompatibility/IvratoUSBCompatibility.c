#include "IvratoUSBCompatibility.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdlib.h>

typedef struct {
    IOUSBInterfaceInterface942 **interface;
    uint8_t bulk_input_pipe;
    uint8_t bulk_output_pipe;
    uint16_t bulk_input_packet_size;
} IvratoZ300LegacyConnectionStorage;

IOReturn ivrato_z300_legacy_configure_device(io_service_t service) {
    if (service == IO_OBJECT_NULL) {
        return kIOReturnBadArgument;
    }

    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    IOReturn result = IOCreatePlugInInterfaceForService(
        service,
        kIOUSBDeviceUserClientTypeID,
        kIOCFPlugInInterfaceID,
        &plugin,
        &score
    );
    if (result != kIOReturnSuccess || plugin == NULL) {
        return result == kIOReturnSuccess ? kIOReturnError : result;
    }

    IOUSBDeviceInterface942 **device = NULL;
    HRESULT query_result = (*plugin)->QueryInterface(
        plugin,
        CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID942),
        (LPVOID *)&device
    );
    IODestroyPlugInInterface(plugin);
    if (query_result != S_OK || device == NULL) {
        return kIOReturnUnsupported;
    }

    result = (*device)->USBDeviceOpen(device);
    if (result != kIOReturnSuccess) {
        (*device)->Release(device);
        return result;
    }

    UInt8 configuration_count = 0;
    result = (*device)->GetNumberOfConfigurations(
        device,
        &configuration_count
    );
    if (result == kIOReturnSuccess && configuration_count == 0) {
        result = kIOReturnNotFound;
    }

    IOUSBConfigurationDescriptorPtr descriptor = NULL;
    if (result == kIOReturnSuccess) {
        result = (*device)->GetConfigurationDescriptorPtr(
            device,
            0,
            &descriptor
        );
    }
    if (result == kIOReturnSuccess && descriptor == NULL) {
        result = kIOReturnNotFound;
    }
    if (result == kIOReturnSuccess && descriptor->bConfigurationValue == 0) {
        result = kIOReturnBadArgument;
    }

    if (result == kIOReturnSuccess) {
        result = (*device)->SetConfigurationV2(
            device,
            descriptor->bConfigurationValue,
            true,
            false
        );
    }

    IOReturn close_result = (*device)->USBDeviceClose(device);
    (*device)->Release(device);
    return result == kIOReturnSuccess ? close_result : result;
}

static IOReturn ivrato_z300_legacy_resolve_pipes(
    IvratoZ300LegacyConnectionStorage *connection
) {
    uint8_t endpoint_count = 0;
    IOReturn result = (*connection->interface)->GetNumEndpoints(
        connection->interface,
        &endpoint_count
    );
    if (result != kIOReturnSuccess) {
        return result;
    }

    for (uint8_t pipe = 1; pipe <= endpoint_count; pipe += 1) {
        uint8_t direction = 0;
        uint8_t number = 0;
        uint8_t transfer_type = 0;
        uint16_t maximum_packet_size = 0;
        uint8_t interval = 0;
        result = (*connection->interface)->GetPipeProperties(
            connection->interface,
            pipe,
            &direction,
            &number,
            &transfer_type,
            &maximum_packet_size,
            &interval
        );
        if (result != kIOReturnSuccess) {
            return result;
        }

        if (transfer_type != kUSBBulk) {
            continue;
        }

        if (direction == kUSBIn && number == 1) {
            connection->bulk_input_pipe = pipe;
            connection->bulk_input_packet_size = maximum_packet_size;
        } else if (direction == kUSBOut && number == 2) {
            connection->bulk_output_pipe = pipe;
        }
    }

    if (connection->bulk_input_pipe == 0
        || connection->bulk_output_pipe == 0
        || connection->bulk_input_packet_size == 0) {
        return kIOReturnNotFound;
    }

    return kIOReturnSuccess;
}

IOReturn ivrato_z300_legacy_open(
    io_service_t service,
    IvratoZ300LegacyConnection *connection
) {
    if (service == IO_OBJECT_NULL || connection == NULL) {
        return kIOReturnBadArgument;
    }

    *connection = NULL;
    IOCFPlugInInterface **plugin = NULL;
    SInt32 score = 0;
    IOReturn result = IOCreatePlugInInterfaceForService(
        service,
        kIOUSBInterfaceUserClientTypeID,
        kIOCFPlugInInterfaceID,
        &plugin,
        &score
    );
    if (result != kIOReturnSuccess || plugin == NULL) {
        return result == kIOReturnSuccess ? kIOReturnError : result;
    }

    IOUSBInterfaceInterface942 **interface = NULL;
    HRESULT query_result = (*plugin)->QueryInterface(
        plugin,
        CFUUIDGetUUIDBytes(kIOUSBInterfaceInterfaceID942),
        (LPVOID *)&interface
    );
    IODestroyPlugInInterface(plugin);
    if (query_result != S_OK || interface == NULL) {
        return kIOReturnUnsupported;
    }

    result = (*interface)->USBInterfaceOpen(interface);
    if (result != kIOReturnSuccess) {
        (*interface)->Release(interface);
        return result;
    }

    IvratoZ300LegacyConnectionStorage *storage = calloc(1, sizeof(*storage));
    if (storage == NULL) {
        (*interface)->USBInterfaceClose(interface);
        (*interface)->Release(interface);
        return kIOReturnNoMemory;
    }

    storage->interface = interface;
    result = ivrato_z300_legacy_resolve_pipes(storage);
    if (result != kIOReturnSuccess) {
        (*interface)->USBInterfaceClose(interface);
        (*interface)->Release(interface);
        free(storage);
        return result;
    }

    *connection = storage;
    return kIOReturnSuccess;
}

void ivrato_z300_legacy_close(IvratoZ300LegacyConnection connection) {
    IvratoZ300LegacyConnectionStorage *storage = connection;
    if (storage == NULL) {
        return;
    }

    if (storage->interface != NULL) {
        (*storage->interface)->USBInterfaceClose(storage->interface);
        (*storage->interface)->Release(storage->interface);
    }
    free(storage);
}

uint16_t ivrato_z300_legacy_bulk_input_packet_size(
    IvratoZ300LegacyConnection connection
) {
    IvratoZ300LegacyConnectionStorage *storage = connection;
    return storage == NULL ? 0 : storage->bulk_input_packet_size;
}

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
) {
    IvratoZ300LegacyConnectionStorage *storage = connection;
    if (storage == NULL || storage->interface == NULL || bytes_transferred == NULL) {
        return kIOReturnBadArgument;
    }

    IOUSBDevRequestTO transfer = {
        .bmRequestType = request_type,
        .bRequest = request,
        .wValue = value,
        .wIndex = index,
        .wLength = length,
        .pData = data,
        .wLenDone = 0,
        .noDataTimeout = timeout_milliseconds,
        .completionTimeout = timeout_milliseconds,
    };
    IOReturn result = (*storage->interface)->ControlRequestTO(
        storage->interface,
        0,
        &transfer
    );
    if (result == kIOReturnSuccess) {
        *bytes_transferred = transfer.wLenDone;
    }
    return result;
}

IOReturn ivrato_z300_legacy_read_bulk(
    IvratoZ300LegacyConnection connection,
    uint8_t endpoint_address,
    void *data,
    uint32_t *length,
    uint32_t timeout_milliseconds
) {
    IvratoZ300LegacyConnectionStorage *storage = connection;
    if (storage == NULL
        || storage->interface == NULL
        || endpoint_address != 0x81
        || data == NULL
        || length == NULL) {
        return kIOReturnBadArgument;
    }

    return (*storage->interface)->ReadPipeTO(
        storage->interface,
        storage->bulk_input_pipe,
        data,
        length,
        timeout_milliseconds,
        timeout_milliseconds
    );
}

IOReturn ivrato_z300_legacy_write_bulk(
    IvratoZ300LegacyConnection connection,
    uint8_t endpoint_address,
    void *data,
    uint32_t length,
    uint32_t timeout_milliseconds
) {
    IvratoZ300LegacyConnectionStorage *storage = connection;
    if (storage == NULL
        || storage->interface == NULL
        || endpoint_address != 0x02
        || data == NULL
        || length == 0) {
        return kIOReturnBadArgument;
    }

    return (*storage->interface)->WritePipeTO(
        storage->interface,
        storage->bulk_output_pipe,
        data,
        length,
        timeout_milliseconds,
        timeout_milliseconds
    );
}
