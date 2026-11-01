package io.cbnventures.ivrato.ui.shell

import androidx.annotation.StringRes;
import androidx.compose.foundation.layout.Box;
import androidx.compose.foundation.layout.BoxWithConstraints;
import androidx.compose.foundation.layout.Row;
import androidx.compose.foundation.layout.fillMaxHeight;
import androidx.compose.foundation.layout.fillMaxSize;
import androidx.compose.foundation.layout.fillMaxWidth;
import androidx.compose.material.icons.Icons;
import androidx.compose.material.icons.filled.Devices;
import androidx.compose.material.icons.filled.Edit;
import androidx.compose.material.icons.filled.PhotoLibrary;
import androidx.compose.material3.ExperimentalMaterial3Api;
import androidx.compose.material3.Icon;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.NavigationBar;
import androidx.compose.material3.NavigationBarItem;
import androidx.compose.material3.NavigationRail;
import androidx.compose.material3.NavigationRailItem;
import androidx.compose.material3.Scaffold;
import androidx.compose.material3.Text;
import androidx.compose.material3.TopAppBar;
import androidx.compose.material3.TopAppBarDefaults;
import androidx.compose.material3.VerticalDivider;
import androidx.compose.runtime.Composable;
import androidx.compose.runtime.DisposableEffect;
import androidx.compose.runtime.getValue;
import androidx.compose.runtime.mutableStateOf;
import androidx.compose.runtime.remember;
import androidx.compose.runtime.saveable.rememberSaveable;
import androidx.compose.runtime.setValue;
import androidx.compose.ui.Modifier;
import androidx.compose.ui.graphics.vector.ImageVector;
import androidx.compose.ui.platform.LocalContext;
import androidx.compose.ui.res.stringResource;
import androidx.compose.ui.unit.dp;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.device.bluetooth.BluetoothDeviceManager;
import io.cbnventures.ivrato.device.dymo.DymoLetraTagBluetoothManager;
import io.cbnventures.ivrato.ui.create.CreateScreen;
import io.cbnventures.ivrato.ui.devices.DevicesScreen;
import io.cbnventures.ivrato.ui.library.LibraryScreen;

/** Width at which Ivrato moves navigation from the bottom to a side rail. @since 1.0.0 */
private val NavigationRailBreakpoint = 840.dp;

/**
 * Ivrato's top-level Android destination.
 *
 * @property label - Navigation label resource.
 * @property icon - Material icon shown in adaptive navigation.
 *
 * @since 1.0.0
 */
private enum class IvratoDestination(
    @param:StringRes public val label: Int,
    public val icon: ImageVector,
) {
    /** Design entry point. @since 1.0.0 */
    CREATE(R.string.destination_create, Icons.Filled.Edit),

    /** Device association and status. @since 1.0.0 */
    DEVICES(R.string.destination_devices, Icons.Filled.Devices),

    /** Completed print and scan gallery. @since 1.0.0 */
    LIBRARY(R.string.destination_library, Icons.Filled.PhotoLibrary),
}

