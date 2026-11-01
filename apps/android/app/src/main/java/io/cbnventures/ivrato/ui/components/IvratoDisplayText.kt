package io.cbnventures.ivrato.ui.components

import androidx.compose.runtime.Composable;
import androidx.compose.ui.res.stringResource;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.DeviceIdentityField;
import io.cbnventures.ivrato.data.IvratoDevice;
import io.cbnventures.ivrato.data.LocalizedText;
import io.cbnventures.ivrato.data.PrintArea;

/**
 * Localized String.
 *
 * Resolves text that managers and repositories hand to the interface, so their
 * messages follow the reader's language like the rest of the Compose copy.
 *
 * @param text - Text.
 *
 * @return String
 *
 * @since 1.0.0
 */
@Composable
public fun localizedString(text: LocalizedText): String {
    val textArguments = text.arguments.toTypedArray();

    return stringResource(text.resource, *textArguments);
}

/**
 * Device Name.
 *
 * Translates the names of Ivrato's own demonstration devices, while physical
 * devices keep the product name their adapter stored.
 *
 * @param device - Device.
 *
 * @return String
 *
 * @since 1.0.0
 */
@Composable
public fun deviceName(device: IvratoDevice): String {
    val nameResource = when (device.id) {
        "ivrato.simulated.printer.one" -> {
            R.string.device_name_demo_printer;
        }

        "ivrato.simulated.scanner.one" -> {
            R.string.device_name_demo_photo_scanner;
        }

        else -> {
            null;
        }
    };

    if (nameResource == null) {
        return device.name;
    }

    return stringResource(nameResource);
}

/**
 * Device Connection.
 *
 * Translates the connection shown for simulations, while physical devices keep
 * the transport name their adapter reported, such as Bluetooth.
 *
 * @param device - Device.
 *
 * @return String
 *
 * @since 1.0.0
 */
@Composable
public fun deviceConnection(device: IvratoDevice): String {
    if (device.isSimulated) {
        return stringResource(R.string.device_connection_simulation);
    }

    return device.connection;
}

/**
 * Identity Field Label.
 *
 * Translates the identity labels adapters store by their stable field ID, and
 * falls back to the stored label for fields without a translation.
 *
 * @param identityField - Identity field.
 *
 * @return String
 *
 * @since 1.0.0
 */
@Composable
public fun identityFieldLabel(identityField: DeviceIdentityField): String {
    val labelResource = when (identityField.id) {
        "advertised-name" -> {
            R.string.identity_field_advertised_name;
        }

        "bluetooth-address" -> {
            R.string.identity_field_bluetooth_address;
        }

        "bluetooth-mac-address" -> {
            R.string.identity_field_mac_address;
        }

        else -> {
            null;
        }
    };

    if (labelResource == null) {
        return identityField.label;
    }

    return stringResource(labelResource);
}

/**
 * Print Area Name.
 *
 * Translates the media names adapters store by their stable print area ID, and
 * falls back to the stored name for print areas without a translation.
 *
 * @param printArea - Print area.
 *
 * @return String
 *
 * @since 1.0.0
 */
@Composable
public fun printAreaName(printArea: PrintArea): String {
    val nameResource = when (printArea.id) {
        "demo-label" -> {
            R.string.print_area_demo_label;
        }

        "demo-photo" -> {
            R.string.print_area_demo_photo;
        }

        "dymo-letratag-calibrated-34mm" -> {
            R.string.print_area_letratag_calibrated;
        }

        else -> {
            null;
        }
    };

    if (nameResource == null) {
        return printArea.name;
    }

    return stringResource(nameResource);
}
