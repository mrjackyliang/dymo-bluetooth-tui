package io.cbnventures.ivrato.data

import kotlinx.serialization.Serializable;

/**
 * A capability exposed by a paired Ivrato device.
 *
 * @since 1.0.0
 */
@Serializable
public enum class DeviceCapability {
    /** The device can receive print jobs. @since 1.0.0 */
    PRINTING,

    /** The device can capture scans. @since 1.0.0 */
    SCANNING,

    /** The device exposes an adapter-owned calibration procedure. @since 1.0.0 */
    CALIBRATION,
}

/**
 * A design category supplied by a printer's declared print area.
 *
 * @since 1.0.0
 */
@Serializable
public enum class DesignCategory {
    /** A compact layout intended for label media. @since 1.0.0 */
    LABEL,

    /** An image layout intended for photo or graphic output. @since 1.0.0 */
    IMAGE,
}

/**
 * A physical canvas declared by a printer adapter.
 *
 * Users cannot create arbitrary canvas dimensions. Each available size comes
 * from the selected device.
 *
 * @property id - Stable adapter-owned identifier.
 * @property name - User-facing media name.
 * @property widthMillimeters - Physical output width in millimeters.
 * @property heightMillimeters - Physical output height in millimeters.
 * @property category - Default design category for the output.
 *
 * @since 1.0.0
 */
@Serializable
public data class PrintArea(
    public val id: String,
    public val name: String,
    public val widthMillimeters: Double,
    public val heightMillimeters: Double,
    public val category: DesignCategory,
);

/**
 * A verified identity value reported by a device adapter.
 *
 * Identity values help users distinguish matching devices without making the
 * shared UI depend on one manufacturer's naming scheme.
 *
 * @property id - Stable adapter-owned field identifier.
 * @property label - User-facing identity label.
 * @property value - Identity value reported by the adapter.
 *
 * @since 1.0.0
 */
@Serializable
public data class DeviceIdentityField(
    public val id: String,
    public val label: String,
    public val value: String,
);

/**
 * An Ivrato printer or scanner associated with the app.
 *
 * @property id - Stable adapter-owned device identifier.
 * @property name - Device name shown to the user.
 * @property adapterIdentifier - Adapter that owns the device contract.
 * @property connection - Connection description reported by the adapter.
 * @property capabilities - Supported operations.
 * @property identityFields - Verified values that distinguish physical units.
 * @property printAreas - Fixed output sizes supplied by the adapter.
 * @property isSimulated - Whether the device is an in-app demo.
 *
 * @since 1.0.0
 */
@Serializable
public data class IvratoDevice(
    public val id: String,
    public val name: String,
    public val adapterIdentifier: String,
    public val connection: String,
    public val capabilities: Set<DeviceCapability>,
    public val identityFields: List<DeviceIdentityField> = emptyList(),
    public val printAreas: List<PrintArea> = emptyList(),
    public val isSimulated: Boolean = false,
);

/**
 * A saved design whose canvas is tied to a printer print area.
 *
 * @property id - Stable design identifier.
 * @property title - User-facing design title.
 * @property deviceName - Printer that determines the canvas, or null when the design names none.
 * @property printArea - Fixed print area used by the design.
 *
 * @since 1.0.0
 */
@Serializable
public data class SavedDesign(
    public val id: String,
    public val title: String,
    public val deviceName: String?,
    public val printArea: PrintArea,
);

/**
 * The operation that produced a library item.
 *
 * @since 1.0.0
 */
@Serializable
public enum class LibraryItemType {
    /** A completed print artifact. @since 1.0.0 */
    PRINT,

    /** A completed scan artifact. @since 1.0.0 */
    SCAN,
}

/**
 * A completed print or scan stored in Ivrato's gallery.
 *
 * @property id - Stable record identifier.
 * @property title - User-facing record title.
 * @property deviceName - Device that produced the record.
 * @property type - Print or scan origin.
 * @property widthMillimeters - Physical width shown with the preview, or null for the original size.
 * @property heightMillimeters - Physical height shown with the preview, or null for the original size.
 *
 * @since 1.0.0
 */
@Serializable
public data class LibraryItem(
    public val id: String,
    public val title: String,
    public val deviceName: String,
    public val type: LibraryItemType,
    public val widthMillimeters: Double?,
    public val heightMillimeters: Double?,
);

/**
 * Demonstration device choices shown separately from physical discovery.
 *
 * @since 1.0.0
 */
public enum class DemoDeviceKind {
    /** A printer with two fixed sample areas. @since 1.0.0 */
    PRINTER,

    /** A photo scanner for exploring scan workflows. @since 1.0.0 */
    PHOTO_SCANNER,
}

