package io.cbnventures.ivrato.ui.devices

import android.content.pm.PackageManager;
import androidx.activity.compose.rememberLauncherForActivityResult;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.compose.foundation.layout.Arrangement;
import androidx.compose.foundation.layout.Box;
import androidx.compose.foundation.layout.Column;
import androidx.compose.foundation.layout.PaddingValues;
import androidx.compose.foundation.layout.Row;
import androidx.compose.foundation.layout.fillMaxSize;
import androidx.compose.foundation.layout.fillMaxWidth;
import androidx.compose.foundation.layout.padding;
import androidx.compose.foundation.layout.size;
import androidx.compose.foundation.layout.widthIn;
import androidx.compose.foundation.rememberScrollState;
import androidx.compose.foundation.shape.RoundedCornerShape;
import androidx.compose.foundation.verticalScroll;
import androidx.compose.material.icons.Icons;
import androidx.compose.material.icons.automirrored.outlined.BluetoothSearching;
import androidx.compose.material.icons.outlined.Add;
import androidx.compose.material.icons.outlined.BluetoothConnected;
import androidx.compose.material.icons.outlined.CheckCircle;
import androidx.compose.material.icons.outlined.Print;
import androidx.compose.material.icons.outlined.Scanner;
import androidx.compose.material3.Button;
import androidx.compose.material3.CircularProgressIndicator;
import androidx.compose.material3.ElevatedCard;
import androidx.compose.material3.ExperimentalMaterial3Api;
import androidx.compose.material3.HorizontalDivider;
import androidx.compose.material3.Icon;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.ModalBottomSheet;
import androidx.compose.material3.OutlinedButton;
import androidx.compose.material3.Surface;
import androidx.compose.material3.Text;
import androidx.compose.runtime.Composable;
import androidx.compose.runtime.getValue;
import androidx.compose.runtime.mutableStateOf;
import androidx.compose.runtime.saveable.rememberSaveable;
import androidx.compose.runtime.setValue;
import androidx.compose.ui.Alignment;
import androidx.compose.ui.Modifier;
import androidx.compose.ui.graphics.vector.ImageVector;
import androidx.compose.ui.platform.LocalContext;
import androidx.compose.ui.res.stringResource;
import androidx.compose.ui.text.font.FontWeight;
import androidx.compose.ui.unit.dp;
import androidx.core.content.ContextCompat;
import androidx.lifecycle.compose.collectAsStateWithLifecycle;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.DemoDeviceKind;
import io.cbnventures.ivrato.data.DeviceCapability;
import io.cbnventures.ivrato.data.IvratoDevice;
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.device.bluetooth.AndroidBluetoothPermissions;
import io.cbnventures.ivrato.device.bluetooth.BluetoothDeviceDiscoveryState;
import io.cbnventures.ivrato.device.bluetooth.BluetoothDeviceManager;
import io.cbnventures.ivrato.device.bluetooth.NearbyBluetoothDevice;
import io.cbnventures.ivrato.ui.components.IvratoEmptyStateCard;
import io.cbnventures.ivrato.ui.components.IvratoScreenHeader;
import io.cbnventures.ivrato.ui.components.IvratoSectionLabel;
import io.cbnventures.ivrato.ui.components.deviceConnection;
import io.cbnventures.ivrato.ui.components.deviceName;
import io.cbnventures.ivrato.ui.components.identityFieldLabel;
import io.cbnventures.ivrato.ui.components.localizedString;

/**
 * State needed to render Android's Devices destination.
 *
 * @property devices - Devices the user has added to Ivrato.
 * @property bluetoothState - Current physical discovery and verification state.
 *
 * @since 1.0.0
 */
public data class DevicesScreenUiState(
    public val devices: List<IvratoDevice>,
    public val bluetoothState: BluetoothDeviceDiscoveryState,
);

/**
 * Android Devices destination connected to repository state.
 *
 * @param repository - Source of associated devices.
 * @param bluetoothManager - Android transport for supported DYMO devices.
 * @param contentPadding - Insets supplied by the app scaffold.
 *
 * @since 1.0.0
 */
