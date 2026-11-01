package io.cbnventures.ivrato.ui.create

import androidx.compose.foundation.background;
import androidx.compose.foundation.border;
import androidx.compose.foundation.layout.Arrangement;
import androidx.compose.foundation.layout.Box;
import androidx.compose.foundation.layout.Column;
import androidx.compose.foundation.layout.PaddingValues;
import androidx.compose.foundation.layout.Row;
import androidx.compose.foundation.layout.aspectRatio;
import androidx.compose.foundation.layout.fillMaxSize;
import androidx.compose.foundation.layout.fillMaxWidth;
import androidx.compose.foundation.layout.heightIn;
import androidx.compose.foundation.layout.padding;
import androidx.compose.foundation.layout.size;
import androidx.compose.foundation.layout.widthIn;
import androidx.compose.foundation.rememberScrollState;
import androidx.compose.foundation.shape.RoundedCornerShape;
import androidx.compose.foundation.verticalScroll;
import androidx.compose.material.icons.Icons;
import androidx.compose.material.icons.outlined.EditNote;
import androidx.compose.material.icons.outlined.Print;
import androidx.compose.material3.Button;
import androidx.compose.material3.ElevatedCard;
import androidx.compose.material3.Icon;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.Surface;
import androidx.compose.material3.Text;
import androidx.compose.runtime.Composable;
import androidx.compose.runtime.getValue;
import androidx.compose.ui.Alignment;
import androidx.compose.ui.Modifier;
import androidx.compose.ui.draw.clip;
import androidx.compose.ui.res.stringResource;
import androidx.compose.ui.text.font.FontWeight;
import androidx.compose.ui.unit.dp;
import androidx.lifecycle.compose.collectAsStateWithLifecycle;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.DeviceCapability;
import io.cbnventures.ivrato.data.IvratoDevice;
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.data.PrintArea;
import io.cbnventures.ivrato.data.SavedDesign;
import io.cbnventures.ivrato.ui.components.IvratoEmptyStateCard;
import io.cbnventures.ivrato.ui.components.IvratoScreenHeader;
import io.cbnventures.ivrato.ui.components.IvratoSectionLabel;
import io.cbnventures.ivrato.ui.components.deviceConnection;
import io.cbnventures.ivrato.ui.components.deviceName;
import io.cbnventures.ivrato.ui.components.printAreaName;
import java.text.DecimalFormat;

/**
 * State needed to render Android's Create destination.
 *
 * @property printers - Paired devices with declared print areas.
 * @property designs - Saved device-bound designs.
 *
 * @since 1.0.0
 */
public data class CreateScreenUiState(
    public val printers: List<IvratoDevice>,
    public val designs: List<SavedDesign>,
);

/**
 * Android Create destination connected to repository state.
 *
 * @param repository - Source of paired printers and saved designs.
 * @param contentPadding - Insets supplied by the app scaffold.
 * @param onOpenDevices - Opens Devices when no printer is ready.
 *
 * @since 1.0.0
 */
@Composable
public fun CreateScreen(
    repository: IvratoRepository,
    contentPadding: PaddingValues,
    onOpenDevices: () -> Unit,
) {
    val devices by repository.devices.collectAsStateWithLifecycle();
    val designs by repository.designs.collectAsStateWithLifecycle();
    val state = CreateScreenUiState(
        printers = devices.filter { device ->
            DeviceCapability.PRINTING in device.capabilities && device.printAreas.isNotEmpty();
        },
        designs = designs,
    );

    CreateScreen(
        state = state,
        contentPadding = contentPadding,
        onOpenDevices = onOpenDevices,
    );
}

/**
 * Stateless Create content.
 *
 * @param state - Current printers and designs.
 * @param contentPadding - Insets supplied by the app scaffold.
 * @param onOpenDevices - Opens Devices.
 *
 * @since 1.0.0
 */
