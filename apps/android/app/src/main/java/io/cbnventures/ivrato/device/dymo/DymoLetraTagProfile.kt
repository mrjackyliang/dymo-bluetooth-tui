package io.cbnventures.ivrato.device.dymo

import io.cbnventures.ivrato.data.DesignCategory;
import io.cbnventures.ivrato.data.DeviceCapability;
import io.cbnventures.ivrato.data.DeviceIdentityField;
import io.cbnventures.ivrato.data.IvratoDevice;
import io.cbnventures.ivrato.data.PrintArea;
import java.util.Locale;

/**
 * Verified DYMO LetraTag Bluetooth and media profile.
 *
 * Discovery, GATT validation, identity display, and fixed print dimensions use
 * this single contract so Android does not infer capabilities from a name alone.
 *
 * @since 1.0.0
 */
public object DymoLetraTagProfile {
    /**
     * DymoLetraTagProfile - Adapter Identifier.
     *
     * This stable value associates discovered devices with the Android adapter.
     *
     * @since 1.0.0
     */
    public const val ADAPTER_IDENTIFIER: String = "ivrato.dymo.letratag";

    /**
     * DymoLetraTagProfile - Service Identifier.
     *
     * A connection is accepted only when this verified GATT service is present.
     *
     * @since 1.0.0
     */
    public const val SERVICE_IDENTIFIER: String = "BE3DD650-2B3D-42F1-99C1-F0F749DD0678";

    /**
     * DymoLetraTagProfile - Request Characteristic Identifier.
     *
     * This characteristic receives acknowledged LetraTag print requests.
     *
     * @since 1.0.0
     */
    public const val REQUEST_CHARACTERISTIC_IDENTIFIER: String =
        "BE3DD651-2B3D-42F1-99C1-F0F749DD0678";

    /**
     * DymoLetraTagProfile - Reply Characteristic Identifier.
     *
     * This characteristic reports printer readiness and print results.
     *
     * @since 1.0.0
     */
    public const val REPLY_CHARACTERISTIC_IDENTIFIER: String =
        "BE3DD652-2B3D-42F1-99C1-F0F749DD0678";

    /**
     * DymoLetraTagProfile - Advertised Name Prefix.
     *
     * Verified firmware places a compact hexadecimal address after this prefix.
     *
     * @since 1.0.0
     */
    public const val ADVERTISED_NAME_PREFIX: String = "Letratag ";

    /**
     * DymoLetraTagProfile - Display Name.
     *
     * The generic product family avoids claiming a model from its name alone.
     *
     * @since 1.0.0
     */
    public const val DISPLAY_NAME: String = "DYMO LetraTag";

    /**
     * DymoLetraTagProfile - Matches Advertisement.
     *
     * Broad scans can recognize either the known name family or service UUID.
     * The later GATT check remains the source of truth before association.
     *
     * @param advertisedName - Local name included in the advertisement.
     * @param serviceIdentifiers - Service UUID strings included in the packet.
     * @return Whether the advertisement is a possible supported printer.
     *
     * @since 1.0.0
     */
    public fun matchesAdvertisement(
        advertisedName: String?,
        serviceIdentifiers: Set<String>,
    ): Boolean {
        val matchesName = advertisedName != null &&
            advertisedName.contains("Letratag", ignoreCase = true);
        val matchesService = serviceIdentifiers.any { serviceIdentifier ->
            serviceIdentifier.equals(SERVICE_IDENTIFIER, ignoreCase = true);
        };

        return matchesName || matchesService;
    }

    /**
     * DymoLetraTagProfile - MAC Address.
     *
     * Tested firmware embeds a 12 digit address in its local name. The value is
     * preferred for display when Android reports a private transport address.
     *
     * @param advertisedName - Local name included in the advertisement.
     * @return Colon-separated uppercase address when the name is valid.
     *
     * @since 1.0.0
     */
    public fun macAddress(advertisedName: String?): String? {
        if (advertisedName == null) {
            return null;
        }

        if (!advertisedName.startsWith(ADVERTISED_NAME_PREFIX, ignoreCase = true)) {
            return null;
        }

        val compactAddress = advertisedName
            .substring(ADVERTISED_NAME_PREFIX.length)
            .trim()
            .uppercase(Locale.US);
        val containsOnlyHexadecimalDigits = compactAddress.all { character ->
            character in '0'..'9' || character in 'A'..'F';
        };
        if (compactAddress.length != 12 || !containsOnlyHexadecimalDigits) {
            return null;
        }

        return compactAddress.chunked(2).joinToString(":");
    }

    /**
     * DymoLetraTagProfile - Device Identifier.
     *
     * The adapter namespace and normalized Bluetooth address form a stable key
     * for deduplication within the Android installation.
     *
     * @param bluetoothAddress - Address Android used for the BLE connection.
     * @return Stable adapter-owned device identifier.
     *
     * @since 1.0.0
     */
    public fun deviceIdentifier(bluetoothAddress: String): String {
        val normalizedAddress = bluetoothAddress
            .replace(":", "")
            .lowercase(Locale.US);

        return "$ADAPTER_IDENTIFIER.$normalizedAddress";
    }

    /**
     * DymoLetraTagProfile - Creates Device.
     *
     * The descriptor is created only after Android verifies the GATT service and
     * both required characteristics on the selected physical printer.
     *
     * @param advertisedName - Local name observed during discovery.
     * @param bluetoothAddress - Address Android used for the BLE connection.
     * @return Adapter-owned Ivrato device descriptor.
     *
     * @since 1.0.0
     */
    public fun createDevice(
        advertisedName: String?,
        bluetoothAddress: String,
    ): IvratoDevice {
        val advertisedMacAddress = macAddress(advertisedName);
        val identityFields = mutableListOf<DeviceIdentityField>();

        if (advertisedMacAddress != null) {
            identityFields += DeviceIdentityField(
                id = "bluetooth-mac-address",
                label = "MAC address",
                value = advertisedMacAddress,
            );
        } else {
            identityFields += DeviceIdentityField(
                id = "bluetooth-address",
                label = "Bluetooth address",
                value = bluetoothAddress.uppercase(Locale.US),
            );
        }

        if (advertisedName != null && advertisedName.isNotBlank()) {
            identityFields += DeviceIdentityField(
                id = "advertised-name",
                label = "Advertised name",
                value = advertisedName,
            );
        }

        return IvratoDevice(
            id = deviceIdentifier(bluetoothAddress),
            name = DISPLAY_NAME,
            adapterIdentifier = ADAPTER_IDENTIFIER,
            connection = "Bluetooth",
            capabilities = setOf(DeviceCapability.PRINTING),
            identityFields = identityFields,
            printAreas = listOf(
                PrintArea(
                    id = "dymo-letratag-calibrated-34mm",
                    name = "Calibrated 34 mm label",
                    widthMillimeters = 15.875,
                    heightMillimeters = 4.7625,
                    category = DesignCategory.LABEL,
                ),
            ),
        );
    }
}
