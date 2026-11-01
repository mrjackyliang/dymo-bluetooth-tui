package io.cbnventures.ivrato.device.dymo

import org.junit.Assert.assertEquals;
import org.junit.Assert.assertFalse;
import org.junit.Assert.assertNull;
import org.junit.Assert.assertTrue;
import org.junit.Test;

/**
 * Tests the pure DYMO profile shared by Android discovery and device creation.
 *
 * @since 1.0.0
 */
public class DymoLetraTagProfileTest {
    /**
     * The tested local name family can enter profile verification.
     *
     * @since 1.0.0
     */
    @Test
    public fun advertisedNameMatchesCandidate() {
        assertTrue(
            DymoLetraTagProfile.matchesAdvertisement(
                advertisedName = "Letratag AABBCCDDEEFF",
                serviceIdentifiers = emptySet(),
            ),
        );
    }

    /**
     * The verified service can match when an advertisement omits its local name.
     *
     * @since 1.0.0
     */
    @Test
    public fun advertisedServiceMatchesCandidate() {
        assertTrue(
            DymoLetraTagProfile.matchesAdvertisement(
                advertisedName = null,
                serviceIdentifiers = setOf(DymoLetraTagProfile.SERVICE_IDENTIFIER.lowercase()),
            ),
        );
    }

    /**
     * An unrelated advertisement never enters LetraTag profile verification.
     *
     * @since 1.0.0
     */
    @Test
    public fun unrelatedAdvertisementDoesNotMatch() {
        assertFalse(
            DymoLetraTagProfile.matchesAdvertisement(
                advertisedName = "Nearby headphones",
                serviceIdentifiers = setOf("0000180F-0000-1000-8000-00805F9B34FB"),
            ),
        );
    }

    /**
     * Firmware's compact suffix becomes a readable MAC address.
     *
     * @since 1.0.0
     */
    @Test
    public fun advertisedMacAddressIsFormatted() {
        assertEquals(
            "AA:BB:CC:DD:EE:FF",
            DymoLetraTagProfile.macAddress("Letratag aabbccddeeff"),
        );
        assertNull(DymoLetraTagProfile.macAddress("Letratag invalid"));
    }

    /**
     * A verified device exposes the measured LetraTag printable area.
     *
     * @since 1.0.0
     */
    @Test
    public fun verifiedDeviceUsesCalibratedPrintArea() {
        val device = DymoLetraTagProfile.createDevice(
            advertisedName = "Letratag AABBCCDDEEFF",
            bluetoothAddress = "AA:BB:CC:DD:EE:FF",
        );
        val printArea = device.printAreas.single();

        assertEquals(15.875, printArea.widthMillimeters, 0.0);
        assertEquals(4.7625, printArea.heightMillimeters, 0.0);
        assertEquals("AA:BB:CC:DD:EE:FF", device.identityFields.first().value);
    }
}
