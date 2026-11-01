package io.cbnventures.ivrato.data

import android.content.Context;
import kotlinx.coroutines.CoroutineScope;
import kotlinx.coroutines.Dispatchers;
import kotlinx.coroutines.SupervisorJob;
import kotlinx.coroutines.flow.SharingStarted;
import kotlinx.coroutines.flow.StateFlow;
import kotlinx.coroutines.flow.map;
import kotlinx.coroutines.flow.stateIn;
import kotlinx.coroutines.launch;
import kotlinx.serialization.json.Json;

/**
 * Durable Android repository backed by Room.
 *
 * Each state stream starts with an empty collection and updates when Room emits
 * stored rows. Writes run on an application-owned input/output scope.
 *
 * @since 1.0.0
 */
public class RoomIvratoRepository(context: Context) : IvratoRepository {
    /** Repository database. @since 1.0.0 @private */
    private val database = IvratoDatabase.create(context = context.applicationContext);

    /** Repository data access object. @since 1.0.0 @private */
    private val dao = database.ivratoDao();

    /** Repository coroutine scope. @since 1.0.0 @private */
    private val repositoryScope = CoroutineScope(SupervisorJob() + Dispatchers.IO);

    /** Repository JSON codec. @since 1.0.0 @private */
    private val json = Json {
        encodeDefaults = true;
        ignoreUnknownKeys = true;
    };

    override val devices: StateFlow<List<IvratoDevice>> = dao.observeDevices()
        .map { entities ->
            entities.mapNotNull { entity ->
                runCatching { json.decodeFromString<IvratoDevice>(entity.payload); }.getOrNull();
            };
        }
        .stateIn(repositoryScope, SharingStarted.Eagerly, emptyList());

    override val designs: StateFlow<List<SavedDesign>> = dao.observeDesigns()
        .map { entities ->
            entities.mapNotNull { entity ->
                runCatching {
                    IvratoArchiveCodec.decodeProject(entity.payload).toSavedDesign();
                }.getOrNull();
            };
        }
        .stateIn(repositoryScope, SharingStarted.Eagerly, emptyList());

    override val libraryItems: StateFlow<List<LibraryItem>> = dao.observeLibraryItems()
        .map { entities ->
            entities.mapNotNull { entity ->
                runCatching {
                    IvratoArchiveCodec.decodeJob(entity.payload).toLibraryItem();
                }.getOrNull();
            };
        }
        .stateIn(repositoryScope, SharingStarted.Eagerly, emptyList());

    override fun addDevice(device: IvratoDevice) {
        val storageKey = device.adapterIdentifier + "::" + device.id;
        val entity = PairedDeviceEntity(
            storageKey = storageKey,
            name = device.name,
            payload = json.encodeToString(device),
        );

        repositoryScope.launch {
            dao.upsertDevice(entity = entity);
        };
    }

    override fun addDemoDevice(kind: DemoDeviceKind) {
        addDevice(device = demoDevice(kind = kind));
    }

    override suspend fun exportArchive(): String {
        val projects = dao.projects().mapNotNull { entity ->
            runCatching { IvratoArchiveCodec.decodeProject(entity.payload); }.getOrNull();
        };
        val jobs = dao.libraryItems().mapNotNull { entity ->
            runCatching { IvratoArchiveCodec.decodeJob(entity.payload); }.getOrNull();
        };
        val archive = IvratoArchiveDocument(projects = projects, jobs = jobs);

        return IvratoArchiveCodec.encode(archive);
    }

    override suspend fun importArchive(data: String) {
        val archive = IvratoArchiveCodec.decode(data);

        for (project in archive.projects) {
            val entity = SavedDesignEntity(
                id = project.project.id,
                title = project.project.title,
                payload = IvratoArchiveCodec.encodeProject(project),
            );

            dao.upsertDesign(entity = entity);
        }

        for (job in archive.jobs) {
            val entity = LibraryItemEntity(
                id = job.record.id,
                title = job.record.title,
                payload = IvratoArchiveCodec.encodeJob(job),
            );

            dao.upsertLibraryItem(entity = entity);
        }
    }

    /**
     * Room Ivrato Repository - Demo Device.
     *
     * Creates the same fixed simulations as the in-memory test repository so
     * demos persist without weakening device-defined print dimensions.
     *
     * @param kind - Demonstration device kind.
     * @return IvratoDevice
     *
     * @since 1.0.0
     */
    private fun demoDevice(kind: DemoDeviceKind): IvratoDevice {
        return when (kind) {
            DemoDeviceKind.PRINTER -> {
                IvratoDevice(
                    id = "ivrato.simulated.printer.one",
                    name = "Demo Printer",
                    adapterIdentifier = "ivrato.simulated.printer",
                    connection = "Simulation",
                    capabilities = setOf(DeviceCapability.PRINTING),
                    printAreas = listOf(
                        PrintArea(
                            id = "demo-label",
                            name = "Demo label",
                            widthMillimeters = 90.0,
                            heightMillimeters = 30.0,
                            category = DesignCategory.LABEL,
                        ),
                        PrintArea(
                            id = "demo-photo",
                            name = "Demo photo",
                            widthMillimeters = 150.0,
                            heightMillimeters = 100.0,
                            category = DesignCategory.IMAGE,
                        ),
                    ),
                    isSimulated = true,
                );
            }

            DemoDeviceKind.PHOTO_SCANNER -> {
                IvratoDevice(
                    id = "ivrato.simulated.scanner.one",
                    name = "Demo Photo Scanner",
                    adapterIdentifier = "ivrato.simulated.scanner",
                    connection = "Simulation",
                    capabilities = setOf(DeviceCapability.SCANNING),
                    isSimulated = true,
                );
            }

            else -> {
                error("Unsupported demonstration device kind.");
            }
        };
    }
}