@Composable
public fun DevicesScreen(
    repository: IvratoRepository,
    bluetoothManager: BluetoothDeviceManager,
    contentPadding: PaddingValues,
) {
    val devices by repository.devices.collectAsStateWithLifecycle();
    val bluetoothState by bluetoothManager.state.collectAsStateWithLifecycle();
    val context = LocalContext.current;
    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestMultiplePermissions(),
    ) { permissionResults ->
        if (permissionResults.values.all { permissionGranted -> permissionGranted; }) {
            bluetoothManager.startDiscovery();
        } else {
            bluetoothManager.reportPermissionDenied();
        }
    };
    val startBluetoothDiscovery = {
        val missingPermissions = AndroidBluetoothPermissions.requiredPermissions()
            .filter { permission ->
                ContextCompat.checkSelfPermission(context, permission) !=
                    PackageManager.PERMISSION_GRANTED;
            };

        if (missingPermissions.isEmpty()) {
            bluetoothManager.startDiscovery();
        } else {
            permissionLauncher.launch(missingPermissions.toTypedArray());
        }
    };

    DevicesScreen(
        state = DevicesScreenUiState(
            devices = devices,
            bluetoothState = bluetoothState,
        ),
        contentPadding = contentPadding,
        onStartBluetoothDiscovery = startBluetoothDiscovery,
        onConnectBluetoothDevice = bluetoothManager::connect,
        onStopBluetoothDiscovery = bluetoothManager::stopDiscovery,
        onAddDemoDevice = repository::addDemoDevice,
    );
}

/**
 * Stateless Devices content.
 *
 * @param state - Current associated devices.
 * @param contentPadding - Insets supplied by the app scaffold.
 * @param onStartBluetoothDiscovery - Starts permission-aware discovery.
 * @param onConnectBluetoothDevice - Verifies a selected physical device.
 * @param onStopBluetoothDiscovery - Stops discovery when pairing closes.
 * @param onAddDemoDevice - Adds a demonstration device.
 *
 * @since 1.0.0
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun DevicesScreen(
    state: DevicesScreenUiState,
    contentPadding: PaddingValues,
    onStartBluetoothDiscovery: () -> Unit,
    onConnectBluetoothDevice: (NearbyBluetoothDevice) -> Unit,
    onStopBluetoothDiscovery: () -> Unit,
    onAddDemoDevice: (DemoDeviceKind) -> Unit,
) {
    var isPairingPresented by rememberSaveable { mutableStateOf(false); };

    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier
                .widthIn(max = 920.dp)
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            IvratoScreenHeader(
                title = stringResource(R.string.destination_devices),
                description = stringResource(R.string.devices_description),
            );

            Button(onClick = { isPairingPresented = true; }) {
                Icon(imageVector = Icons.Outlined.Add, contentDescription = null);
                Text(
                    modifier = Modifier.padding(start = 8.dp),
                    text = stringResource(R.string.devices_pair_device),
                );
            }

            if (state.devices.isEmpty()) {
                IvratoEmptyStateCard(
                    icon = Icons.AutoMirrored.Outlined.BluetoothSearching,
                    title = stringResource(R.string.devices_add_first_title),
                    description = stringResource(R.string.devices_add_first_description),
                ) {
                    OutlinedButton(onClick = { isPairingPresented = true; }) {
                        Text(stringResource(R.string.devices_open_pairing));
                    }
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    IvratoSectionLabel(stringResource(R.string.devices_your_devices));

                    state.devices.forEach { device ->
                        DeviceCard(device = device);
                    }
                }
            }
        }
    }

    if (isPairingPresented) {
        PairDeviceSheet(
            devices = state.devices,
            bluetoothState = state.bluetoothState,
            onDismiss = {
                onStopBluetoothDiscovery();
                isPairingPresented = false;
            },
            onStartBluetoothDiscovery = onStartBluetoothDiscovery,
            onConnectBluetoothDevice = onConnectBluetoothDevice,
            onAddDemoDevice = onAddDemoDevice,
        );
    }
}

/**
 * Card for one associated device.
 *
 * @param device - Device to summarize.
 *
 * @since 1.0.0
 */
@Composable
private fun DeviceCard(device: IvratoDevice) {
    val icon = if (DeviceCapability.SCANNING in device.capabilities) {
        Icons.Outlined.Scanner;
    } else {
        Icons.Outlined.Print;
    };

    ElevatedCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(18.dp),
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Surface(
                color = MaterialTheme.colorScheme.primaryContainer,
                shape = RoundedCornerShape(16.dp),
            ) {
                Icon(
                    modifier = Modifier.padding(14.dp),
                    imageVector = icon,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onPrimaryContainer,
                );
            }

            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                Text(
                    text = deviceName(device),
                    fontWeight = FontWeight.SemiBold,
                    style = MaterialTheme.typography.titleMedium,
                );
                Text(
                    text = capabilityLabel(device),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodyMedium,
                );
                Text(
                    text = deviceConnection(device),
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.labelMedium,
                );
                device.identityFields.forEach { identityField ->
                    val identityFieldName = identityFieldLabel(identityField);

                    Text(
                        text = stringResource(R.string.identity_field_value, identityFieldName, identityField.value),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        style = MaterialTheme.typography.bodySmall,
                    );
                }
            }

            if (device.isSimulated) {
                Surface(
                    color = MaterialTheme.colorScheme.secondaryContainer,
                    shape = RoundedCornerShape(50),
                ) {
                    Text(
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                        text = stringResource(R.string.device_demo_badge),
                        color = MaterialTheme.colorScheme.onSecondaryContainer,
                        style = MaterialTheme.typography.labelMedium,
                    );
                }
            }
        }
    }
}

