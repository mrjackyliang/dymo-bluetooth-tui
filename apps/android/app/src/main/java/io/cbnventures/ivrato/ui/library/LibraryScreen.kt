package io.cbnventures.ivrato.ui.library

import androidx.activity.compose.rememberLauncherForActivityResult;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.StringRes;
import androidx.compose.foundation.background;
import androidx.compose.foundation.horizontalScroll;
import androidx.compose.foundation.layout.Arrangement;
import androidx.compose.foundation.layout.Box;
import androidx.compose.foundation.layout.Column;
import androidx.compose.foundation.layout.PaddingValues;
import androidx.compose.foundation.layout.Row;
import androidx.compose.foundation.layout.fillMaxSize;
import androidx.compose.foundation.layout.fillMaxWidth;
import androidx.compose.foundation.layout.height;
import androidx.compose.foundation.layout.padding;
import androidx.compose.foundation.layout.widthIn;
import androidx.compose.foundation.lazy.grid.GridCells;
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid;
import androidx.compose.foundation.lazy.grid.items;
import androidx.compose.foundation.rememberScrollState;
import androidx.compose.foundation.shape.RoundedCornerShape;
import androidx.compose.material.icons.Icons;
import androidx.compose.material.icons.outlined.PhotoLibrary;
import androidx.compose.material.icons.outlined.Print;
import androidx.compose.material.icons.outlined.Scanner;
import androidx.compose.material.icons.outlined.UploadFile;
import androidx.compose.material.icons.outlined.Download;
import androidx.compose.material3.ElevatedCard;
import androidx.compose.material3.FilterChip;
import androidx.compose.material3.FilledTonalButton;
import androidx.compose.material3.Icon;
import androidx.compose.material3.MaterialTheme;
import androidx.compose.material3.OutlinedButton;
import androidx.compose.material3.Text;
import androidx.compose.runtime.Composable;
import androidx.compose.runtime.getValue;
import androidx.compose.runtime.mutableStateOf;
import androidx.compose.runtime.rememberCoroutineScope;
import androidx.compose.runtime.saveable.rememberSaveable;
import androidx.compose.runtime.setValue;
import androidx.compose.ui.Alignment;
import androidx.compose.ui.Modifier;
import androidx.compose.ui.platform.LocalContext;
import androidx.compose.ui.platform.LocalResources;
import androidx.compose.ui.res.stringResource;
import androidx.compose.ui.text.font.FontWeight;
import androidx.compose.ui.unit.dp;
import androidx.lifecycle.compose.collectAsStateWithLifecycle;
import io.cbnventures.ivrato.R;
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.data.LibraryItem;
import io.cbnventures.ivrato.data.LibraryItemType;
import io.cbnventures.ivrato.data.UnsupportedArchiveFormatException;
import io.cbnventures.ivrato.ui.components.IvratoEmptyStateCard;
import io.cbnventures.ivrato.ui.components.IvratoScreenHeader;
import java.io.IOException;
import java.util.Locale;
import kotlinx.coroutines.Dispatchers;
import kotlinx.coroutines.launch;
import kotlinx.coroutines.withContext;

/** MIME type used for Ivrato's portable JSON documents. @since 1.0.0 */
private const val IvratoArchiveMimeType = "application/vnd.cbnventures.ivrato+json";

/**
 * Library filter choices available on Android.
 *
 * @property label - User-facing filter label resource.
 * @property emptyTitle - Empty-state title resource shown when nothing matches.
 * @property type - Matching record type, or null for every record.
 *
 * @since 1.0.0
 */
private enum class LibraryFilter(
    @param:StringRes public val label: Int,
    @param:StringRes public val emptyTitle: Int,
    public val type: LibraryItemType?,
) {
    /** Every completed item. @since 1.0.0 */
    ALL(R.string.library_filter_all, R.string.library_empty_title, null),

    /** Completed print artifacts. @since 1.0.0 */
    PRINTS(R.string.library_filter_prints, R.string.library_no_prints_title, LibraryItemType.PRINT),

    /** Completed scan artifacts. @since 1.0.0 */
    SCANS(R.string.library_filter_scans, R.string.library_no_scans_title, LibraryItemType.SCAN),
}

