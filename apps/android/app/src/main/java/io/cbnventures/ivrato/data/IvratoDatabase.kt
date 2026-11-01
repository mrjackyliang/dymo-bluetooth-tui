package io.cbnventures.ivrato.data

import android.content.Context;
import androidx.room3.Dao;
import androidx.room3.Database;
import androidx.room3.Entity;
import androidx.room3.PrimaryKey;
import androidx.room3.Query;
import androidx.room3.Room;
import androidx.room3.RoomDatabase;
import androidx.room3.Upsert;
import androidx.sqlite.driver.AndroidSQLiteDriver;
import kotlinx.coroutines.flow.Flow;

/**
 * Persisted paired device payload.
 *
 * JSON keeps the adapter-owned capability model intact while Room provides a
 * stable query and migration boundary for future schema revisions.
 *
 * @since 1.0.0
 */
@Entity(tableName = "paired_devices")
internal data class PairedDeviceEntity(
    @PrimaryKey internal val storageKey: String,
    internal val name: String,
    internal val payload: String,
);

/**
 * Persisted editable design payload.
 *
 * The first portable archive version keeps any embedded media in this JSON
 * payload so an imported design can be exported again without losing bytes.
 *
 * @since 1.0.0
 */
@Entity(tableName = "saved_designs")
internal data class SavedDesignEntity(
    @PrimaryKey internal val id: String,
    internal val title: String,
    internal val payload: String,
);

/**
 * Persisted completed Library item payload.
 *
 * Artifact bytes remain app-managed files so database rows stay small and can
 * be included in portable snapshots without changing the gallery contract.
 *
 * @since 1.0.0
 */
@Entity(tableName = "library_items")
internal data class LibraryItemEntity(
    @PrimaryKey internal val id: String,
    internal val title: String,
    internal val payload: String,
);

/**
 * Room access for Ivrato's Android state.
 *
 * Observable queries feed Compose directly and upserts make rediscovery and
 * future imports idempotent.
 *
 * @since 1.0.0
 */
@Dao
internal interface IvratoDao {
    /** Ivrato DAO - Observe Devices. @since 1.0.0 */
    @Query("SELECT * FROM paired_devices ORDER BY name COLLATE NOCASE")
    public fun observeDevices(): Flow<List<PairedDeviceEntity>>;

    /** Ivrato DAO - Observe Designs. @since 1.0.0 */
    @Query("SELECT * FROM saved_designs ORDER BY title COLLATE NOCASE")
    public fun observeDesigns(): Flow<List<SavedDesignEntity>>;

    /** Ivrato DAO - Observe Library Items. @since 1.0.0 */
    @Query("SELECT * FROM library_items ORDER BY title COLLATE NOCASE")
    public fun observeLibraryItems(): Flow<List<LibraryItemEntity>>;

    /** Ivrato DAO - Projects. @since 1.0.0 */
    @Query("SELECT * FROM saved_designs ORDER BY title COLLATE NOCASE")
    public suspend fun projects(): List<SavedDesignEntity>;

    /** Ivrato DAO - Library Items. @since 1.0.0 */
    @Query("SELECT * FROM library_items ORDER BY title COLLATE NOCASE")
    public suspend fun libraryItems(): List<LibraryItemEntity>;

    /** Ivrato DAO - Upsert Device. @since 1.0.0 */
    @Upsert
    public suspend fun upsertDevice(entity: PairedDeviceEntity);

    /** Ivrato DAO - Upsert Design. @since 1.0.0 */
    @Upsert
    public suspend fun upsertDesign(entity: SavedDesignEntity);

    /** Ivrato DAO - Upsert Library Item. @since 1.0.0 */
    @Upsert
    public suspend fun upsertLibraryItem(entity: LibraryItemEntity);
}

/**
 * Ivrato's local Android database.
 *
 * Version one establishes durable devices, designs, and Library metadata while
 * media bytes remain in Android's backed-up app files directory.
 *
 * @since 1.0.0
 */
@Database(
    entities = [
        PairedDeviceEntity::class,
        SavedDesignEntity::class,
        LibraryItemEntity::class,
    ],
    version = 1,
)
internal abstract class IvratoDatabase : RoomDatabase() {
    /** Ivrato Database - Ivrato DAO. @since 1.0.0 */
    public abstract fun ivratoDao(): IvratoDao;

    internal companion object {
        /**
         * Ivrato Database - Create.
         *
         * Uses Android's platform SQLite driver and a private application file.
         * Android backup can restore this database without an Ivrato service.
         *
         * @param context - Application context.
         * @return IvratoDatabase
         *
         * @since 1.0.0
         */
        internal fun create(context: Context): IvratoDatabase {
            return Room.databaseBuilder<IvratoDatabase>(
                context = context,
                name = "ivrato.db",
            )
                .setDriver(AndroidSQLiteDriver())
                .build();
        }
    }
}