/**
 * Pairing panel that separates physical discovery from simulations.
 *
 * @param devices - Devices already added.
 * @param bluetoothState - Current physical discovery and verification state.
 * @param onDismiss - Closes the panel.
 * @param onStartBluetoothDiscovery - Starts nearby supported device discovery.
 * @param onConnectBluetoothDevice - Connects and verifies a selected device.
 * @param onAddDemoDevice - Adds a selected simulation.
 *
 * @since 1.0.0
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PairDeviceSheet(
    devices: List<IvratoDevice>,
    bluetoothState: BluetoothDeviceDiscoveryState,
    onDismiss: () -> Unit,
    onStartBluetoothDiscovery: () -> Unit,
    onConnectBluetoothDevice: (NearbyBluetoothDevice) -> Unit,
    onAddDemoDevice: (DemoDeviceKind) -> Unit,
) {
    ModalBottomSheet(onDismissRequest = onDismiss) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 24.dp)
                .padding(bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(stringResource(R.string.devices_pair_device), style = MaterialTheme.typography.headlineSmall);
            Text(
                text = stringResource(R.string.devices_pairing_description),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodyMedium,
            );

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                IvratoSectionLabel(stringResource(R.string.devices_nearby_bluetooth));
                Button(
                    onClick = onStartBluetoothDiscovery,
                    enabled = !bluetoothState.isScanning &&
                        bluetoothState.connectingAddress == null,
                ) {
                    if (bluetoothState.isScanning) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(18.dp),
                            color = MaterialTheme.colorScheme.onPrimary,
                            strokeWidth = 2.dp,
                        );
                        Text(
                            modifier = Modifier.padding(start = 8.dp),
                            text = stringResource(R.string.devices_searching),
                        );
                    } else {
                        Icon(
                            imageVector = Icons.AutoMirrored.Outlined.BluetoothSearching,
                            contentDescription = null,
                        );
                        Text(
                            modifier = Modifier.padding(start = 8.dp),
                            text = stringResource(R.string.devices_search_nearby),
                        );
                    }
                }
            }

            Text(
                text = stringResource(R.string.devices_bluetooth_hint),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodySmall,
            );

            if (bluetoothState.errorMessage != null) {
                PairingStatusCard(
                    icon = Icons.AutoMirrored.Outlined.BluetoothSearching,
                    message = localizedString(bluetoothState.errorMessage),
                    isError = true,
                );
            } else if (bluetoothState.statusMessage != null) {
                PairingStatusCard(
                    icon = if (bluetoothState.verifiedAddress == null) {
                        Icons.AutoMirrored.Outlined.BluetoothSearching;
                    } else {
                        Icons.Outlined.CheckCircle;
                    },
                    message = localizedString(bluetoothState.statusMessage),
                    isError = false,
                );
            }

            bluetoothState.nearbyDevices.forEach { nearbyDevice ->
                NearbyDeviceRow(
                    device = nearbyDevice,
                    isConnecting = bluetoothState.connectingAddress ==
                        nearbyDevice.bluetoothAddress,
                    isAdded = devices.any { device ->
                        device.id == nearbyDevice.deviceIdentifier;
                    },
                    onConnect = { onConnectBluetoothDevice(nearbyDevice); },
                );
            }

            HorizontalDivider();
            IvratoSectionLabel(stringResource(R.string.devices_try_demo));

            DemoDeviceRow(
                icon = Icons.Outlined.Print,
                name = stringResource(R.string.device_name_demo_printer),
                description = stringResource(R.string.devices_demo_printer_description),
                isAdded = devices.any { device -> device.id == "ivrato.simulated.printer.one"; },
                onAdd = { onAddDemoDevice(DemoDeviceKind.PRINTER); },
            );
            DemoDeviceRow(
                icon = Icons.Outlined.Scanner,
                name = stringResource(R.string.device_name_demo_photo_scanner),
                description = stringResource(R.string.devices_demo_scanner_description),
                isAdded = devices.any { device -> device.id == "ivrato.simulated.scanner.one"; },
                onAdd = { onAddDemoDevice(DemoDeviceKind.PHOTO_SCANNER); },
            );
        }
    }
}

/**
 * Status message for Bluetooth discovery and profile verification.
 *
 * @param icon - Symbol describing the operation result.
 * @param message - User-facing status or failure text.
 * @param isError - Whether to use Material error colors.
 *
 * @since 1.0.0
 */
