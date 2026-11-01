package io.cbnventures.ivrato.data

import org.junit.Assert.assertEquals;
import org.junit.Assert.assertTrue;
import org.junit.Test;

/**
 * Tests the state boundary used by Android's first product shell.
 *
 * @since 1.0.0
 */
public class InMemoryIvratoRepositoryTest {
    /**
     * A new installation does not claim devices or saved work exist.
     *
     * @since 1.0.0
     */
    @Test
    public fun initialStateIsEmpty() {
        val repository = InMemoryIvratoRepository();

        assertTrue(repository.devices.value.isEmpty());
        assertTrue(repository.designs.value.isEmpty());
        assertTrue(repository.libraryItems.value.isEmpty());
    }

    /**
     * Adding the same simulation repeatedly creates one associated device.
     *
     * @since 1.0.0
     */
    @Test
    public fun demoDeviceIsAddedOnce() {
        val repository = InMemoryIvratoRepository();

        repository.addDemoDevice(DemoDeviceKind.PRINTER);
        repository.addDemoDevice(DemoDeviceKind.PRINTER);

        assertEquals(1, repository.devices.value.size);
        assertEquals("Demo Printer", repository.devices.value.single().name);
    }

    /**
     * Printer canvas dimensions come from its adapter-owned print areas.
     *
     * @since 1.0.0
     */
    @Test
    public fun demoPrinterDeclaresFixedPrintAreas() {
        val repository = InMemoryIvratoRepository();

        repository.addDemoDevice(DemoDeviceKind.PRINTER);

        val printAreas = repository.devices.value.single().printAreas;
        assertEquals(listOf(90.0, 150.0), printAreas.map(PrintArea::widthMillimeters));
        assertEquals(listOf(30.0, 100.0), printAreas.map(PrintArea::heightMillimeters));
    }

    /**
     * Reconnecting the same physical adapter replaces its existing entry.
     *
     * @since 1.0.0
     */
    @Test
    public fun physicalDeviceIsAddedOnce() {
        val repository = InMemoryIvratoRepository();
        val device = IvratoDevice(
            id = "ivrato.dymo.letratag.aabbccddeeff",
            name = "DYMO LetraTag",
            adapterIdentifier = "ivrato.dymo.letratag",
            connection = "Bluetooth",
            capabilities = setOf(DeviceCapability.PRINTING),
        );

        repository.addDevice(device);
        repository.addDevice(device);

        assertEquals(listOf(device), repository.devices.value);
    }
}

