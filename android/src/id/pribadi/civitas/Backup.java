package id.pribadi.civitas;

import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.net.Uri;
import android.provider.DocumentsContract;
import android.provider.DocumentsContract.Document;
import java.io.*;
import java.text.SimpleDateFormat;
import java.util.*;

final class Backup {
    private static final long WEEK = 7L * 24 * 60 * 60 * 1000;
    private final Context context;
    private final SharedPreferences prefs;

    Backup(Context context) {
        this.context = context;
        prefs = context.getSharedPreferences("cadangan", Context.MODE_PRIVATE);
    }

    boolean enabled() { return prefs.contains("folder"); }
    boolean failed() { return prefs.getBoolean("gagal", false); }
    boolean overdue() { return System.currentTimeMillis() - prefs.getLong("last", 0) > WEEK; }

    void done() { prefs.edit().putLong("last", System.currentTimeMillis()).putBoolean("gagal", false).apply(); }

    void enable(Uri folder) {
        context.getContentResolver().takePersistableUriPermission(folder,
                Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
        prefs.edit().putString("folder", folder.toString()).remove("last").apply();
    }

    void disable() { prefs.edit().remove("folder").remove("gagal").apply(); }

    void runIfChanged(Db db) {
        long changed = context.getDatabasePath("civitas.db").lastModified();
        if (enabled() && db.count() > 0 && changed > prefs.getLong("last", 0)) run(db);
    }

    boolean run(Db db) {
        try {
            ContentResolver files = context.getContentResolver();
            Uri tree = Uri.parse(prefs.getString("folder", ""));
            Uri folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
            byte[] data = db.backup();
            String name = "civitas_otomatis_" + new SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(new Date()) + ".db";
            Uri file = DocumentsContract.createDocument(files, folder, "application/octet-stream", name);
            try (OutputStream out = files.openOutputStream(file)) { out.write(data); }
            done();
            try {
                Map<String, String> found = new HashMap<>();
                Uri children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
                try (Cursor c = files.query(children, new String[]{Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME},
                        null, null, null)) {
                    while (c.moveToNext()) found.put(c.getString(1), c.getString(0));
                }
                for (String old : Core.obsolete(found.keySet(), name))
                    DocumentsContract.deleteDocument(files, DocumentsContract.buildDocumentUriUsingTree(tree, found.get(old)));
            } catch (Exception ignored) { }
            return true;
        } catch (Exception e) {
            prefs.edit().putBoolean("gagal", true).apply();
            return false;
        }
    }
}