@Composable
private fun PairingStatusCard(
    icon: ImageVector,
    message: String,
    isError: Boolean,
) {
    val containerColor = if (isError) {
        MaterialTheme.colorScheme.errorContainer;
    } else {
        MaterialTheme.colorScheme.surfaceContainer;
    };
    val contentColor = if (isError) {
        MaterialTheme.colorScheme.onErrorContainer;
    } else {
        MaterialTheme.colorScheme.onSurfaceVariant;
    };

    Surface(
        modifier = Modifier.fillMaxWidth(),
        color = containerColor,
        contentColor = contentColor,
        shape = RoundedCornerShape(18.dp),
    ) {
        Row(
            modifier = Modifier.padding(18.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(
                modifier = Modifier.size(26.dp),
                imageVector = icon,
                contentDescription = null,
            );
            Text(
                modifier = Modifier.weight(1f),
                text = message,
                style = MaterialTheme.typography.bodyMedium,
            );
        }
    }
}

/**
 * Selectable physical Bluetooth device discovered near Android.
 *
 * @param device - Candidate advertisement and signal information.
 * @param isConnecting - Whether GATT verification is in progress.
 * @param isAdded - Whether the verified device is already associated.
 * @param onConnect - Starts connection and profile verification.
 *
 * @since 1.0.0
 */
@Composable
private fun NearbyDeviceRow(
    device: NearbyBluetoothDevice,
    isConnecting: Boolean,
    isAdded: Boolean,
    onConnect: () -> Unit,
) {
    val macAddressLabel = stringResource(R.string.identity_field_mac_address);

    ElevatedCard(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.padding(18.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Surface(
                color = MaterialTheme.colorScheme.primaryContainer,
                shape = RoundedCornerShape(14.dp),
            ) {
                Icon(
                    modifier = Modifier.padding(12.dp),
                    imageVector = Icons.Outlined.BluetoothConnected,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onPrimaryContainer,
                );
            }
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(3.dp),
            ) {
                Text(
                    text = device.displayName,
                    fontWeight = FontWeight.SemiBold,
                );
                Text(
                    text = stringResource(R.string.identity_field_value, macAddressLabel, device.displayAddress),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodySmall,
                );
                Text(
                    text = stringResource(R.string.devices_signal_strength, device.signalStrengthDecibels),
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodySmall,
                );
            }
            Button(
                onClick = onConnect,
                enabled = !isConnecting && !isAdded,
            ) {
                if (isConnecting) {
                    CircularProgressIndicator(
                        modifier = Modifier.size(18.dp),
                        color = MaterialTheme.colorScheme.onPrimary,
                        strokeWidth = 2.dp,
                    );
                } else {
                    val connectLabel = if (isAdded) R.string.devices_added else R.string.devices_connect;

                    Text(stringResource(connectLabel));
                }
            }
        }
    }
}

/**
 * Adds one simulation from the pairing panel.
 *
 * @param icon - Device type icon.
 * @param name - Demo name.
 * @param description - Demo purpose.
 * @param isAdded - Whether the demo is already present.
 * @param onAdd - Add action.
 *
 * @since 1.0.0
 */
@Composable
private fun DemoDeviceRow(
    icon: ImageVector,
    name: String,
    description: String,
    isAdded: Boolean,
    onAdd: () -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            modifier = Modifier.size(28.dp),
            imageVector = icon,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
        );
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            Text(name, fontWeight = FontWeight.SemiBold);
            Text(
                text = description,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodySmall,
            );
        }
        OutlinedButton(onClick = onAdd, enabled = !isAdded) {
            val addLabel = if (isAdded) R.string.devices_added else R.string.devices_add;

            Text(stringResource(addLabel));
        }
    }
}

/**
 * Formats the operations a device exposes.
 *
 * @param device - Device to describe.
 * @return User-facing capability text.
 *
 * @since 1.0.0
 */
@Composable
private fun capabilityLabel(device: IvratoDevice): String {
    val printLabel = stringResource(R.string.capability_print);
    val scanLabel = stringResource(R.string.capability_scan);
    val labels = buildList {
        if (DeviceCapability.PRINTING in device.capabilities) add(printLabel);
        if (DeviceCapability.SCANNING in device.capabilities) add(scanLabel);
    };

    return labels.joinToString(" · ");
}

