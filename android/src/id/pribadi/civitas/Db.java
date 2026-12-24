package id.pribadi.civitas;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.DatabaseErrorHandler;
import android.database.sqlite.SQLiteDatabase;
import android.text.TextUtils;
import java.io.*;
import java.text.SimpleDateFormat;
import java.util.*;
import org.json.JSONObject;

// Skema sama dengan versi macOS agar file backup bisa saling dipakai.
final class Db {
    private final File file;
    private SQLiteDatabase db;

    Db(Context context) {
        file = context.getDatabasePath("civitas.db");
        file.getParentFile().mkdirs();
        open();
    }

    private void open() {
        db = SQLiteDatabase.openOrCreateDatabase(file, null);
        db.disableWriteAheadLogging();
        createPeople("civitas");
        arrangeColumns();
        db.setForeignKeyConstraintsEnabled(true);
        db.execSQL("CREATE UNIQUE INDEX IF NOT EXISTS idx_civitas_npm_unique ON civitas(npm) WHERE TRIM(npm) != ''");
        for (String t : new String[]{"emails", "addresses"})
            db.execSQL("CREATE TABLE IF NOT EXISTS " + t + " (id INTEGER PRIMARY KEY AUTOINCREMENT,"
                    + "person_id INTEGER NOT NULL, label TEXT NOT NULL DEFAULT '', address TEXT NOT NULL,"
                    + "FOREIGN KEY (person_id) REFERENCES civitas(id) ON DELETE CASCADE)");
        for (String t : new String[]{"emails", "addresses"})
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_" + t + "_person ON " + t + "(person_id)");
        createPhotos();
    }

    private void createPeople(String table) {
        StringBuilder cols = new StringBuilder();
        for (String k : Core.KEYS) cols.append(k).append(" TEXT NOT NULL DEFAULT '',");
        db.execSQL("CREATE TABLE IF NOT EXISTS " + table + " (id INTEGER PRIMARY KEY AUTOINCREMENT," + cols
                + "photo_path TEXT NOT NULL DEFAULT '', extra_data TEXT NOT NULL DEFAULT '{}',"
                + "created_at TEXT NOT NULL, updated_at TEXT NOT NULL)");
    }

    // Versi macOS membaca kolom menurut urutan, jadi photo_path harus tepat sebelum extra_data.
    private void arrangeColumns() {
        List<String> columns = new ArrayList<>();
        try (Cursor c = db.rawQuery("PRAGMA table_info(civitas)", null)) {
            while (c.moveToNext()) columns.add(c.getString(1));
        }
        if (columns.indexOf("photo_path") == Core.KEYS.length + 1) return;
        String kept = "id," + TextUtils.join(",", Core.KEYS) + ",extra_data,created_at,updated_at";
        if (columns.contains("photo_path")) kept += ",photo_path";
        db.beginTransaction();
        try {
            createPeople("civitas_baru");
            db.execSQL("INSERT INTO civitas_baru (" + kept + ") SELECT " + kept + " FROM civitas");
            db.execSQL("DROP TABLE civitas");
            db.execSQL("ALTER TABLE civitas_baru RENAME TO civitas");
            db.setTransactionSuccessful();
        } finally {
            db.endTransaction();
        }
    }

    private void createPhotos() {
        db.execSQL("CREATE TABLE IF NOT EXISTS photos (person_id INTEGER PRIMARY KEY, data BLOB NOT NULL,"
                + "FOREIGN KEY (person_id) REFERENCES civitas(id) ON DELETE CASCADE)");
    }

    byte[] photo(long id) {
        try (Cursor c = db.rawQuery("SELECT data FROM photos WHERE person_id=" + id, null)) {
            return c.moveToFirst() ? c.getBlob(0) : null;
        }
    }

    Set<Long> photoIds() {
        Set<Long> ids = new HashSet<>();
        try (Cursor c = db.rawQuery("SELECT person_id FROM photos", null)) {
            while (c.moveToNext()) ids.add(c.getLong(0));
        }
        return ids;
    }