/**
 * State needed to render Android's Library destination.
 *
 * @property items - Completed print and scan records.
 *
 * @since 1.0.0
 */
public data class LibraryScreenUiState(public val items: List<LibraryItem>);

/**
 * Android Library destination connected to repository state.
 *
 * @param repository - Source of completed print and scan records.
 * @param contentPadding - Insets supplied by the app scaffold.
 *
 * @since 1.0.0
 */
@Composable
public fun LibraryScreen(repository: IvratoRepository, contentPadding: PaddingValues) {
    val items by repository.libraryItems.collectAsStateWithLifecycle();
    val context = LocalContext.current;
    val resources = LocalResources.current;
    val coroutineScope = rememberCoroutineScope();
    var archiveMessage by rememberSaveable { mutableStateOf<String?>(null); };
    val exportLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.CreateDocument(IvratoArchiveMimeType),
    ) { destination ->
        if (destination != null) {
            coroutineScope.launch {
                archiveMessage = try {
                    val data = repository.exportArchive();

                    withContext(Dispatchers.IO) {
                        val outputStream = context.contentResolver.openOutputStream(destination);

                        if (outputStream == null) {
                            throw IOException(resources.getString(R.string.library_archive_destination_unavailable));
                        }

                        outputStream.use { stream ->
                            stream.write(data.toByteArray(Charsets.UTF_8));
                        };
                    };

                    resources.getString(R.string.library_archive_exported);
                } catch (error: Exception) {
                    error.localizedMessage ?: resources.getString(R.string.library_archive_export_failed);
                };
            };
        }
    };
    val importLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument(),
    ) { source ->
        if (source != null) {
            coroutineScope.launch {
                archiveMessage = try {
                    val data = withContext(Dispatchers.IO) {
                        val inputStream = context.contentResolver.openInputStream(source);

                        if (inputStream == null) {
                            throw IOException(resources.getString(R.string.library_archive_source_unavailable));
                        }

                        inputStream.bufferedReader(Charsets.UTF_8).use { reader ->
                            reader.readText();
                        };
                    };

                    repository.importArchive(data = data);
                    resources.getString(R.string.library_archive_imported);
                } catch (error: UnsupportedArchiveFormatException) {
                    resources.getString(R.string.library_archive_unsupported_version, error.formatVersion);
                } catch (error: Exception) {
                    error.localizedMessage ?: resources.getString(R.string.library_archive_import_failed);
                };
            };
        }
    };

    LibraryScreen(
        state = LibraryScreenUiState(items = items),
        contentPadding = contentPadding,
        archiveMessage = archiveMessage,
        onExportArchive = { exportLauncher.launch("Ivrato Library.ivrato"); },
        onImportArchive = {
            importLauncher.launch(arrayOf(IvratoArchiveMimeType, "application/json", "text/json"));
        },
    );
}

/**
 * Stateless Library content.
 *
 * @param state - Current completed records.
 * @param contentPadding - Insets supplied by the app scaffold.
 *
 * @since 1.0.0
 */
