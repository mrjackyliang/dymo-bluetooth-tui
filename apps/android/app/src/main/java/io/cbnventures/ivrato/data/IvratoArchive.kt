package io.cbnventures.ivrato.data

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;
import kotlinx.serialization.Serializable;
import kotlinx.serialization.json.Json;

/**
 * One Base64-encoded file inside a portable Ivrato document.
 *
 * @property filename - Single safe file name used by app-managed storage.
 * @property data - Exact binary bytes encoded as Base64 text.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoArchiveAssetDocument(
    public val filename: String,
    public val data: String,
);

/**
 * Platform-neutral RGB design color.
 *
 * @property red - Red channel from zero to one.
 * @property green - Green channel from zero to one.
 * @property blue - Blue channel from zero to one.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoDesignColorDocument(
    public val red: Double,
    public val green: Double,
    public val blue: Double,
);

/**
 * Complete editable design metadata shared with Apple platforms.
 *
 * Dimensions and print-area identity always come from a device adapter. The
 * archive does not introduce custom canvas dimensions.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoDesignProjectDocument(
    public val id: String,
    public val title: String,
    public val category: String? = null,
    public val canvasWidthMillimeters: Double,
    public val canvasHeightMillimeters: Double,
    public val targetDeviceID: String? = null,
    public val targetAdapterIdentifier: String? = null,
    public val printAreaID: String? = null,
    public val text: String = "",
    public val fontSize: Double = 28.0,
    public val fontFamily: String = "",
    public val textAlignment: String = "center",
    public val textColor: IvratoDesignColorDocument = IvratoDesignColorDocument(0.0, 0.0, 0.0),
    public val backgroundColor: IvratoDesignColorDocument = IvratoDesignColorDocument(1.0, 1.0, 1.0),
    public val mediaOptionID: String? = null,
    public val imageFilename: String? = null,
    public val updatedAt: String,
);

/**
 * One editable project and its optional original image.
 *
 * @property project - Editable project metadata.
 * @property image - Original imported image when present.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoArchivedProjectDocument(
    public val project: IvratoDesignProjectDocument,
    public val image: IvratoArchiveAssetDocument? = null,
);

/**
 * Completed print or scan metadata shared with Apple platforms.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoJobRecordDocument(
    public val id: String,
    public val kind: String,
    public val title: String,
    public val deviceName: String,
    public val createdAt: String,
    public val artifactFilename: String,
    public val isSimulated: Boolean,
    public val designCategory: String? = null,
    public val canvasWidthMillimeters: Double? = null,
    public val canvasHeightMillimeters: Double? = null,
    public val sourceProject: IvratoDesignProjectDocument? = null,
    public val sourceImageFilename: String? = null,
);

/**
 * One completed job and all files needed to reproduce its Library entry.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoArchivedJobDocument(
    public val record: IvratoJobRecordDocument,
    public val artifact: IvratoArchiveAssetDocument,
    public val sourceImage: IvratoArchiveAssetDocument? = null,
    public val editedScan: IvratoArchiveAssetDocument? = null,
    public val scanEditSettings: IvratoArchiveAssetDocument? = null,
);

/**
 * Versioned cross-platform Ivrato document.
 *
 * @property formatVersion - Schema version understood by both native apps.
 * @property exportedAt - ISO 8601 snapshot creation time.
 * @property projects - Editable templates and their media.
 * @property jobs - Completed print and scan artifacts.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoArchiveDocument(
    public val formatVersion: Int = IvratoArchiveCodec.CurrentFormatVersion,
    public val exportedAt: String = IvratoArchiveCodec.currentTimestamp(),
    public val projects: List<IvratoArchivedProjectDocument>,
    public val jobs: List<IvratoArchivedJobDocument>,
);

/**
 * Unsupported Archive Format Exception.
 *
 * Carries the rejected schema version so the Library can explain the failure in
 * the reader's language instead of showing this English diagnostic.
 *
 * @property formatVersion - Format version.
 *
 * @since 1.0.0
 */
public class UnsupportedArchiveFormatException(
    public val formatVersion: Int,
) : IllegalArgumentException("Unsupported Ivrato archive format version $formatVersion.");

/**
 * Portable archive codec shared by local documents and future Drive sync.
 *
 * JSON settings tolerate additive fields while rejecting schema versions that
 * could change the meaning of existing content.
 *
 * @since 1.0.0
 */
public object IvratoArchiveCodec {
    /** Current archive schema version. @since 1.0.0 */
    public const val CurrentFormatVersion: Int = 1;