/**
 * Adaptive Material 3 shell for Ivrato on Android.
 *
 * Phones use a bottom navigation bar while tablets and wide windows use a
 * navigation rail. The content remains Android-specific while sharing Ivrato's
 * Create, Devices, and Library information architecture.
 *
 * @param modifier - Compose modifier.
 * @param repository - App state boundary for devices, designs, and jobs.
 *
 * @since 1.0.0
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
public fun IvratoShell(
    repository: IvratoRepository,
    modifier: Modifier = Modifier,
) {
    var destination by rememberSaveable { mutableStateOf(IvratoDestination.CREATE); };
    val applicationContext = LocalContext.current.applicationContext;
    val bluetoothManager = remember(applicationContext, repository) {
        DymoLetraTagBluetoothManager(
            context = applicationContext,
            onDeviceVerified = repository::addDevice,
        );
    };

    DisposableEffect(bluetoothManager) {
        onDispose {
            bluetoothManager.close();
        };
    }

    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val usesNavigationRail = maxWidth >= NavigationRailBreakpoint;

        if (usesNavigationRail) {
            Row(modifier = Modifier.fillMaxSize()) {
                IvratoNavigationRail(
                    destination = destination,
                    onDestinationSelected = { selectedDestination -> destination = selectedDestination; },
                );
                VerticalDivider(modifier = Modifier.fillMaxHeight());
                IvratoDestinationScaffold(
                    modifier = Modifier.weight(1f),
                    destination = destination,
                    repository = repository,
                    bluetoothManager = bluetoothManager,
                    onDestinationSelected = { selectedDestination -> destination = selectedDestination; },
                );
            }
        } else {
            IvratoDestinationScaffold(
                destination = destination,
                repository = repository,
                bluetoothManager = bluetoothManager,
                onDestinationSelected = { selectedDestination -> destination = selectedDestination; },
                bottomBar = {
                    IvratoNavigationBar(
                        destination = destination,
                        onDestinationSelected = { selectedDestination -> destination = selectedDestination; },
                    );
                },
            );
        }
    }
}

/**
 * Scaffold shared by compact and expanded navigation arrangements.
 *
 * @param destination - Current top-level destination.
 * @param repository - State boundary shared by all destinations.
 * @param bluetoothManager - Physical Android Bluetooth device coordinator.
 * @param onDestinationSelected - Handles cross-destination actions.
 * @param modifier - Compose modifier.
 * @param bottomBar - Optional compact navigation bar.
 *
 * @since 1.0.0
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun IvratoDestinationScaffold(
    destination: IvratoDestination,
    repository: IvratoRepository,
    bluetoothManager: BluetoothDeviceManager,
    onDestinationSelected: (IvratoDestination) -> Unit,
    modifier: Modifier = Modifier,
    bottomBar: @Composable () -> Unit = {},
) {
    Scaffold(
        modifier = modifier.fillMaxSize(),
        containerColor = MaterialTheme.colorScheme.surfaceContainerLowest,
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.app_name)); },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.surfaceContainerLowest,
                ),
            );
        },
        bottomBar = bottomBar,
    ) { contentPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .fillMaxWidth(),
        ) {
            when (destination) {
                IvratoDestination.CREATE -> CreateScreen(
                    repository = repository,
                    contentPadding = contentPadding,
                    onOpenDevices = { onDestinationSelected(IvratoDestination.DEVICES); },
                );

                IvratoDestination.DEVICES -> DevicesScreen(
                    repository = repository,
                    bluetoothManager = bluetoothManager,
                    contentPadding = contentPadding,
                );

                IvratoDestination.LIBRARY -> LibraryScreen(
                    repository = repository,
                    contentPadding = contentPadding,
                );
            }
        }
    }
}

/**
 * Compact bottom navigation.
 *
 * @param destination - Current destination.
 * @param onDestinationSelected - Destination selection callback.
 *
 * @since 1.0.0
 */
@Composable
private fun IvratoNavigationBar(
    destination: IvratoDestination,
    onDestinationSelected: (IvratoDestination) -> Unit,
) {
    NavigationBar {
        IvratoDestination.entries.forEach { item ->
            val selected = item == destination;

            NavigationBarItem(
                selected = selected,
                onClick = { onDestinationSelected(item); },
                icon = {
                    Icon(
                        imageVector = item.icon,
                        contentDescription = null,
                    );
                },
                label = { Text(stringResource(item.label)); },
            );
        }
    }
}

/**
 * Expanded side navigation.
 *
 * @param destination - Current destination.
 * @param onDestinationSelected - Destination selection callback.
 *
 * @since 1.0.0
 */
@Composable
private fun IvratoNavigationRail(
    destination: IvratoDestination,
    onDestinationSelected: (IvratoDestination) -> Unit,
) {
    NavigationRail(modifier = Modifier.fillMaxHeight()) {
        IvratoDestination.entries.forEach { item ->
            val selected = item == destination;

            NavigationRailItem(
                selected = selected,
                onClick = { onDestinationSelected(item); },
                icon = {
                    Icon(
                        imageVector = item.icon,
                        contentDescription = null,
                    );
                },
                label = { Text(stringResource(item.label)); },
            );
        }
    }
}