    int count() {
        try (Cursor c = db.rawQuery("SELECT COUNT(*) FROM civitas", null)) {
            return c.moveToFirst() ? c.getInt(0) : 0;
        }
    }

    void begin() { db.beginTransaction(); }
    void commit() { db.setTransactionSuccessful(); }
    void end() { db.endTransaction(); }

    void save(Core.Person p) throws Exception {
        Core.validate(p);
        Core.Person other = byNpm(p.get("npm"));
        if (other != null && other.id != p.id)
            throw new IllegalArgumentException("NPM/NIP sudah terdaftar atas nama " + other.get("nama") + ".");
        ContentValues v = new ContentValues();
        for (String k : Core.KEYS) v.put(k, p.get(k));
        v.put("extra_data", new JSONObject(p.extra).toString());
        String now = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(new Date());
        v.put("updated_at", now);
        db.beginTransaction();
        try {
            long id = p.id;
            if (id == 0) {
                v.put("created_at", now);
                id = db.insertOrThrow("civitas", null, v);
            } else db.update("civitas", v, "id=" + id, null);
            saveList("emails", id, p.emails);
            saveList("addresses", id, p.addresses);
            if (p.photoChanged) db.delete("photos", "person_id=" + id, null);
            if (p.photoChanged && p.photo != null) {
                ContentValues photo = new ContentValues();
                photo.put("person_id", id);
                photo.put("data", p.photo);
                db.insertOrThrow("photos", null, photo);
            }
            db.setTransactionSuccessful();
        } finally {
            db.endTransaction();
        }
    }

    private void saveList(String table, long person, String lines) {
        db.delete(table, "person_id=" + person, null);
        for (String line : lines.split("\n")) {
            String[] part = Core.label(line);
            String label = part[0], value = part[1];
            if (value.isEmpty()) continue;
            ContentValues v = new ContentValues();
            v.put("person_id", person);
            v.put("label", label);
            v.put("address", value);
            db.insertOrThrow(table, null, v);
        }
    }

    private Map<Long, String> readLists(String table) {
        Map<Long, StringBuilder> found = new HashMap<>();
        try (Cursor c = db.rawQuery("SELECT person_id, label, address FROM " + table + " ORDER BY id", null)) {
            while (c.moveToNext()) {
                StringBuilder s = found.get(c.getLong(0));
                if (s == null) found.put(c.getLong(0), s = new StringBuilder());
                else s.append('\n');
                if (!c.getString(1).isEmpty()) s.append(c.getString(1)).append(": ");
                s.append(c.getString(2));
            }
        }
        Map<Long, String> lists = new HashMap<>();
        for (Map.Entry<Long, StringBuilder> e : found.entrySet()) lists.put(e.getKey(), e.getValue().toString());
        return lists;
    }

    List<Core.Person> query(String where, String order, String... args) {
        List<Core.Person> list = new ArrayList<>();
        try (Cursor c = db.rawQuery("SELECT * FROM civitas c " + where + " ORDER BY " + order, args)) {
            while (c.moveToNext()) {
                Core.Person p = new Core.Person();
                p.id = c.getLong(c.getColumnIndexOrThrow("id"));
                for (String k : Core.KEYS) p.set(k, c.getString(c.getColumnIndexOrThrow(k)));
                try {
                    JSONObject j = new JSONObject(c.getString(c.getColumnIndexOrThrow("extra_data")));
                    for (Iterator<String> i = j.keys(); i.hasNext(); ) {
                        String k = i.next();
                        p.extra.put(k, j.optString(k));
                    }
                } catch (org.json.JSONException ignored) { }
                list.add(p);
            }
        }

        Map<Long, String> emails = readLists("emails"), addresses = readLists("addresses");
        for (Core.Person p : list) {
            if (emails.containsKey(p.id)) p.emails = emails.get(p.id);
            if (addresses.containsKey(p.id)) p.addresses = addresses.get(p.id);
        }
        return list;
    }

