package androidx.media3.datasource;

import android.net.Uri;
import java.util.List;
import java.util.Map;

// Java interface so Kotlin callers get synthetic `.uri` / `.responseHeaders` properties
// while implementors can still override `getUri()` / `getResponseHeaders()`.
public interface DataSource {
    void addTransferListener(TransferListener transferListener);

    long open(DataSpec dataSpec);

    int read(byte[] buffer, int offset, int length);

    Uri getUri();

    void close();

    Map<String, List<String>> getResponseHeaders();

    interface Factory {
        DataSource createDataSource();
    }
}
