package id.pribadi.civitas;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.PendingIntent;
import android.content.DialogInterface;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.widget.Toast;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import org.json.JSONArray;
import org.json.JSONObject;

// Pembaruan dari rilis GitHub. Tanpa internet, pengecekan otomatis diam saja dan aplikasi tetap jalan.
final class Update {
    private static final String RELEASES = "https://api.github.com/repos/galuhgarner/database-civitas-upn/releases";
    private static final String TAG = "android-v";
    private static final long DAY = 24L * 60 * 60 * 1000;

    private final Activity activity;
    private final SharedPreferences prefs;
    private boolean busy;

    Update(Activity activity) {
        this.activity = activity;
        prefs = activity.getSharedPreferences("pembaruan", Activity.MODE_PRIVATE);
    }

    String version() {
        try {
            return activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0).versionName;
        } catch (Exception e) {
            return "";
        }
    }

    // manual: diminta lewat menu, jadi hasil dan kegagalan ditampilkan.
    void check(final boolean manual) {
        if (busy || !manual && System.currentTimeMillis() - prefs.getLong("cek", 0) < DAY) return;
        busy = true;
        if (manual) toast("Memeriksa pembaruan...");
        new Thread(new Runnable() { public void run() {
            String found = null, link = null, error = null;
            try {
                ByteArrayOutputStream body = new ByteArrayOutputStream();
                copy(open(RELEASES), body);
                JSONArray releases = new JSONArray(body.toString("UTF-8"));
                String newest = version();
                for (int i = 0; i < releases.length(); i++) {
                    JSONObject release = releases.getJSONObject(i);
                    String tag = release.optString("tag_name");
                    if (release.optBoolean("draft") || !tag.startsWith(TAG)
                            || !Core.newer(tag.substring(TAG.length()), newest)) continue;
                    JSONArray assets = release.getJSONArray("assets");
                    for (int a = 0; a < assets.length(); a++) {
                        JSONObject asset = assets.getJSONObject(a);
                        if (!asset.optString("name").endsWith(".apk")) continue;
                        newest = found = tag.substring(TAG.length());
                        link = asset.getString("browser_download_url");
                    }
                }
                prefs.edit().putLong("cek", System.currentTimeMillis()).apply();
            } catch (Exception e) {
                error = "Tidak bisa memeriksa pembaruan. Pastikan internet aktif.";
            }
            final String version = found, url = link, failure = error;
            activity.runOnUiThread(new Runnable() { public void run() {
                busy = false;
                if (activity.isFinishing() || activity.isDestroyed()) return;
                if (version != null) offer(version, url);
                else if (manual) toast(failure != null ? failure : "Aplikasi sudah versi terbaru");
            } });
        } }).start();
    }

    private void offer(String version, final String url) {
        new AlertDialog.Builder(activity).setTitle("Versi " + version + " tersedia")
                .setMessage("Data Anda tetap tersimpan setelah pembaruan.")
                .setNegativeButton("Nanti", null)
                .setPositiveButton("Perbarui", new DialogInterface.OnClickListener() {
                    public void onClick(DialogInterface d, int w) { install(url); }
                }).show();
    }

    private void install(final String url) {
        if (busy) return;
        busy = true;
        toast("Mengunduh pembaruan...");
        new Thread(new Runnable() { public void run() {
            File file = new File(activity.getCacheDir(), "pembaruan.apk");
            String error = null;
            try {
                try (OutputStream out = new FileOutputStream(file)) { copy(open(url), out); }
                PackageInfo info = activity.getPackageManager().getPackageArchiveInfo(file.getPath(), 0);
                if (info == null || !activity.getPackageName().equals(info.packageName)) throw new IOException();
                submit(file);
            } catch (Exception e) {
                error = "Pembaruan gagal diunduh. Coba lagi nanti.";
            }
            file.delete();
            final String failure = error;
            activity.runOnUiThread(new Runnable() { public void run() {
                busy = false;
                if (failure != null) toast(failure);
            } });
        } }).start();
    }

    // Android sendiri yang menampilkan konfirmasi dan menolak APK dengan tanda tangan berbeda.
    private void submit(File file) throws IOException {
        PackageInstaller installer = activity.getPackageManager().getPackageInstaller();
        int id = installer.createSession(
                new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL));
        try (PackageInstaller.Session session = installer.openSession(id)) {
            try (OutputStream out = session.openWrite("apk", 0, file.length())) {
                copy(new FileInputStream(file), out);
                session.fsync(out);
            }
            int mutable = 0x02000000; // PendingIntent.FLAG_MUTABLE
            session.commit(PendingIntent.getBroadcast(activity, id, new Intent(activity, UpdateReceiver.class),
                    PendingIntent.FLAG_UPDATE_CURRENT | mutable).getIntentSender());
        }
    }

    private static InputStream open(String url) throws IOException {
        HttpURLConnection connection = (HttpURLConnection) new URL(url).openConnection();
        connection.setConnectTimeout(10000);
        connection.setReadTimeout(20000);
        connection.setRequestProperty("User-Agent", "CivitasUPN");
        if (connection.getResponseCode() != 200) throw new IOException("HTTP " + connection.getResponseCode());
        return connection.getInputStream();
    }

    private static void copy(InputStream from, OutputStream to) throws IOException {
        try (InputStream in = from) {
            byte[] buffer = new byte[16384];
            long total = 0;
            for (int n; (n = in.read(buffer)) > 0; ) {
                if ((total += n) > 50L * 1024 * 1024) throw new IOException("Terlalu besar");
                to.write(buffer, 0, n);
            }
        }
    }

    private void toast(String message) {
        Toast.makeText(activity, message, Toast.LENGTH_LONG).show();
    }
}
