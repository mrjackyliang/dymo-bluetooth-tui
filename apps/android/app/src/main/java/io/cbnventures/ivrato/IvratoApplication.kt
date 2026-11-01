package io.cbnventures.ivrato

import android.app.Application;
import io.cbnventures.ivrato.data.IvratoRepository;
import io.cbnventures.ivrato.data.RoomIvratoRepository;

/**
 * Process-wide Android application state.
 *
 * The repository lives for the process lifetime so configuration changes do
 * not recreate its database observers or interrupt Bluetooth persistence.
 *
 * @since 1.0.0
 */
public class IvratoApplication : Application() {
    /** Durable repository shared by every Android destination. @since 1.0.0 */
    public lateinit var repository: IvratoRepository
        private set;

    /**
     * Creates the durable repository after Android has initialized the process.
     *
     * @since 1.0.0
     */
    override fun onCreate() {
        super.onCreate();

        repository = RoomIvratoRepository(context = this);
    }
}
