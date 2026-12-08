package androidx.media3.datasource.cache;

import android.content.DesktopStoragePaths;
import java.io.File;
import java.util.NavigableSet;
import java.util.TreeSet;

// Java interface so Kotlin callers get synthetic `.uid` / `.keys` / `.cacheSpace` properties
// while anonymous implementations can still override `getUid()` / `getKeys()` / `getCacheSpace()`.
public interface Cache {
    default long getUid() { return 0L; }

    default NavigableSet<String> getKeys() { return new TreeSet<>(); }

    default long getCacheSpace() { return 0L; }

    default void addListener(String key, Listener listener) {}

    default void removeListener(String key, Listener listener) {}

    default NavigableSet<CacheSpan> getCachedSpans(String key) { return new TreeSet<>(); }

    default long getCachedLength(String key, long position, long length) { return 0L; }

    default long getCachedBytes(String key, long position, long length) { return 0L; }

    default ContentMetadata getContentMetadata(String key) { return new ContentMetadata(); }

    default void applyContentMetadataMutations(String key, ContentMetadataMutations mutations) {}

    default boolean isCached(String key, long position, long length) { return false; }

    default CacheSpan startReadWrite(String key, long position, long length) { return new CacheSpan(); }

    default CacheSpan startReadWriteNonBlocking(String key, long position, long length) { return null; }

    default File startFile(String key, long position, long maxLength) {
        return new File(DesktopStoragePaths.INSTANCE.getCacheDir(), key);
    }

    default void commitFile(File file, long length) {}

    default void releaseHoleSpan(CacheSpan holeSpan) {}

    default void removeSpan(CacheSpan span) {}

    default void release() {}

    default boolean removeResource(String key) { return false; }

    default boolean removeResource(String key, CacheSpan span) { return false; }

    interface Listener {
        default void onSpanAdded(Cache cache, CacheSpan span) {}

        default void onSpanRemoved(Cache cache, CacheSpan span) {}

        default void onSpanTouched(Cache cache, CacheSpan oldSpan, CacheSpan newSpan) {}
    }
}