@Composable
internal fun CreateScreen(
    state: CreateScreenUiState,
    contentPadding: PaddingValues,
    onOpenDevices: () -> Unit,
) {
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
            verticalArrangement = Arrangement.spacedBy(28.dp),
        ) {
            IvratoScreenHeader(
                title = stringResource(R.string.destination_create),
                description = stringResource(R.string.create_description),
            );

            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                IvratoSectionLabel(stringResource(R.string.create_start_design));

                if (state.printers.isEmpty()) {
                    IvratoEmptyStateCard(
                        icon = Icons.Outlined.Print,
                        title = stringResource(R.string.create_no_printer_title),
                        description = stringResource(R.string.create_no_printer_description),
                    ) {
                        Button(onClick = onOpenDevices) {
                            Text(stringResource(R.string.create_open_devices));
                        }
                    }
                } else {
                    state.printers.forEach { printer ->
                        PrinterSection(printer = printer);
                    }
                }
            }

            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    IvratoSectionLabel(stringResource(R.string.create_saved_designs));
                    Text(
                        text = state.designs.size.toString(),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        style = MaterialTheme.typography.labelMedium,
                    );
                }

                if (state.designs.isEmpty()) {
                    IvratoEmptyStateCard(
                        icon = Icons.Outlined.EditNote,
                        title = stringResource(R.string.create_no_saved_designs_title),
                        description = stringResource(R.string.create_no_saved_designs_description),
                    );
                } else {
                    state.designs.forEach { design ->
                        val designDeviceName = design.deviceName ?: stringResource(R.string.create_printer_unavailable);

                        ElevatedCard(modifier = Modifier.fillMaxWidth()) {
                            Column(
                                modifier = Modifier.padding(18.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp),
                            ) {
                                Text(design.title, style = MaterialTheme.typography.titleMedium);
                                Text(
                                    text = designDeviceName + " · " + formatDimensions(design.printArea),
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    style = MaterialTheme.typography.bodyMedium,
                                );
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * Lists the fixed print areas reported by one printer.
 *
 * @param printer - Printer that owns the print areas.
 *
 * @since 1.0.0
 */
@Composable
private fun PrinterSection(printer: IvratoDevice) {
    ElevatedCard(modifier = Modifier.fillMaxWidth()) {
        Column(
            modifier = Modifier.padding(18.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(deviceName(printer), style = MaterialTheme.typography.titleMedium);
                    Text(
                        text = deviceConnection(printer),
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        style = MaterialTheme.typography.bodySmall,
                    );
                }

                if (printer.isSimulated) {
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

            printer.printAreas.forEach { printArea ->
                PrintAreaCard(printArea = printArea);
            }
        }
    }
}

/**
 * Shows one device-defined canvas without exposing custom dimensions.
 *
 * @param printArea - Adapter-owned canvas description.
 *
 * @since 1.0.0
 */
@Composable
private fun PrintAreaCard(printArea: PrintArea) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(MaterialTheme.colorScheme.surfaceContainer)
            .padding(14.dp),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            modifier = Modifier
                .size(width = 112.dp, height = 76.dp)
                .padding(8.dp),
            contentAlignment = Alignment.Center,
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 58.dp)
                    .aspectRatio(printArea.widthMillimeters.toFloat() / printArea.heightMillimeters.toFloat())
                    .background(MaterialTheme.colorScheme.surface, RoundedCornerShape(4.dp))
                    .border(
                        width = 1.dp,
                        color = MaterialTheme.colorScheme.outlineVariant,
                        shape = RoundedCornerShape(4.dp),
                    ),
            );
        }

        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Text(
                text = printAreaName(printArea),
                fontWeight = FontWeight.SemiBold,
                style = MaterialTheme.typography.bodyLarge,
            );
            Text(
                text = formatDimensions(printArea),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodyMedium,
            );
            Text(
                text = stringResource(R.string.create_size_supplied_by_device),
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.labelMedium,
            );
        }
    }
}

/**
 * Formats a print area's physical dimensions.
 *
 * @param printArea - Print area to describe.
 * @return Width and height in millimeters.
 *
 * @since 1.0.0
 */
@Composable
private fun formatDimensions(printArea: PrintArea): String {
    val formatter = DecimalFormat("0.####");
    val width = formatter.format(printArea.widthMillimeters);
    val height = formatter.format(printArea.heightMillimeters);

    return stringResource(R.string.dimensions_millimeters, width, height);
}