@Composable
internal fun LibraryScreen(
    state: LibraryScreenUiState,
    contentPadding: PaddingValues,
    archiveMessage: String? = null,
    onExportArchive: () -> Unit = {},
    onImportArchive: () -> Unit = {},
) {
    var filter by rememberSaveable { mutableStateOf(LibraryFilter.ALL); };
    val filteredItems = state.items.filter { item -> filter.type == null || item.type == filter.type; };

    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier
                .widthIn(max = 1120.dp)
                .fillMaxSize()
                .padding(horizontal = 20.dp, vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            IvratoScreenHeader(
                title = stringResource(R.string.destination_library),
                description = stringResource(R.string.library_description),
            );

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                LibraryFilter.entries.forEach { choice ->
                    FilterChip(
                        selected = choice == filter,
                        onClick = { filter = choice; },
                        label = {
                            Text(stringResource(choice.label) + "  " + itemCount(state.items, choice).toString());
                        },
                    );
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                FilledTonalButton(onClick = onImportArchive) {
                    Icon(imageVector = Icons.Outlined.UploadFile, contentDescription = null);
                    Text(stringResource(R.string.library_import));
                }
                OutlinedButton(onClick = onExportArchive) {
                    Icon(imageVector = Icons.Outlined.Download, contentDescription = null);
                    Text(stringResource(R.string.library_export));
                }
            }

            if (archiveMessage != null) {
                Text(
                    text = archiveMessage,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodySmall,
                );
            }

            if (filteredItems.isEmpty()) {
                val emptyTitle = if (state.items.isEmpty()) R.string.library_empty_title else filter.emptyTitle;

                IvratoEmptyStateCard(
                    icon = Icons.Outlined.PhotoLibrary,
                    title = stringResource(emptyTitle),
                    description = stringResource(R.string.library_empty_description),
                );
            } else {
                LazyVerticalGrid(
                    modifier = Modifier.fillMaxSize(),
                    columns = GridCells.Adaptive(minSize = 210.dp),
                    contentPadding = PaddingValues(bottom = 24.dp),
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    items(filteredItems, key = LibraryItem::id) { item ->
                        LibraryCard(item = item);
                    }
                }
            }
        }
    }
}

/**
 * Gallery card for a completed print or scan.
 *
 * @param item - Completed record to display.
 *
 * @since 1.0.0
 */
@Composable
private fun LibraryCard(item: LibraryItem) {
    val icon = if (item.type == LibraryItemType.PRINT) Icons.Outlined.Print else Icons.Outlined.Scanner;

    ElevatedCard(modifier = Modifier.fillMaxWidth()) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(150.dp)
                .background(MaterialTheme.colorScheme.surfaceContainer),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
            );
        }
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Text(
                text = item.title,
                fontWeight = FontWeight.SemiBold,
                style = MaterialTheme.typography.titleMedium,
            );
            Text(
                text = item.deviceName,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.bodySmall,
            );
            Text(
                text = formatDimensions(item),
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                style = MaterialTheme.typography.labelMedium,
            );
        }
    }
}

/**
 * Format Dimensions.
 *
 * Describes the physical size saved with a completed record, or notes that the
 * record kept its original size when the job stored no canvas dimensions.
 *
 * @param item - Item.
 *
 * @return String
 *
 * @private
 * @since 1.0.0
 */
@Composable
private fun formatDimensions(item: LibraryItem): String {
    val itemWidthMillimeters = item.widthMillimeters;
    val itemHeightMillimeters = item.heightMillimeters;

    if (itemWidthMillimeters == null || itemHeightMillimeters == null) {
        return stringResource(R.string.library_original_size);
    }

    val width = formatMillimeters(itemWidthMillimeters);
    val height = formatMillimeters(itemHeightMillimeters);

    return stringResource(R.string.dimensions_millimeters, width, height);
}

/**
 * Formats one physical dimension without unnecessary decimal zeroes.
 *
 * @param value - Millimeter measurement.
 * @return Display value.
 *
 * @since 1.0.0
 */
private fun formatMillimeters(value: Double): String {
    return if (value % 1.0 == 0.0) {
        value.toInt().toString();
    } else {
        String.format(Locale.getDefault(), "%.1f", value);
    };
}

/**
 * Counts items represented by one filter.
 *
 * @param items - All library records.
 * @param filter - Filter to count.
 * @return Number of matching records.
 *
 * @since 1.0.0
 */
private fun itemCount(items: List<LibraryItem>, filter: LibraryFilter): Int {
    return items.count { item -> filter.type == null || item.type == filter.type; };
}

