package io.cbnventures.ivrato.data

import kotlinx.coroutines.flow.MutableStateFlow;
import kotlinx.coroutines.flow.StateFlow;
import kotlinx.coroutines.flow.asStateFlow;

/**
 * Mutable local state used by Ivrato's Android shell.
 *
 * Device transports and durable storage can implement this boundary later
 * without changing the top-level screens.
 *
 * @since 1.0.0
 */
public interface IvratoRepository {
    /** Devices the user has associated with Ivrato. @since 1.0.0 */
    public val devices: StateFlow<List<IvratoDevice>>;

    /** Draft designs available from Create. @since 1.0.0 */
    public val designs: StateFlow<List<SavedDesign>>;

    /** Completed print and scan records available in Library. @since 1.0.0 */
    public val libraryItems: StateFlow<List<LibraryItem>>;

    /**
     * Associates one adapter-verified physical device with Ivrato.
     *
     * Repeated discoveries replace the matching entry so reconnecting does not
     * create duplicate cards.
     *
     * @param device - Physical device whose profile was verified.
     *
     * @since 1.0.0
     */
    public fun addDevice(device: IvratoDevice);

    /**
     * Adds one clearly labeled demonstration device.
     *
     * @param kind - Demonstration device to add.
     *
     * @since 1.0.0
     */
    public fun addDemoDevice(kind: DemoDeviceKind);

    /**
     * Exports editable work and completed jobs as one portable document.
     *
     * @return `.ivrato` JSON document.
     *
     * @since 1.0.0
     */
    public suspend fun exportArchive(): String;

    /**
     * Merges one portable document into durable local storage.
     *
     * @param data - `.ivrato` JSON document.
     *
     * @since 1.0.0
     */
    public suspend fun importArchive(data: String);
}

/**
 * In-memory repository for the first Android product shell.
 *
 * The initial state is intentionally empty so the interface reflects a new
 * installation rather than claiming physical hardware is connected.
 *
 * @since 1.0.0
 */
public class InMemoryIvratoRepository : IvratoRepository {
    /** Mutable paired device collection. @since 1.0.0 */
    private val mutableDevices = MutableStateFlow<List<IvratoDevice>>(emptyList());

    /** Mutable saved design collection. @since 1.0.0 */
    private val mutableDesigns = MutableStateFlow<List<SavedDesign>>(emptyList());

    /** Mutable completed job collection. @since 1.0.0 */
    private val mutableLibraryItems = MutableStateFlow<List<LibraryItem>>(emptyList());

    override val devices: StateFlow<List<IvratoDevice>> = mutableDevices.asStateFlow();
    override val designs: StateFlow<List<SavedDesign>> = mutableDesigns.asStateFlow();
    override val libraryItems: StateFlow<List<LibraryItem>> = mutableLibraryItems.asStateFlow();

    override fun addDevice(device: IvratoDevice) {
        val retainedDevices = mutableDevices.value.filter { currentDevice ->
            currentDevice.id != device.id;
        };

        mutableDevices.value = retainedDevices + device;
    }

    override fun addDemoDevice(kind: DemoDeviceKind) {
        val device = when (kind) {
            DemoDeviceKind.PRINTER -> demoPrinter();
            DemoDeviceKind.PHOTO_SCANNER -> demoScanner();
        };

        if (mutableDevices.value.none { currentDevice -> currentDevice.id == device.id }) {
            mutableDevices.value += device;
        }
    }

    override suspend fun exportArchive(): String {
        return IvratoArchiveCodec.encode(
            IvratoArchiveDocument(
                projects = emptyList(),
                jobs = emptyList(),
            )
        );
    }

    override suspend fun importArchive(data: String) {
        val archive = IvratoArchiveCodec.decode(data);
        mutableDesigns.value = archive.projects.map { project -> project.toSavedDesign(); };
        mutableLibraryItems.value = archive.jobs.map { job -> job.toLibraryItem(); };
    }

    /**
     * Builds the printer used to explore fixed-size design flows.
     *
     * @return A simulated printer matching the Apple demo adapter.
     *
     * @since 1.0.0
     */
    private fun demoPrinter(): IvratoDevice {
        return IvratoDevice(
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

    /**
     * Builds the scanner used to explore capture flows.
     *
     * @return A simulated photo scanner matching the Apple demo adapter.
     *
     * @since 1.0.0
     */
    private fun demoScanner(): IvratoDevice {
        return IvratoDevice(
            id = "ivrato.simulated.scanner.one",
            name = "Demo Photo Scanner",
            adapterIdentifier = "ivrato.simulated.scanner",
            connection = "Simulation",
            capabilities = setOf(DeviceCapability.SCANNING),
            isSimulated = true,
        );
    }
}

