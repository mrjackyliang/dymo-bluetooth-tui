package io.cbnventures.ivrato.device.bluetooth

import android.Manifest;
import android.os.Build;
import io.cbnventures.ivrato.data.LocalizedText;
import kotlinx.coroutines.flow.StateFlow;

/**
 * A possible supported device observed during an Android BLE scan.
 *
 * Adapter-owned identity and display values let the pairing UI remain shared
 * across future Bluetooth printer and scanner implementations.
 *
 * @property adapterIdentifier - Adapter that recognized the advertisement.
 * @property deviceIdentifier - Stable repository identifier for association.
 * @property displayName - Product family name supplied by the adapter.
 * @property advertisedName - Local name reported by the advertisement.
 * @property bluetoothAddress - Address Android uses to connect to the device.
 * @property displayAddress - Firmware or transport address shown to the user.
 * @property signalStrengthDecibels - Last received signal strength in dBm.
 *
 * @since 1.0.0
 */
public data class NearbyBluetoothDevice(
    public val adapterIdentifier: String,
    public val deviceIdentifier: String,
    public val displayName: String,
    public val advertisedName: String?,
    public val bluetoothAddress: String,
    public val displayAddress: String,
    public val signalStrengthDecibels: Int,
);

/**
 * Observable state for Bluetooth discovery and profile verification.
 *
 * The pairing UI renders this state without owning Android Bluetooth objects or
 * knowing which adapter recognized each candidate.
 *
 * @property isScanning - Whether a broad BLE scan is active.
 * @property nearbyDevices - Supported candidates found in the current scan.
 * @property connectingAddress - Address currently undergoing profile verification.
 * @property verifiedAddress - Most recently verified device address.
 * @property statusMessage - Informational result for the current operation, resolved by Compose.
 * @property errorMessage - Actionable Bluetooth or connection failure, resolved by Compose.
 *
 * @since 1.0.0
 */
public data class BluetoothDeviceDiscoveryState(
    public val isScanning: Boolean = false,
    public val nearbyDevices: List<NearbyBluetoothDevice> = emptyList(),
    public val connectingAddress: String? = null,
    public val verifiedAddress: String? = null,
    public val statusMessage: LocalizedText? = null,
    public val errorMessage: LocalizedText? = null,
);

/**
 * Shared Bluetooth discovery boundary used by Android's Devices screen.
 *
 * Adapter implementations own advertisement matching and profile validation,
 * while this interface keeps permission and presentation flows reusable.
 *
 * @since 1.0.0
 */
public interface BluetoothDeviceManager {
    /**
     * BluetoothDeviceManager - State.
     *
     * Compose observes this flow to render Bluetooth operations.
     *
     * @since 1.0.0
     */
    public val state: StateFlow<BluetoothDeviceDiscoveryState>;

    /**
     * BluetoothDeviceManager - Starts Discovery.
     *
     * Implementations clear stale results and begin a bounded BLE scan.
     *
     * @since 1.0.0
     */
    public fun startDiscovery();

    /**
     * BluetoothDeviceManager - Stops Discovery.
     *
     * Implementations release the scanner while retaining selectable results.
     *
     * @since 1.0.0
     */
    public fun stopDiscovery();

    /**
     * BluetoothDeviceManager - Connects Device.
     *
     * The owning adapter validates its profile before association.
     *
     * @param device - Supported candidate selected by the user.
     *
     * @since 1.0.0
     */
    public fun connect(device: NearbyBluetoothDevice);

    /**
     * BluetoothDeviceManager - Reports Permission Denied.
     *
     * Implementations publish an actionable state after a declined prompt.
     *
     * @since 1.0.0
     */
    public fun reportPermissionDenied();

    /**
     * BluetoothDeviceManager - Closes Manager.
     *
     * Implementations release active scans, callbacks, and connections.
     *
     * @since 1.0.0
     */
    public fun close();
}

/**
 * Android Bluetooth permission contract shared by adapter implementations.
 *
 * Keeping the SDK split outside individual profiles prevents each new adapter
 * from recreating the same runtime permission rules.
 *
 * @since 1.0.0
 */
public object AndroidBluetoothPermissions {
    /**
     * AndroidBluetoothPermissions - Required Permissions.
     *
     * Android 12 introduced dedicated scan and connect permissions. Earlier
     * supported versions require fine location for BLE discovery.
     *
     * @return Runtime permissions needed on the current Android version.
     *
     * @since 1.0.0
     */
    public fun requiredPermissions(): Array<String> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
            );
        }

        return arrayOf(Manifest.permission.ACCESS_FINE_LOCATION);
    }
}
