package io.cbnventures.ivrato.device.dymo

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanResult;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Handler;
import android.os.Looper;
import androidx.core.content.ContextCompat;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.IvratoDevice;
import io.cbnventures.ivrato.data.LocalizedText;
import io.cbnventures.ivrato.device.bluetooth.AndroidBluetoothPermissions;
import io.cbnventures.ivrato.device.bluetooth.BluetoothDeviceDiscoveryState;
import io.cbnventures.ivrato.device.bluetooth.BluetoothDeviceManager;
import io.cbnventures.ivrato.device.bluetooth.NearbyBluetoothDevice;
import java.util.Locale;
import java.util.UUID;
import kotlinx.coroutines.flow.MutableStateFlow;
import kotlinx.coroutines.flow.StateFlow;
import kotlinx.coroutines.flow.asStateFlow;

/**
 * Android BLE discovery and verification for the DYMO LetraTag profile.
 *
 * It scans broadly, filters likely advertisements, then accepts a device only
 * after its service and both protocol characteristics are present.
 *
 * @property context - Application context used by Android Bluetooth services.
 * @property onDeviceVerified - Receives a descriptor after profile validation.
 *
 * @since 1.0.0
 */
public class DymoLetraTagBluetoothManager(
    private val context: Context,
    private val onDeviceVerified: (IvratoDevice) -> Unit,
) : BluetoothDeviceManager {
    /** Main-thread scheduler for scan timeouts and callback state delivery. @since 1.0.0 */
    private val handler = Handler(Looper.getMainLooper());

    /** Mutable operation state observed by Compose. @since 1.0.0 */
    private val mutableState = MutableStateFlow(BluetoothDeviceDiscoveryState());

    /** Scanner used by the active discovery operation. @since 1.0.0 */
    private var bluetoothScanner: BluetoothLeScanner? = null;

    /** GATT connection currently validating one candidate. @since 1.0.0 */
    private var activeGatt: BluetoothGatt? = null;

    /** Candidate associated with the active GATT connection. @since 1.0.0 */
    private var activeCandidate: NearbyBluetoothDevice? = null;

    /**
     * DymoLetraTagBluetoothManager - Discovery Timeout.
     *
     * A bounded scan limits battery use and leaves found devices available for
     * explicit user selection.
     *
     * @since 1.0.0
     */
    private val discoveryTimeout = Runnable {
        finishDiscovery();
    };

    /**
     * DymoLetraTagBluetoothManager - Connection Timeout.
     *
     * A stalled GATT operation returns control to the pairing sheet instead of
     * leaving its progress indicator active indefinitely.
     *
     * @since 1.0.0
     */
    private val connectionTimeout = Runnable {
        val gatt = activeGatt;
        if (gatt != null) {
            failConnection(gatt, LocalizedText(R.string.bluetooth_connection_timed_out));
        }
    };

    /**
     * DymoLetraTagBluetoothManager - Scan Callback.
     *
     * Android delivers advertisements and scanner failures through this bridge.
     *
     * @since 1.0.0
     */
    private val scanCallback = object : ScanCallback() {
        /**
         * DymoLetraTagBluetoothManager - On Scan Result.
         *
         * Each advertisement is filtered through the adapter profile before it
         * can appear in the pairing sheet.
         *
         * @param callbackType - Android scan callback classification.
         * @param result - Advertisement and signal metadata.
         *
         * @since 1.0.0
         */
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            recordDiscovery(result);
        }

        /**
         * DymoLetraTagBluetoothManager - On Scan Failed.
         *
         * Scanner errors stop discovery and remain visible for a retry.
         *
         * @param errorCode - Android Bluetooth scanner failure code.
         *
         * @since 1.0.0
         */
        override fun onScanFailed(errorCode: Int) {
            handler.post {
                bluetoothScanner = null;
                handler.removeCallbacks(discoveryTimeout);
                mutableState.value = mutableState.value.copy(
                    isScanning = false,
                    statusMessage = null,
                    errorMessage = LocalizedText(R.string.bluetooth_search_failed, listOf(errorCode)),
                );
            };
        }
    };

    /**
     * DymoLetraTagBluetoothManager - GATT Callback.
     *
     * Connection and service discovery events verify the physical device before
     * the repository receives it.
     *
     * @since 1.0.0
     */
    private val gattCallback = object : BluetoothGattCallback() {
        /**
         * DymoLetraTagBluetoothManager - On Connection State Change.
         *
         * A connected transport immediately begins service discovery. Any other
         * terminal state becomes a visible pairing error.
         *
         * @param gatt - Candidate GATT connection.
         * @param status - Android GATT result code.
         * @param newState - New Bluetooth profile connection state.
         *
         * @since 1.0.0
         */
        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS && newState == BluetoothProfile.STATE_CONNECTED) {
                val discoveryStarted = gatt.discoverServices();
                if (!discoveryStarted) {
                    failConnection(gatt, LocalizedText(R.string.bluetooth_service_discovery_failed));
                }

                return;
            }

            if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_disconnected_before_verification));
                return;
            }

            if (status != BluetoothGatt.GATT_SUCCESS) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_connection_failed, listOf(status)));
            }
        }

        /**
         * DymoLetraTagBluetoothManager - On Services Discovered.
         *
         * Both verified protocol characteristics must exist with the operations
         * used by Ivrato before the device is associated.
         *
         * @param gatt - Connected candidate GATT client.
         * @param status - Android service discovery result code.
         *
         * @since 1.0.0
         */
        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            if (status != BluetoothGatt.GATT_SUCCESS) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_services_unreadable));
                return;
            }

            val serviceIdentifier = UUID.fromString(DymoLetraTagProfile.SERVICE_IDENTIFIER);
            val requestIdentifier = UUID.fromString(
                DymoLetraTagProfile.REQUEST_CHARACTERISTIC_IDENTIFIER,
            );
            val replyIdentifier = UUID.fromString(
                DymoLetraTagProfile.REPLY_CHARACTERISTIC_IDENTIFIER,
            );
            val service = gatt.getService(serviceIdentifier);
            if (service == null) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_letratag_service_missing));
                return;
            }

            val requestCharacteristic = service.getCharacteristic(requestIdentifier);
            val replyCharacteristic = service.getCharacteristic(replyIdentifier);
            if (requestCharacteristic == null || replyCharacteristic == null) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_letratag_characteristic_missing));
                return;
            }

            val requestCanWrite = requestCharacteristic.properties and
                BluetoothGattCharacteristic.PROPERTY_WRITE != 0;
            val replyCanNotify = replyCharacteristic.properties and
                BluetoothGattCharacteristic.PROPERTY_NOTIFY != 0;
            if (!requestCanWrite || !replyCanNotify) {
                failConnection(gatt, LocalizedText(R.string.bluetooth_letratag_characteristics_incompatible));
                return;
            }

            finishConnection(gatt);
        }
    };

    /**
     * DymoLetraTagBluetoothManager - State.
     *
     * Compose observes this read-only flow to render discovery and connection
     * progress without receiving mutable transport state.
     *
     * @since 1.0.0
     */
    public override val state: StateFlow<BluetoothDeviceDiscoveryState> = mutableState.asStateFlow();

    /**
     * DymoLetraTagBluetoothManager - Starts Discovery.
     *
     * A broad eight-second scan handles tested firmware that omits the custom
     * service UUID from some advertisements.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    public override fun startDiscovery() {
        stopDiscovery();

        if (!hasRequiredPermissions()) {
            reportPermissionDenied();
            return;
        }

        val manager = context.getSystemService(BluetoothManager::class.java);
        if (manager == null) {
            mutableState.value = BluetoothDeviceDiscoveryState(
                errorMessage = LocalizedText(R.string.bluetooth_unavailable),
            );
            return;
        }

        val adapter = manager.adapter;
        if (adapter == null) {
            mutableState.value = BluetoothDeviceDiscoveryState(
                errorMessage = LocalizedText(R.string.bluetooth_unavailable),
            );
            return;
        }

        if (!adapter.isEnabled) {
            mutableState.value = BluetoothDeviceDiscoveryState(
                errorMessage = LocalizedText(R.string.bluetooth_turned_off_search),
            );
            return;
        }

        val scanner = adapter.bluetoothLeScanner;
        if (scanner == null) {
            mutableState.value = BluetoothDeviceDiscoveryState(
                errorMessage = LocalizedText(R.string.bluetooth_low_energy_unavailable),
            );
            return;
        }

        bluetoothScanner = scanner;
        mutableState.value = BluetoothDeviceDiscoveryState(
            isScanning = true,
            statusMessage = LocalizedText(R.string.bluetooth_searching_devices),
        );
        scanner.startScan(scanCallback);
        handler.postDelayed(discoveryTimeout, DISCOVERY_DURATION_MILLISECONDS);
    }

    /**
     * DymoLetraTagBluetoothManager - Stops Discovery.
     *
     * The scanner is released while current results remain available for the
     * user to select.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    public override fun stopDiscovery() {
        handler.removeCallbacks(discoveryTimeout);
        val scanner = bluetoothScanner;
        bluetoothScanner = null;

        if (scanner != null && hasRequiredPermissions()) {
            scanner.stopScan(scanCallback);
        }

        if (mutableState.value.isScanning) {
            finishDiscoveryState();
        }
    }

    /**
     * DymoLetraTagBluetoothManager - Connects Device.
     *
     * The selected candidate is connected without system bonding, then its GATT
     * profile is verified before it is added to Ivrato.
     *
     * @param device - Nearby candidate selected by the user.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    public override fun connect(device: NearbyBluetoothDevice) {
        stopDiscovery();

        if (!hasRequiredPermissions()) {
            reportPermissionDenied();
            return;
        }

        if (device.adapterIdentifier != DymoLetraTagProfile.ADAPTER_IDENTIFIER) {
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                errorMessage = LocalizedText(R.string.bluetooth_other_adapter),
            );
            return;
        }

        closeActiveGatt();
        val manager = context.getSystemService(BluetoothManager::class.java);
        val adapter = if (manager == null) null else manager.adapter;
        if (adapter == null || !adapter.isEnabled) {
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                errorMessage = LocalizedText(R.string.bluetooth_turned_off_connect),
            );
            return;
        }

        val bluetoothDevice: BluetoothDevice;
        try {
            bluetoothDevice = adapter.getRemoteDevice(device.bluetoothAddress);
        } catch (error: IllegalArgumentException) {
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                errorMessage = LocalizedText(R.string.bluetooth_address_unrecognized),
            );
            return;
        }

        activeCandidate = device;
        mutableState.value = mutableState.value.copy(
            isScanning = false,
            connectingAddress = device.bluetoothAddress,
            verifiedAddress = null,
            statusMessage = LocalizedText(R.string.bluetooth_checking_profile),
            errorMessage = null,
        );
        activeGatt = bluetoothDevice.connectGatt(
            context,
            false,
            gattCallback,
            BluetoothDevice.TRANSPORT_LE,
        );

        if (activeGatt == null) {
            activeCandidate = null;
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                statusMessage = null,
                errorMessage = LocalizedText(R.string.bluetooth_connection_not_started),
            );
        } else {
            handler.postDelayed(connectionTimeout, CONNECTION_TIMEOUT_MILLISECONDS);
        }
    }

    /**
     * DymoLetraTagBluetoothManager - Reports Permission Denied.
     *
     * The pairing sheet calls this after Android's runtime permission prompt is
     * declined so the next action is clear.
     *
     * @since 1.0.0
     */
    public override fun reportPermissionDenied() {
        mutableState.value = mutableState.value.copy(
            isScanning = false,
            connectingAddress = null,
            statusMessage = null,
            errorMessage = LocalizedText(R.string.bluetooth_permission_required),
        );
    }

    /**
     * DymoLetraTagBluetoothManager - Closes Manager.
     *
     * App teardown releases scans, callbacks, and any unfinished GATT connection.
     *
     * @since 1.0.0
     */
    public override fun close() {
        stopDiscovery();
        closeActiveGatt();
    }

    /**
     * DymoLetraTagBluetoothManager - Records Discovery.
     *
     * Matching candidates are deduplicated by Android's current transport address
     * and sorted by signal strength for stable presentation.
     *
     * @param result - Android BLE scan result.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    private fun recordDiscovery(result: ScanResult) {
        val scanRecord = result.scanRecord;
        val scanRecordName = if (scanRecord == null) null else scanRecord.deviceName;
        val deviceName = if (scanRecordName == null) result.device.name else scanRecordName;
        val advertisedServices = if (scanRecord == null) null else scanRecord.serviceUuids;
        val serviceIdentifiers = if (advertisedServices == null) {
            emptySet();
        } else {
            advertisedServices.map { serviceIdentifier ->
                serviceIdentifier.uuid.toString();
            }.toSet();
        };

        if (!DymoLetraTagProfile.matchesAdvertisement(deviceName, serviceIdentifiers)) {
            return;
        }

        val bluetoothAddress = result.device.address.uppercase(Locale.US);
        val advertisedMacAddress = DymoLetraTagProfile.macAddress(deviceName);
        val displayAddress = advertisedMacAddress ?: bluetoothAddress;
        val discoveredDevice = NearbyBluetoothDevice(
            adapterIdentifier = DymoLetraTagProfile.ADAPTER_IDENTIFIER,
            deviceIdentifier = DymoLetraTagProfile.deviceIdentifier(bluetoothAddress),
            displayName = DymoLetraTagProfile.DISPLAY_NAME,
            advertisedName = deviceName,
            bluetoothAddress = bluetoothAddress,
            displayAddress = displayAddress,
            signalStrengthDecibels = result.rssi,
        );

        handler.post {
            val retainedDevices = mutableState.value.nearbyDevices.filter { nearbyDevice ->
                nearbyDevice.bluetoothAddress != bluetoothAddress;
            };
            mutableState.value = mutableState.value.copy(
                nearbyDevices = (retainedDevices + discoveredDevice)
                    .sortedByDescending { nearbyDevice -> nearbyDevice.signalStrengthDecibels; },
                statusMessage = LocalizedText(R.string.bluetooth_choose_device),
                errorMessage = null,
            );
        };
    }

    /**
     * DymoLetraTagBluetoothManager - Finishes Discovery.
     *
     * Timeout cleanup stops Android's scanner and summarizes whether any supported
     * advertisements were observed.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    private fun finishDiscovery() {
        val scanner = bluetoothScanner;
        bluetoothScanner = null;
        if (scanner != null && hasRequiredPermissions()) {
            scanner.stopScan(scanCallback);
        }

        finishDiscoveryState();
    }

    /**
     * DymoLetraTagBluetoothManager - Finishes Discovery State.
     *
     * Scan results remain selectable while the operation status moves to idle.
     *
     * @since 1.0.0
     */
    private fun finishDiscoveryState() {
        val message = if (mutableState.value.nearbyDevices.isEmpty()) {
            LocalizedText(R.string.bluetooth_no_devices_found);
        } else {
            LocalizedText(R.string.bluetooth_choose_device);
        };
        mutableState.value = mutableState.value.copy(
            isScanning = false,
            statusMessage = message,
        );
    }

    /**
     * DymoLetraTagBluetoothManager - Finishes Connection.
     *
     * A verified candidate becomes a repository device, then the temporary GATT
     * connection is released until a future print operation needs it.
     *
     * @param gatt - Successfully verified GATT connection.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    private fun finishConnection(gatt: BluetoothGatt) {
        val candidate = activeCandidate;
        if (candidate == null || activeGatt !== gatt) {
            gatt.close();
            return;
        }

        val device = DymoLetraTagProfile.createDevice(
            advertisedName = candidate.advertisedName,
            bluetoothAddress = candidate.bluetoothAddress,
        );
        activeGatt = null;
        activeCandidate = null;
        handler.removeCallbacks(connectionTimeout);
        gatt.close();

        handler.post {
            onDeviceVerified(device);
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                verifiedAddress = candidate.bluetoothAddress,
                statusMessage = LocalizedText(R.string.bluetooth_device_verified, listOf(device.name)),
                errorMessage = null,
            );
        };
    }

    /**
     * DymoLetraTagBluetoothManager - Fails Connection.
     *
     * A failed candidate is closed without entering the repository, preserving
     * the adapter contract as the association boundary.
     *
     * @param gatt - Candidate connection to close.
     * @param message - User-facing reason the verification failed, resolved by Compose.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    private fun failConnection(gatt: BluetoothGatt, message: LocalizedText) {
        if (activeGatt !== gatt) {
            gatt.close();
            return;
        }

        activeGatt = null;
        activeCandidate = null;
        handler.removeCallbacks(connectionTimeout);
        gatt.close();
        handler.post {
            mutableState.value = mutableState.value.copy(
                connectingAddress = null,
                statusMessage = null,
                errorMessage = message,
            );
        };
    }

    /**
     * DymoLetraTagBluetoothManager - Closes Active GATT.
     *
     * Starting another connection or leaving the app discards unfinished
     * transport state without associating the candidate.
     *
     * @since 1.0.0
     */
    @SuppressLint("MissingPermission")
    private fun closeActiveGatt() {
        val gatt = activeGatt;
        activeGatt = null;
        activeCandidate = null;
        handler.removeCallbacks(connectionTimeout);
        if (gatt != null) {
            gatt.close();
        }
    }

    /**
     * DymoLetraTagBluetoothManager - Has Required Permissions.
     *
     * Permission checks match Android's split Bluetooth model on Android 12 and
     * the location-backed scanner permission on earlier supported releases.
     *
     * @return Whether every runtime Bluetooth permission is granted.
     *
     * @since 1.0.0
     */
    private fun hasRequiredPermissions(): Boolean {
        return AndroidBluetoothPermissions.requiredPermissions().all { permission ->
            ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED;
        };
    }

    /**
     * DymoLetraTagBluetoothManager - Companion.
     *
     * Adapter timing remains private while shared Android permission rules live
     * at the generic Bluetooth boundary.
     *
     * @since 1.0.0
     */
    private companion object {
        /**
         * DymoLetraTagBluetoothManager - Discovery Duration Milliseconds.
         *
         * Eight seconds balances nearby device visibility with radio use.
         *
         * @since 1.0.0
         */
        private const val DISCOVERY_DURATION_MILLISECONDS: Long = 8_000L;

        /**
         * DymoLetraTagBluetoothManager - Connection Timeout Milliseconds.
         *
         * Fifteen seconds covers normal GATT connection and service discovery.
         *
         * @since 1.0.0
         */
        private const val CONNECTION_TIMEOUT_MILLISECONDS: Long = 15_000L;
    }
}