    Core.Person byNpm(String npm) {
        if (npm.isEmpty()) return null;
        List<Core.Person> l = query("WHERE npm=?", "id", npm);
        return l.isEmpty() ? null : l.get(0);
    }

    List<Core.Person> search(String q, String peran, String prodi, String angkatan, String order) {
        List<String> where = new ArrayList<>(), args = new ArrayList<>();
        if (!q.trim().isEmpty()) {
            StringBuilder any = new StringBuilder("(extra_data LIKE ?");
            for (String k : Core.KEYS) any.append(" OR ").append(k).append(" LIKE ?");
            for (String t : new String[]{"emails", "addresses"})
                any.append(" OR EXISTS (SELECT 1 FROM ").append(t).append(" x WHERE x.person_id=c.id AND x.address LIKE ?)");
            where.add(any.append(')').toString());
            for (int i = 0; i < Core.KEYS.length + 3; i++) args.add("%" + q.trim() + "%");
        }
        String[][] filters = {{"peran", peran}, {"prodi", prodi}, {"angkatan", angkatan}};
        for (String[] f : filters)
            if (!f[1].isEmpty()) { where.add(f[0] + "=?"); args.add(f[1]); }
        String sql = where.isEmpty() ? "" : "WHERE " + TextUtils.join(" AND ", where);
        return query(sql, order, args.toArray(new String[0]));
    }

    List<String> distinct(String column) {
        List<String> l = new ArrayList<>();
        try (Cursor c = db.rawQuery("SELECT DISTINCT " + column + " FROM civitas WHERE " + column + "!='' ORDER BY 1", null)) {
            while (c.moveToNext()) l.add(c.getString(0));
        }
        return l;
    }

    String stats() {
        StringBuilder s = new StringBuilder();
        String[][] groups = {{"Peran", "peran"}, {"Program Studi", "prodi"}, {"Angkatan", "angkatan"}};
        for (String[] g : groups) {
            s.append(g[0]).append('\n');
            try (Cursor c = db.rawQuery("SELECT CASE WHEN " + g[1] + "='' THEN '(Belum diisi)' ELSE " + g[1]
                    + " END, COUNT(*) FROM civitas GROUP BY 1 ORDER BY 2 DESC, 1", null)) {
                while (c.moveToNext()) s.append("   ").append(c.getString(0)).append(": ").append(c.getInt(1)).append('\n');
            }
            s.append('\n');
        }
        return s.toString().trim();
    }

    void delete(long id) { db.delete("civitas", "id=" + id, null); }

    byte[] backup() throws IOException {
        try (InputStream in = new FileInputStream(file)) { return Core.readAll(in); }
    }

    private static void require(SQLiteDatabase probe, String sql) {
        try (Cursor c = probe.rawQuery(sql, null)) { c.getCount(); }
    }

    void restore(byte[] data) throws Exception {
        File temp = new File(file.getParentFile(), "restore.tmp");
        try (OutputStream out = new FileOutputStream(temp)) { out.write(data); }
        try (SQLiteDatabase probe = SQLiteDatabase.openDatabase(temp.getPath(), null,
                SQLiteDatabase.OPEN_READONLY, new DatabaseErrorHandler() {
            public void onCorruption(SQLiteDatabase broken) { }
        })) {
            require(probe, "SELECT id," + TextUtils.join(",", Core.KEYS)
                    + ",extra_data,created_at,updated_at FROM civitas LIMIT 1");
            require(probe, "SELECT id,person_id,label,address FROM emails LIMIT 1");
            require(probe, "SELECT id,person_id,label,address FROM addresses LIMIT 1");
            try (Cursor c = probe.rawQuery("PRAGMA quick_check", null)) {
                if (!c.moveToFirst() || !"ok".equals(c.getString(0))) throw new IOException();
            }
        } catch (Exception e) {
            temp.delete();
            throw new IOException("File ini bukan backup Database Civitas UPN yang lengkap, atau sudah rusak.");
        }
        db.close();
        boolean ok = temp.renameTo(file);
        open();
        if (!ok) throw new IOException("Gagal mengganti database.");
    }
}