    /** JSON representation used for Room payloads and `.ivrato` files. @since 1.0.0 */
    private val json = Json {
        encodeDefaults = true;
        ignoreUnknownKeys = true;
        prettyPrint = true;
    };

    /**
     * Ivrato Archive Codec - Encode.
     *
     * @param archive - Complete portable snapshot.
     * @return JSON document text.
     *
     * @since 1.0.0
     */
    public fun encode(archive: IvratoArchiveDocument): String {
        return json.encodeToString(archive);
    }

    /**
     * Ivrato Archive Codec - Decode.
     *
     * @param data - JSON document text.
     * @return Validated portable snapshot.
     *
     * @since 1.0.0
     */
    public fun decode(data: String): IvratoArchiveDocument {
        val archive = json.decodeFromString<IvratoArchiveDocument>(data);

        if (archive.formatVersion != CurrentFormatVersion) {
            throw UnsupportedArchiveFormatException(formatVersion = archive.formatVersion);
        }

        return archive;
    }

    /**
     * Ivrato Archive Codec - Encode Project.
     *
     * @param project - Project entry stored by Room.
     * @return JSON payload.
     *
     * @since 1.0.0
     */
    internal fun encodeProject(project: IvratoArchivedProjectDocument): String {
        return json.encodeToString(project);
    }

    /**
     * Ivrato Archive Codec - Decode Project.
     *
     * @param data - Room JSON payload.
     * @return Project entry.
     *
     * @since 1.0.0
     */
    internal fun decodeProject(data: String): IvratoArchivedProjectDocument {
        return json.decodeFromString<IvratoArchivedProjectDocument>(data);
    }

    /**
     * Ivrato Archive Codec - Encode Job.
     *
     * @param job - Completed job entry stored by Room.
     * @return JSON payload.
     *
     * @since 1.0.0
     */
    internal fun encodeJob(job: IvratoArchivedJobDocument): String {
        return json.encodeToString(job);
    }

    /**
     * Ivrato Archive Codec - Decode Job.
     *
     * @param data - Room JSON payload.
     * @return Completed job entry.
     *
     * @since 1.0.0
     */
    internal fun decodeJob(data: String): IvratoArchivedJobDocument {
        return json.decodeFromString<IvratoArchivedJobDocument>(data);
    }

    /**
     * Ivrato Archive Codec - Current Timestamp.
     *
     * Uses a UTC ISO 8601 value compatible with Foundation's date decoder on
     * Android versions below the `java.time` platform API.
     *
     * @return ISO 8601 timestamp.
     *
     * @since 1.0.0
     */
    public fun currentTimestamp(): String {
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US);
        formatter.timeZone = TimeZone.getTimeZone("UTC");

        return formatter.format(Date());
    }
}

/**
 * Converts portable project metadata into Android's current gallery model.
 *
 * @return SavedDesign
 *
 * @since 1.0.0
 */
internal fun IvratoArchivedProjectDocument.toSavedDesign(): SavedDesign {
    val documentCategory = project.category;
    val category = when (documentCategory) {
        "label" -> {
            DesignCategory.LABEL;
        }

        "image" -> {
            DesignCategory.IMAGE;
        }

        else -> {
            DesignCategory.IMAGE;
        }
    };
    val printAreaName = project.printAreaID ?: "Saved print area";
    val printArea = PrintArea(
        id = project.printAreaID ?: "unavailable",
        name = printAreaName,
        widthMillimeters = project.canvasWidthMillimeters,
        heightMillimeters = project.canvasHeightMillimeters,
        category = category,
    );

    return SavedDesign(
        id = project.id,
        title = project.title,
        deviceName = project.targetDeviceID,
        printArea = printArea,
    );
}

/**
 * Converts portable job metadata into Android's current Library card model.
 *
 * @return LibraryItem
 *
 * @since 1.0.0
 */
internal fun IvratoArchivedJobDocument.toLibraryItem(): LibraryItem {
    val type = when (record.kind) {
        "printing" -> {
            LibraryItemType.PRINT;
        }

        "scanning" -> {
            LibraryItemType.SCAN;
        }

        else -> {
            LibraryItemType.SCAN;
        }
    };

    return LibraryItem(
        id = record.id,
        title = record.title,
        deviceName = record.deviceName,
        type = type,
        widthMillimeters = record.canvasWidthMillimeters,
        heightMillimeters = record.canvasHeightMillimeters,
    );
}
