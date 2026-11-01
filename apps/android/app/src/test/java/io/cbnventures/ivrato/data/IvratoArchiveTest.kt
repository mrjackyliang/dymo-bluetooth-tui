package io.cbnventures.ivrato.data

import org.junit.Assert.assertEquals;
import org.junit.Assert.assertThrows;
import org.junit.Test;

/**
 * Verifies Android's side of the cross-platform archive contract.
 *
 * @since 1.0.0
 */
public class IvratoArchiveTest {
    /**
     * Encodes and restores device-bound dimensions without adding custom sizes.
     *
     * @since 1.0.0
     */
    @Test
    public fun archiveRoundTripPreservesPrintArea() {
        val project = IvratoArchivedProjectDocument(
            project = IvratoDesignProjectDocument(
                id = "project-one",
                title = "Storage label",
                category = "label",
                canvasWidthMillimeters = 34.0,
                canvasHeightMillimeters = 12.0,
                targetDeviceID = "printer-one",
                targetAdapterIdentifier = "adapter-one",
                printAreaID = "tape-12mm",
                updatedAt = "2026-10-20T13:00:00Z",
            ),
        );
        val archive = IvratoArchiveDocument(projects = listOf(project), jobs = emptyList());
        val encoded = IvratoArchiveCodec.encode(archive);
        val decoded = IvratoArchiveCodec.decode(encoded);
        val savedDesign = decoded.projects.single().toSavedDesign();

        assertEquals("tape-12mm", savedDesign.printArea.id);
        assertEquals(34.0, savedDesign.printArea.widthMillimeters, 0.0);
        assertEquals(12.0, savedDesign.printArea.heightMillimeters, 0.0);
    }

    /**
     * Rejects a newer schema before repository rows can be changed.
     *
     * @since 1.0.0
     */
    @Test
    public fun archiveRejectsNewerFormat() {
        val archive = IvratoArchiveDocument(
            formatVersion = IvratoArchiveCodec.CurrentFormatVersion + 1,
            projects = emptyList(),
            jobs = emptyList(),
        );
        val encoded = IvratoArchiveCodec.encode(archive);

        assertThrows(IllegalArgumentException::class.java) {
            IvratoArchiveCodec.decode(encoded);
        };
    }
}
