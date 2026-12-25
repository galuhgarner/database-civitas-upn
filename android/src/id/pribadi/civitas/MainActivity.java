package id.pribadi.civitas;

import android.app.*;
import android.content.*;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.InsetDrawable;
import android.os.Handler;
import android.util.LruCache;
import android.net.Uri;
import android.os.Bundle;
import android.text.Editable;
import android.text.InputType;
import android.text.TextWatcher;
import android.view.*;
import android.view.inputmethod.InputMethodManager;
import android.widget.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

public class MainActivity extends Activity {
    private static final int OPEN_IMPORT = 1, OPEN_RESTORE = 2, SAVE = 3, PHOTO = 4, FOLDER = 5;
    private Backup backup;
    private Update update;
    private boolean savingBackup;
    private TextView reminder;
    private LinearLayout empty;
    private long photoFor;
    private static final String[] PERAN = {"Semua peran", "Mahasiswa", "Dosen"};
    private static final String[] SORT = {"Nama", "NPM", "Angkatan", "Prodi", "Terbaru"};
    private static final String[] ORDER = {"nama COLLATE NOCASE", "npm", "angkatan", "prodi COLLATE NOCASE", "updated_at DESC"};

    private Db db;
    private final List<Core.Person> people = new ArrayList<>();
    private final List<TextView> roleChips = new ArrayList<>();
    private final Set<Long> selected = new LinkedHashSet<>();
    private final Set<Long> withPhoto = new HashSet<>();
    private final LruCache<Long, Bitmap> thumbs = new LruCache<>(150);
    private final Handler typing = new Handler();
    private LinearLayout titleBar, selectBar, selectActions;
    private TextView selectTitle, clearFilter;
    private ImageView filterButton, add;
    private BaseAdapter adapter;
    private ListView list;
    private EditText search;
    private TextView info;
    private String peran = "", prodi = "", angkatan = "";
    private int sort = 0;
    private boolean compact = false;
    private byte[] pending;

    private static final String[] THEMES = {"Terang", "Gelap"};

    // Pilihan tema berlaku sampai aplikasi ditutup: 0 ikut HP, 1 terang, 2 gelap.
    private static int theme;

    @Override protected void attachBaseContext(Context base) {
        if (theme != 0) {
            Configuration config = new Configuration(base.getResources().getConfiguration());
            config.uiMode = (config.uiMode & ~Configuration.UI_MODE_NIGHT_MASK)
                    | (theme == 2 ? Configuration.UI_MODE_NIGHT_YES : Configuration.UI_MODE_NIGHT_NO);
            base = base.createConfigurationContext(config);
        }
        super.attachBaseContext(base);
    }

    private void themeSheet() {
        String[] items = THEMES.clone();
        int now = Ui.dark ? 1 : 0;
        items[now] = "✓  " + items[now];
        menu("Tema", items, new Choice() {
            public void pick(int i) {
                theme = i + 1;
                recreate();
            }
        });
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (state == null && theme != 0) {
            theme = 0;
            finish();
            startActivity(getIntent());
            return;
        }
        if (state != null && theme == 0 && state.getInt("theme") != 0) {
            theme = state.getInt("theme");
            recreate();
        }
        Ui.theme((getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
                == Configuration.UI_MODE_NIGHT_YES);
        db = new Db(this);
        backup = new Backup(this);
        update = new Update(this);
        if (state != null) photoFor = state.getLong("photoFor");

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.SURFACE);

        titleBar = bar();
        ImageView logo = new ImageView(this);
        logo.setImageResource(R.drawable.logo);
        titleBar.addView(logo, Ui.margins(this, dp(40), dp(40), 0, 0, 0, 0));
        LinearLayout titles = new LinearLayout(this);
        titles.setOrientation(LinearLayout.VERTICAL);
        titles.addView(Ui.text(this, "Civitas UPN", 19, Ui.WHITE, true));
        info = Ui.text(this, "", 13, 0xFFC5E2D4, false);
        titles.addView(info);
        titleBar.addView(titles, new LinearLayout.LayoutParams(0, -2, 1));
        ((LinearLayout.LayoutParams) titles.getLayoutParams()).leftMargin = dp(12);
        tool(titleBar, R.drawable.ic_select, "Pilih data", new Runnable() { public void run() { select(0); } });
        filterButton = tool(titleBar, R.drawable.ic_filter, "Filter dan urutkan", new Runnable() { public void run() { filterSheet(); } });
        tool(titleBar, R.drawable.ic_more, "Menu lainnya", new Runnable() { public void run() { moreSheet(); } });

        selectBar = bar();
        tool(selectBar, R.drawable.ic_close, "Selesai memilih", new Runnable() { public void run() { endSelection(); } });
        selectTitle = Ui.text(this, "", 18, Ui.WHITE, true);
        selectTitle.setPadding(dp(10), 0, 0, 0);
        selectBar.addView(selectTitle, new LinearLayout.LayoutParams(0, -2, 1));
        TextView all = Ui.pill(this, "Pilih semua", Ui.WHITE, Ui.GREEN);
        all.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                for (Core.Person p : people) selected.add(p.id);
                refreshSelection();
            }
        });
        selectBar.addView(all);
        selectBar.setVisibility(View.GONE);
        titleBar.setBackgroundColor(Ui.HEADER);
        selectBar.setBackgroundColor(Ui.HEADER);
        for (LinearLayout b : new LinearLayout[]{titleBar, selectBar})
            for (int i = 0; i < b.getChildCount(); i++)
                if (b.getChildAt(i) != logo && b.getChildAt(i) instanceof ImageView)
                    ((ImageView) b.getChildAt(i)).setColorFilter(Ui.WHITE);
        root.addView(titleBar);
        root.addView(selectBar);

        search = field("Cari nama, NPM, prodi, tag", "");
        search.setBackground(Ui.box(this, Ui.SURFACE, 26));
        search.setCompoundDrawablesWithIntrinsicBounds(R.drawable.ic_search, 0, 0, 0);
        search.setCompoundDrawablePadding(dp(8));
        search.setPadding(dp(14), dp(11), dp(14), dp(11));
        search.setTextSize(15);
        final Runnable find = new Runnable() { public void run() { reload(); } };
        search.addTextChangedListener(new TextWatcher() {
            public void beforeTextChanged(CharSequence s, int a, int b, int c) { }
            public void onTextChanged(CharSequence s, int a, int b, int c) {
                typing.removeCallbacks(find);
                typing.postDelayed(find, 250);
            }
            public void afterTextChanged(Editable s) { }
        });
        LinearLayout band = new LinearLayout(this);
        band.setBackgroundColor(Ui.HEADER);
        band.addView(search, Ui.margins(this, -1, -2, 16, 2, 16, 14));
        root.addView(band);

        LinearLayout segments = new LinearLayout(this);
        segments.setBackground(Ui.box(this, Ui.BG, 12));
        segments.setPadding(dp(3), dp(3), dp(3), dp(3));
        for (int i = 0; i < PERAN.length; i++) {
            final int index = i;
            TextView chip = Ui.text(this, i == 0 ? "Semua" : PERAN[i], 14, Ui.MUTED, true);
            chip.setGravity(Gravity.CENTER);
            chip.setSingleLine(true);
            chip.setPadding(0, dp(7), 0, dp(7));
            chip.setOnClickListener(new View.OnClickListener() {
                public void onClick(View v) {
                    peran = index == 0 ? "" : PERAN[index];
                    styleChips();
                    reload();
                }
            });
            roleChips.add(chip);
            segments.addView(chip, new LinearLayout.LayoutParams(0, -2, 1));
        }
        styleChips();
        root.addView(segments, Ui.margins(this, -1, -2, 16, 10, 16, 8));

        clearFilter = Ui.text(this, "", 13, Ui.ACCENT, true);
        clearFilter.setPadding(dp(18), dp(4), dp(18), dp(8));
        clearFilter.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                prodi = angkatan = "";
                reload();
            }
        });
        root.addView(clearFilter);

        reminder = Ui.text(this, "", 13, Ui.dark ? 0xFFFFE27A : 0xFF6B5200, true);
        reminder.setBackground(Ui.touch(Ui.box(this, Ui.dark ? 0xFF3A3310 : 0xFFFFF5C2, 12)));
        reminder.setPadding(dp(14), dp(10), dp(14), dp(10));
        reminder.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { backupSheet(); }
        });
        root.addView(reminder, Ui.margins(this, -1, -2, 16, 0, 16, 6));

        list = new ListView(this);
        adapter = new BaseAdapter() {
            public int getCount() { return people.size(); }
            public Object getItem(int i) { return people.get(i); }
            public long getItemId(int i) { return people.get(i).id; }
            public View getView(int i, View old, ViewGroup parent) { return row(people.get(i), (LinearLayout) old); }
        };
        list.setAdapter(adapter);
        list.setDivider(new InsetDrawable(new ColorDrawable(Ui.LINE), dp(68), 0, 0, 0));
        list.setDividerHeight(Math.max(1, dp(1) / 2));
        list.setClipToPadding(false);
        list.setPadding(0, 0, 0, dp(88));
        list.setOnItemClickListener(new AdapterView.OnItemClickListener() {
            public void onItemClick(AdapterView<?> a, View v, int i, long id) {
                if (selecting()) select(people.get(i).id); else detail(people.get(i));
            }
        });
        list.setOnItemLongClickListener(new AdapterView.OnItemLongClickListener() {
            public boolean onItemLongClick(AdapterView<?> a, View v, int i, long id) {
                select(people.get(i).id);
                return true;
            }
        });
        empty = new LinearLayout(this);
        empty.setOrientation(LinearLayout.VERTICAL);
        empty.setGravity(Gravity.CENTER_HORIZONTAL);
        empty.setPadding(dp(32), dp(24), dp(32), dp(96));
        ScrollView emptyScroll = scroll(empty);
        FrameLayout content = new FrameLayout(this);
        content.addView(list);
        content.addView(emptyScroll);
        root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1));

        selectActions = new LinearLayout(this);
        selectActions.setPadding(dp(12), dp(10), dp(12), dp(12));
        selectActions.setElevation(dp(8));
        selectActions.setBackgroundColor(Ui.SURFACE);
        action(selectActions, "Hapus", new Runnable() { public void run() { deleteSelected(); } });
        action(selectActions, "Edit massal", new Runnable() {
            public void run() {
                List<Core.Person> chosen = chosen();
                if (chosen.isEmpty()) { toast("Pilih data terlebih dahulu"); return; }
                bulkEdit(chosen);
                endSelection();
            }
        });
        selectActions.setVisibility(View.GONE);
        root.addView(selectActions);

        add = Ui.icon(this, R.drawable.ic_add, "Tambah data");
        add.setBackground(Ui.touch(Ui.box(this, Ui.YELLOW, 18)));
        add.setElevation(dp(6));
        add.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { form(new Core.Person()); }
        });
        FrameLayout screen = new FrameLayout(this);
        screen.addView(root);
        FrameLayout.LayoutParams corner = new FrameLayout.LayoutParams(dp(58), dp(58), Gravity.BOTTOM | Gravity.END);
        corner.setMargins(0, 0, dp(18), dp(22));
        screen.addView(add, corner);
        setContentView(screen);
        noAutofill(screen);
        reload();
        if (state == null) {
            handle(getIntent());
            update.check(false);
        }
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        handle(intent);
    }

    private void handle(Intent intent) {
        if ("tambah".equals(intent.getAction())) form(new Core.Person());
        else if ("cari".equals(intent.getAction())) {
            if (selecting()) endSelection();
            search.requestFocus();
            search.postDelayed(new Runnable() {
                public void run() {
                    ((InputMethodManager) getSystemService(INPUT_METHOD_SERVICE))
                            .showSoftInput(search, InputMethodManager.SHOW_IMPLICIT);
                }
            }, 300);
        }
    }

    @Override protected void onStop() {
        super.onStop();
        backup.runIfChanged(db);
    }

    private void showState() {
        int total = db.count();
        reminder.setText(backup.failed() ? "Cadangan otomatis gagal. Ketuk untuk memilih folder lagi."
                : "Data belum dicadangkan minggu ini. Ketuk untuk mengamankan.");
        reminder.setVisibility(total > 0 && (backup.failed() || backup.overdue()) ? View.VISIBLE : View.GONE);
        ((View) empty.getParent()).setVisibility(people.isEmpty() ? View.VISIBLE : View.GONE);
        if (!people.isEmpty()) return;
        empty.removeAllViews();
        TextView title = Ui.text(this, total == 0 ? "Selamat Datang" : "Tidak Ditemukan", 20, Ui.TEXT, true);
        title.setGravity(Gravity.CENTER);
        title.setPadding(0, dp(56), 0, dp(6));
        empty.addView(title);
        TextView hint = Ui.text(this, total == 0 ? "Simpan data mahasiswa dan dosen, lalu salin kapan saja dengan sekali ketuk."
                : "Coba kata kunci lain atau hapus filter.", 14, Ui.MUTED, false);
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(0, 0, 0, dp(16));
        empty.addView(hint);
        if (total == 0) {
            choice("Tambah data pertama", true, new Runnable() { public void run() { form(new Core.Person()); } });
            choice("Impor file CSV / Excel", false, new Runnable() { public void run() { open(OPEN_IMPORT); } });
            choice("Pulihkan dari cadangan", false, new Runnable() { public void run() { open(OPEN_RESTORE); } });
        } else {
            choice("Tampilkan semua data", false, new Runnable() {
                public void run() {
                    peran = prodi = angkatan = "";
                    search.setText("");
                    styleChips();
                    reload();
                }
            });
        }
    }

    private void choice(String title, boolean main, final Runnable run) {
        TextView t = Ui.pill(this, title, main ? Ui.GREEN : Ui.GREEN_SOFT, main ? Ui.WHITE : Ui.ACCENT);
        t.setPadding(dp(16), dp(13), dp(16), dp(13));
        t.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { run.run(); } });
        empty.addView(t, Ui.margins(this, -1, -2, 0, 5, 0, 5));
    }

    private void backupSheet() {
        final boolean on = backup.enabled();
        menu("Cadangan", on ? new String[]{"Cadangkan sekarang", "Ganti folder otomatis", "Matikan cadangan otomatis"}
                : new String[]{"Aktifkan cadangan otomatis (pilih folder)", "Simpan cadangan sekali"}, new Choice() {
            public void pick(int i) {
                if (on && i == 0) {
                    toast(backup.run(db) ? "Cadangan tersimpan" : "Gagal. Pilih folder lagi.");
                    reload();
                } else if (on && i == 2) {
                    backup.disable();
                    reload();
                } else if (on || i == 0) {
                    startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), FOLDER);
                } else manualBackup();
            }
        });
    }

    private void manualBackup() {
        try {
            save("civitas_backup.db", db.backup());
            savingBackup = true;
        } catch (Exception e) { error(e); }
    }

    private LinearLayout bar() {
        LinearLayout b = new LinearLayout(this);
        b.setGravity(Gravity.CENTER_VERTICAL);
        b.setPadding(dp(16), dp(8), dp(8), dp(8));
        b.setMinimumHeight(dp(64));
        return b;
    }

    private ImageView tool(LinearLayout bar, int icon, String description, final Runnable run) {
        ImageView v = Ui.icon(this, icon, description);
        v.setOnClickListener(new View.OnClickListener() { public void onClick(View x) { run.run(); } });
        bar.addView(v, new LinearLayout.LayoutParams(dp(44), dp(44)));
        return v;
    }

    private void styleChips() {
        for (int i = 0; i < roleChips.size(); i++) {
            boolean on = peran.equals(i == 0 ? "" : PERAN[i]);
            roleChips.get(i).setBackground(Ui.touch(Ui.box(this, on ? Ui.GREEN : Ui.BG, 10)));
            roleChips.get(i).setTextColor(on ? Ui.WHITE : Ui.MUTED);
        }
    }

    private void reload() {
        if (adapter == null) return;
        people.clear();
        people.addAll(db.search(search.getText().toString(), peran, prodi, angkatan, ORDER[sort]));
        withPhoto.clear();
        withPhoto.addAll(db.photoIds());
        info.setText(people.size() + " data");
        String filter = (prodi.isEmpty() ? "" : prodi + "  ") + (angkatan.isEmpty() ? "" : "Angkatan " + angkatan + "  ");
        clearFilter.setText(filter + "✕ Hapus filter");
        clearFilter.setVisibility(filter.isEmpty() ? View.GONE : View.VISIBLE);
        filterButton.setBackground(Ui.touch(Ui.box(this, filter.isEmpty() ? 0x00FFFFFF : 0x40FFFFFF, 22)));
        if (selecting()) {
            Set<Long> visible = new HashSet<>();
            for (Core.Person p : people) visible.add(p.id);
            selected.retainAll(visible);
            refreshSelection();
        } else adapter.notifyDataSetChanged();
        showState();
    }

    private View row(final Core.Person p, LinearLayout row) {
        if (row == null) {
            row = new LinearLayout(this);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.addView(new FrameLayout(this), new LinearLayout.LayoutParams(dp(40), dp(40)));
            LinearLayout middle = new LinearLayout(this);
            middle.setOrientation(LinearLayout.VERTICAL);
            middle.setPadding(dp(12), 0, dp(4), 0);
            middle.addView(Ui.text(this, "", 16, Ui.TEXT, true));
            middle.addView(Ui.text(this, "", 13, Ui.MUTED, false));
            row.addView(middle, new LinearLayout.LayoutParams(0, -2, 1));
            ImageView copy = Ui.icon(this, R.drawable.ic_copy, "Salin");
            copy.setFocusable(false);
            row.addView(copy, new LinearLayout.LayoutParams(dp(44), dp(44)));
        }
        boolean checked = selected.contains(p.id);
        row.setPadding(dp(16), dp(compact ? 4 : 10), dp(8), dp(compact ? 4 : 10));
        row.setBackgroundColor(checked ? Ui.GREEN_SOFT : Ui.SURFACE);

        FrameLayout picture = (FrameLayout) row.getChildAt(0);
        picture.removeAllViews();
        picture.setVisibility(compact && !selecting() ? View.GONE : View.VISIBLE);
        if (checked) {
            TextView tick = Ui.text(this, "✓", 18, Ui.WHITE, true);
            tick.setGravity(Gravity.CENTER);
            tick.setBackground(Ui.box(this, Ui.GREEN, 20));
            picture.addView(tick, new FrameLayout.LayoutParams(-1, -1));
        } else {
            Bitmap thumb = thumbs.get(p.id);
            if (thumb == null && withPhoto.contains(p.id)) {
                thumb = Ui.circle(db.photo(p.id), dp(40));
                if (thumb != null) thumbs.put(p.id, thumb);
            }
            picture.addView(thumb != null ? Ui.image(this, thumb)
                    : Ui.avatar(this, p.get("nama"), p.get("jenis_kelamin"), 40));
        }

        LinearLayout middle = (LinearLayout) row.getChildAt(1);
        ((TextView) middle.getChildAt(0)).setText(p.get("nama"));
        TextView sub = (TextView) middle.getChildAt(1);
        String npm = p.get("npm");
        sub.setText((npm.isEmpty() ? p.get("peran") : npm) + (p.get("prodi").isEmpty() ? "" : " • " + p.get("prodi")));
        sub.setVisibility(compact ? View.GONE : View.VISIBLE);

        View copy = row.getChildAt(2);
        copy.setVisibility(selecting() ? View.INVISIBLE : View.VISIBLE);
        copy.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                menu(p.get("nama"), new String[]{"Salin nama", p.isDosen() ? "Salin NIP" : "Salin NPM", "Salin semua data"}, new Choice() {
                    public void pick(int i) { copy(i == 0 ? p.get("nama") : i == 1 ? p.get("npm") : p.summary()); }
                });
            }
        });
        return row;
    }

    private boolean selecting() { return selectBar.getVisibility() == View.VISIBLE; }

    private void select(long id) {
        if (id != 0 && !selected.remove(id)) selected.add(id);
        titleBar.setVisibility(View.GONE);
        selectBar.setVisibility(View.VISIBLE);
        selectActions.setVisibility(View.VISIBLE);
        add.setVisibility(View.GONE);
        list.setPadding(0, 0, 0, 0);
        refreshSelection();
    }

    private void refreshSelection() {
        selectTitle.setText(selected.size() + " dipilih");
        adapter.notifyDataSetChanged();
    }

    private void endSelection() {
        selected.clear();
        titleBar.setVisibility(View.VISIBLE);
        selectBar.setVisibility(View.GONE);
        selectActions.setVisibility(View.GONE);
        add.setVisibility(View.VISIBLE);
        list.setPadding(0, 0, 0, dp(88));
        adapter.notifyDataSetChanged();
    }

    @Override public void onBackPressed() {
        if (selecting()) endSelection(); else super.onBackPressed();
    }

    private List<Core.Person> chosen() {
        List<Core.Person> chosen = new ArrayList<>();
        for (Core.Person p : people) if (selected.contains(p.id)) chosen.add(p);
        return chosen;
    }

    private void deleteSelected() {
        final List<Core.Person> chosen = chosen();
        if (chosen.isEmpty()) { toast("Pilih data terlebih dahulu"); return; }
        confirm("Hapus " + chosen.size() + " data? Tindakan ini tidak dapat dibatalkan.", new Runnable() {
            public void run() {
                for (Core.Person p : chosen) db.delete(p.id);
                endSelection();
                reload();
            }
        });
    }

    private void filterSheet() {
        menu("Tampilan", new String[]{"Program studi" + (prodi.isEmpty() ? "" : ": " + prodi),
                "Angkatan" + (angkatan.isEmpty() ? "" : ": " + angkatan), "Urutkan: " + SORT[sort],
                compact ? "Daftar lengkap" : "Daftar ringkas"}, new Choice() {
            public void pick(int i) {
                if (i == 0) filter("prodi");
                else if (i == 1) filter("angkatan");
                else if (i == 2) menu("Urutkan", SORT, new Choice() { public void pick(int n) { sort = n; reload(); } });
                else { compact = !compact; reload(); }
            }
        });
    }

    private void moreSheet() {
        menu("Data", new String[]{"Tempel teks", "Impor file (CSV / Excel)", "Ekspor data", "Statistik",
                "#Cadangan", "Cadangan" + (backup.enabled() ? " (otomatis aktif)" : ""), "Pulihkan database",
                "#Tampilan", "Tema: " + THEMES[Ui.dark ? 1 : 0],
                "#Aplikasi", "Periksa pembaruan (versi " + update.version() + ")"}, new Choice() {
            public void pick(int i) {
                try {
                    if (i == 0) paste();
                    else if (i == 1) open(OPEN_IMPORT);
                    else if (i == 2) exportSheet();
                    else if (i == 3) message("Statistik", db.stats());
                    else if (i == 5) backupSheet();
                    else if (i == 8) themeSheet();
                    else if (i == 10) update.check(true);
                    else confirm("Semua data di ponsel ini akan diganti dengan isi file cadangan.",
                            new Runnable() { public void run() { open(OPEN_RESTORE); } });
                } catch (Exception e) { error(e); }
            }
        });
    }

    private void exportSheet() {
        final List<Core.Person> everyone = db.query("", ORDER[0]);
        if (everyone.size() == people.size()) { exportFormat(everyone); return; }
        menu("Data mana yang diekspor?", new String[]{"Semua data (" + everyone.size() + ")",
                "Hasil pencarian / filter (" + people.size() + ")"}, new Choice() {
            public void pick(int i) { exportFormat(i == 0 ? everyone : new ArrayList<>(people)); }
        });
    }

    private void exportFormat(final List<Core.Person> data) {
        menu("Format file", new String[]{"Excel (.xlsx), disarankan", "CSV (NPM panjang bisa berubah di Excel)"}, new Choice() {
            public void pick(int i) {
                try {
                    if (i == 0) save("civitas_upn.xlsx", Core.xlsx(Core.table(data)));
                    else save("civitas_upn.csv", Core.csv(Core.table(data)));
                } catch (Exception e) { error(e); }
            }
        });
    }

    private void filter(final String column) {
        final List<String> values = db.distinct(column);
        values.add(0, "Semua");
        menu(column.equals("prodi") ? "Program studi" : "Angkatan", values.toArray(new String[0]), new Choice() { public void pick(int i) {
            String v = i == 0 ? "" : values.get(i);
            if (column.equals("prodi")) prodi = v; else angkatan = v;
            reload();
        } });
    }

    @Override protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        out.putLong("photoFor", photoFor);
        out.putInt("theme", theme);
    }

    private void choosePhoto(final Core.Person p, final Dialog page) {
        final Runnable pickImage = new Runnable() {
            public void run() {
                photoFor = p.id;
                page.dismiss();
                Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
                startActivityForResult(i, PHOTO);
            }
        };
        if (p.photo == null) { pickImage.run(); return; }
        menu("Foto profil", new String[]{"Ganti foto", "Hapus foto"}, new Choice() {
            public void pick(int i) {
                if (i == 0) { pickImage.run(); return; }
                page.dismiss();
                setPhoto(p.id, null);
            }
        });
    }

    private void setPhoto(long id, byte[] photo) {
        try {
            List<Core.Person> found = db.query("WHERE id=?", "id", String.valueOf(id));
            if (found.isEmpty()) return;
            Core.Person p = found.get(0);
            p.photo = photo;
            p.photoChanged = true;
            thumbs.remove(id);
            db.save(p);
            reload();
            detail(p);
        } catch (Exception e) { error(e); }
    }

    private byte[] readPhoto(Uri uri) throws Exception {
        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inJustDecodeBounds = true;
        try (InputStream in = getContentResolver().openInputStream(uri)) { BitmapFactory.decodeStream(in, null, options); }
        options.inJustDecodeBounds = false;
        options.inSampleSize = 1;
        while (Math.min(options.outWidth, options.outHeight) / (options.inSampleSize * 2) >= 384) options.inSampleSize *= 2;
        Bitmap src;
        try (InputStream in = getContentResolver().openInputStream(uri)) { src = BitmapFactory.decodeStream(in, null, options); }
        if (src == null) throw new IOException("File ini bukan gambar.");

        Matrix matrix = new Matrix();
        try (InputStream in = getContentResolver().openInputStream(uri)) {
            Class<?> exif = Class.forName("android.media.ExifInterface");
            Object info = exif.getConstructor(InputStream.class).newInstance(in);
            int turn = (Integer) exif.getMethod("getAttributeInt", String.class, int.class).invoke(info, "Orientation", 1);
            matrix.postRotate(turn == 6 ? 90 : turn == 3 ? 180 : turn == 8 ? 270 : 0);
        } catch (Exception ignored) { }
        int side = Math.min(src.getWidth(), src.getHeight());
        float scale = Math.min(1f, 384f / side);
        matrix.postScale(scale, scale);
        Bitmap out = Bitmap.createBitmap(src, (src.getWidth() - side) / 2, (src.getHeight() - side) / 2,
                side, side, matrix, true);
        ByteArrayOutputStream jpeg = new ByteArrayOutputStream();
        out.compress(Bitmap.CompressFormat.JPEG, 85, jpeg);
        return jpeg.toByteArray();
    }

    private void detail(final Core.Person p) {
        p.photo = db.photo(p.id);
        final Dialog page = new Dialog(this, R.style.Page);
        LinearLayout body = new LinearLayout(this);
        body.setOrientation(LinearLayout.VERTICAL);
        body.setBackgroundColor(Ui.BG);

        LinearLayout head = new LinearLayout(this);
        head.setOrientation(LinearLayout.VERTICAL);
        head.setGravity(Gravity.CENTER_HORIZONTAL);
        head.setBackgroundColor(Ui.HEADER);
        head.setPadding(dp(20), dp(12), dp(20), dp(18));
        TextView close = Ui.text(this, "‹  Kembali", 16, Ui.WHITE, true);
        close.setPadding(0, dp(6), dp(24), dp(6));
        close.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { page.dismiss(); }
        });
        head.addView(close, new LinearLayout.LayoutParams(-1, -2));
        View picture = Ui.avatar(this, p, 96);
        picture.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { choosePhoto(p, page); }
        });
        head.addView(picture);
        TextView change = Ui.text(this, p.photo == null ? "Tambah foto" : "Ganti foto", 13, Ui.YELLOW, true);
        change.setGravity(Gravity.CENTER);
        change.setPadding(0, dp(8), 0, 0);
        change.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { choosePhoto(p, page); }
        });
        head.addView(change);
        TextView name = Ui.text(this, p.get("nama"), 21, Ui.WHITE, true);
        name.setGravity(Gravity.CENTER);
        name.setPadding(0, dp(10), 0, dp(2));
        head.addView(name);
        TextView status = Ui.text(this, p.get("peran"), 14, 0xFFD5EBE0, false);
        status.setGravity(Gravity.CENTER);
        head.addView(status);
        body.addView(head);

        LinearLayout actions = new LinearLayout(this);
        actions.setPadding(dp(8), dp(12), dp(8), 0);
        if (!p.get("no_hp").isEmpty()) action(actions, "WhatsApp", new Runnable() {
            public void run() { view("https://wa.me/" + p.get("no_hp")); }
        });
        if (!p.get("email_upn").isEmpty()) action(actions, "Email", new Runnable() {
            public void run() { view("mailto:" + p.get("email_upn")); }
        });
        action(actions, "Salin semua", new Runnable() {
            public void run() { copy(p.summary()); }
        });
        body.addView(actions);
        TextView tip = Ui.text(this, "Ketuk data untuk menyalin", 12, Ui.MUTED, false);
        tip.setPadding(dp(18), dp(10), dp(18), 0);
        body.addView(tip);

        section(body, "Identitas & Akademik", p, "nama", "npm", "jenis_kelamin", "tanggal_lahir", "prodi", "fakultas", "angkatan");
        LinearLayout contact = section(body, "Kontak", p, "no_hp", "email_upn");
        for (String line : p.emails.split("\n")) labeled(contact, "Email tambahan", line);
        show(contact);
        LinearLayout address = section(body, "Alamat", p);
        for (String line : p.addresses.split("\n")) labeled(address, "Alamat", line);
        show(address);
        section(body, "Sosial Media", p, "sosial_ig", "sosial_tiktok", "sosial_linkedin");
        LinearLayout other = section(body, "Lainnya", p, "tags", "catatan");
        for (Map.Entry<String, String> x : p.extra.entrySet()) item(other, x.getKey(), x.getValue());
        show(other);

        LinearLayout bottom = new LinearLayout(this);
        bottom.setPadding(dp(8), dp(16), dp(8), dp(24));
        action(bottom, "Hapus", new Runnable() {
            public void run() {
                confirm("Hapus " + p.get("nama") + "?", new Runnable() {
                    public void run() {
                        db.delete(p.id);
                        page.dismiss();
                        reload();
                    }
                });
            }
        });
        action(bottom, "Edit data", new Runnable() {
            public void run() {
                page.dismiss();
                form(p);
            }
        });
        body.addView(bottom);

        ScrollView scroll = scroll(body);
        scroll.setBackgroundColor(Ui.BG);
        scroll.setFillViewport(true);
        page.setContentView(scroll);
        page.show();
        page.getWindow().setLayout(-1, -1);
    }

    private void action(LinearLayout bar, String title, final Runnable run) {
        boolean danger = title.equals("Hapus");
        TextView t = Ui.pill(this, title, danger ? (Ui.dark ? 0xFF442321 : 0xFFFBE9E7) : Ui.GREEN,
                danger ? (Ui.dark ? 0xFFFFB4AB : 0xFFB3261E) : Ui.WHITE);
        t.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { run.run(); }
        });
        bar.addView(t, Ui.margins(this, 0, -2, 4, 0, 4, 0));
        ((LinearLayout.LayoutParams) t.getLayoutParams()).weight = 1;
    }

    private LinearLayout section(LinearLayout body, String title, Core.Person p, String... keys) {
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setPadding(dp(16), dp(12), dp(16), dp(6));
        card.setBackground(Ui.box(this, Ui.SURFACE, 14));
        card.addView(Ui.text(this, title, 14, Ui.ACCENT, true));
        for (String k : keys) {
            int i = Arrays.asList(Core.KEYS).indexOf(k);
            item(card, k.equals("npm") ? (p.isDosen() ? "NIP" : "NPM") : Core.LABELS[i], p.get(k));
        }
        body.addView(card, Ui.margins(this, -1, -2, 12, 12, 12, 0));
        show(card);
        return card;
    }

    private void show(LinearLayout card) { card.setVisibility(card.getChildCount() > 1 ? View.VISIBLE : View.GONE); }

    private void labeled(LinearLayout card, String title, String line) {
        String[] part = Core.label(line);
        item(card, part[0].isEmpty() ? title : title + " (" + part[0] + ")", part[1]);
    }

    private void item(LinearLayout card, String title, final String value) {
        if (value.trim().isEmpty()) return;
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.VERTICAL);
        row.setPadding(0, dp(8), 0, dp(8));
        row.setBackground(Ui.touch(Ui.box(this, Ui.SURFACE, 8)));
        row.addView(Ui.text(this, title, 12, Ui.MUTED, false));
        row.addView(Ui.text(this, value, 16, Ui.TEXT, false));
        row.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { copy(value); }
        });
        card.addView(row);
    }

    private void form(Core.Person p) {
        LinearLayout box = column();
        final Map<String, EditText> inputs = new HashMap<>();
        final Map<String, TextView> captions = new HashMap<>();
        Spinner role = spinner(Arrays.asList("Mahasiswa", "Dosen"), p.isDosen() ? 1 : 0);
        Spinner gender = spinner(Arrays.asList("(Kosong)", "Laki-laki", "Perempuan"),
                Math.max(0, Arrays.asList("", "Laki-laki", "Perempuan").indexOf(p.get("jenis_kelamin"))));
        box.addView(label("Peran"));
        box.addView(role);
        box.addView(label("Jenis kelamin"));
        box.addView(gender);
        for (int i = 0; i < Core.KEYS.length; i++) {
            String k = Core.KEYS[i];

            if (k.equals("peran") || k.equals("jenis_kelamin") || k.equals("angkatan")) continue;
            String hint = k.equals("tanggal_lahir") ? "Tanggal lahir"
                    : k.equals("email_upn") ? "Email UPN (mahasiswa otomatis)" : Core.LABELS[i];
            EditText e = k.equals("prodi") || k.equals("fakultas")
                    ? suggest(hint, p.get(k), db.distinct(k)) : field(hint, p.get(k));
            if (k.equals("npm")) e.setInputType(InputType.TYPE_CLASS_NUMBER);
            if (k.equals("no_hp")) e.setInputType(InputType.TYPE_CLASS_PHONE);
            inputs.put(k, e);
            TextView caption = Ui.text(this, hint, 12, Ui.ACCENT, true);
            caption.setPadding(0, dp(10), 0, 0);
            captions.put(k, caption);
            box.addView(caption);
            box.addView(e);
            if (k.equals("tanggal_lahir")) datePicker(e);
        }
        final TextView auto = Ui.text(this, "", 13, Ui.ACCENT, false);
        auto.setPadding(dp(12), dp(10), dp(12), dp(10));
        auto.setBackground(Ui.box(this, Ui.GREEN_SOFT, 10));
        box.addView(auto, box.indexOfChild(inputs.get("npm")) + 1);
        final Runnable preview = new Runnable() {
            public void run() {
                boolean dosen = role.getSelectedItemPosition() == 1;
                String npm = text(inputs.get("npm"));
                auto.setVisibility(dosen ? View.GONE : View.VISIBLE);
                boolean keep = npm.equals(p.get("npm")) && !p.get("angkatan").isEmpty();
                auto.setText(npm.length() < 11 ? "Email dan angkatan terisi otomatis setelah NPM 11 digit."
                        : "Email: " + npm + "@student.upnjatim.ac.id\nAngkatan: "
                                + (keep ? p.get("angkatan") : "20" + npm.substring(0, 2)));
                for (String k : new String[]{"prodi", "fakultas", "email_upn"}) {
                    int visible = dosen == k.equals("email_upn") ? View.VISIBLE : View.GONE;
                    inputs.get(k).setVisibility(visible);
                    captions.get(k).setVisibility(visible);
                }
            }
        };
        inputs.get("npm").addTextChangedListener(new TextWatcher() {
            public void beforeTextChanged(CharSequence s, int a, int b, int c) { }
            public void onTextChanged(CharSequence s, int a, int b, int c) { preview.run(); }
            public void afterTextChanged(Editable s) { }
        });
        role.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {
            public void onItemSelected(AdapterView<?> a, View v, int i, long id) { preview.run(); }
            public void onNothingSelected(AdapterView<?> a) { }
        });
        preview.run();
        StringBuilder extra = new StringBuilder();
        for (Map.Entry<String, String> x : p.extra.entrySet()) extra.append(x.getKey()).append(": ").append(x.getValue()).append('\n');
        EditText emails = area(box, "Email tambahan (satu per baris, Label: email)", p.emails);
        EditText addresses = area(box, "Alamat (satu per baris, Label: alamat)", p.addresses);
        EditText extras = area(box, "Kolom tambahan (satu per baris, Nama: nilai)", extra.toString().trim());

        final Dialog dialog = new Dialog(this, R.style.FormPage);
        final Runnable leave = new Runnable() {
            public void run() {
                confirm("Tutup tanpa menyimpan?", new Runnable() { public void run() { dialog.dismiss(); } });
            }
        };
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        LinearLayout top = bar();
        tool(top, R.drawable.ic_close, "Batal", leave);
        TextView heading = Ui.text(this, p.id == 0 ? "Tambah data" : "Edit data", 18, Ui.TEXT, true);
        heading.setPadding(dp(10), 0, 0, 0);
        top.addView(heading, new LinearLayout.LayoutParams(0, -2, 1));
        TextView done = Ui.pill(this, "Simpan", Ui.GREEN, Ui.WHITE);
        top.addView(done, Ui.margins(this, -2, -2, 0, 0, 8, 0));
        page.addView(top);
        box.setPadding(dp(16), 0, dp(16), dp(32));
        page.addView(scroll(box), new LinearLayout.LayoutParams(-1, 0, 1));
        dialog.setContentView(page);
        noAutofill(dialog.getWindow().getDecorView());
        dialog.setCancelable(false);
        dialog.setOnKeyListener(new DialogInterface.OnKeyListener() {
            public boolean onKey(DialogInterface d, int key, KeyEvent event) {
                if (key != KeyEvent.KEYCODE_BACK) return false;
                if (event.getAction() == KeyEvent.ACTION_UP) leave.run();
                return true;
            }
        });
        dialog.show();
        dialog.getWindow().setLayout(-1, -1);
        dialog.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        done.setOnClickListener(new View.OnClickListener() { public void onClick(View v) {
            Core.Person n = new Core.Person();
            n.id = p.id;
            n.set("peran", role.getSelectedItem().toString());
            n.set("jenis_kelamin", gender.getSelectedItemPosition() == 0 ? "" : gender.getSelectedItem().toString());
            for (Map.Entry<String, EditText> x : inputs.entrySet()) n.set(x.getKey(), x.getValue().getText().toString());
            if (n.get("npm").equals(p.get("npm"))) n.set("angkatan", p.get("angkatan"));
            n.emails = emails.getText().toString();
            n.addresses = addresses.getText().toString();
            try {
                n.extra.putAll(Core.extras(extras.getText().toString()));
                db.save(n);
                dialog.dismiss();
                reload();
                toast("Data disimpan");
            } catch (Exception e) { error(e); }
        } });
    }

    // Isian otomatis bisa mengisi NPM dan WhatsApp sekaligus, jadi dimatikan.
    private void noAutofill(View form) {
        try {
            View.class.getMethod("setImportantForAutofill", int.class)
                    .invoke(form, 8);
        } catch (Exception ignored) { }
    }

    private void datePicker(final EditText e) {
        e.setFocusable(false);
        e.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) {
                Calendar c = Calendar.getInstance();
                c.add(Calendar.YEAR, -20);
                String[] d = e.getText().toString().split("-");
                if (d.length == 3) try {
                    c.set(Integer.parseInt(d[0]), Integer.parseInt(d[1]) - 1, Integer.parseInt(d[2]));
                } catch (NumberFormatException ignored) { }
                DatePickerDialog picker = new DatePickerDialog(MainActivity.this, new DatePickerDialog.OnDateSetListener() {
                    public void onDateSet(DatePicker view, int y, int m, int day) {
                        e.setText(String.format(Locale.US, "%04d-%02d-%02d", y, m + 1, day));
                    }
                }, c.get(Calendar.YEAR), c.get(Calendar.MONTH), c.get(Calendar.DAY_OF_MONTH));
                picker.setButton(DialogInterface.BUTTON_NEUTRAL, "Kosongkan", new DialogInterface.OnClickListener() {
                    public void onClick(DialogInterface d, int w) { e.setText(""); }
                });
                picker.show();
            }
        });
    }

    private void bulkEdit(List<Core.Person> chosen) {
        LinearLayout box = column();
        box.addView(label("Kolom yang dikosongkan tidak diubah."));
        final Spinner sex = spinner(Arrays.asList("(Tidak diubah)", "Laki-laki", "Perempuan"), 0);
        box.addView(label("Jenis kelamin"));
        box.addView(sex);
        EditText prodiIn = field("Program studi", ""), fakultas = field("Fakultas", ""),
                year = field("Angkatan", ""), tag = field("Tambah tag", ""),
                name = field("Nama kolom tambahan", ""), value = field("Nilai (kosong = hapus kolom)", "");
        for (EditText e : new EditText[]{prodiIn, fakultas, year, tag, name, value}) box.addView(e);
        new AlertDialog.Builder(this).setTitle("Edit " + chosen.size() + " data").setView(scroll(box))
                .setNegativeButton("Batal", null)
                .setPositiveButton("Terapkan", new DialogInterface.OnClickListener() { public void onClick(DialogInterface d, int w) {
                    try {
                        db.begin();
                        try {
                            for (Core.Person p : chosen) {
                                if (sex.getSelectedItemPosition() > 0) p.set("jenis_kelamin", sex.getSelectedItem().toString());
                                if (!text(prodiIn).isEmpty()) p.set("prodi", text(prodiIn));
                                if (!text(fakultas).isEmpty()) p.set("fakultas", text(fakultas));
                                if (!text(year).isEmpty()) p.set("angkatan", text(year));
                                String t = text(tag);
                                if (!t.isEmpty() && !("," + p.get("tags").replace(", ", ",") + ",").toLowerCase()
                                        .contains("," + t.toLowerCase() + ","))
                                    p.set("tags", p.get("tags").isEmpty() ? t : p.get("tags") + ", " + t);
                                if (!text(name).isEmpty()) {
                                    if (text(value).isEmpty()) p.extra.remove(text(name));
                                    else p.extra.put(text(name), text(value));
                                }
                                db.save(p);
                            }
                            db.commit();
                        } finally { db.end(); }
                        toast(chosen.size() + " data diperbarui");
                    } catch (Exception e) { error(e); }
                    reload();
                } }).show();
    }

    private void paste() {
        LinearLayout box = column();
        EditText input = area(box, "Tempel data dari Excel atau CSV. Baris pertama berisi judul kolom.", "");
        new AlertDialog.Builder(this).setTitle("Tempel teks").setView(scroll(box))
                .setNegativeButton("Batal", null)
                .setPositiveButton("Lanjut", new DialogInterface.OnClickListener() { public void onClick(DialogInterface d, int w) { mapping(Core.parseText(input.getText().toString())); } }).show();
    }

    private void mapping(List<List<String>> rows) {
        if (rows.isEmpty()) { message("Impor", "Tidak ada data."); return; }
        List<String> keys = new ArrayList<>(Arrays.asList(""));
        List<String> names = new ArrayList<>(Arrays.asList("Lewati"));
        for (int i = 0; i < Core.KEYS.length; i++) { keys.add(Core.KEYS[i]); names.add(Core.LABELS[i]); }
        keys.add("emails"); names.add("Email Tambahan");
        keys.add("addresses"); names.add("Alamat");
        keys.add("+"); names.add("Kolom baru (pakai judul)");

        LinearLayout box = column();
        CheckBox header = new CheckBox(this);
        header.setText("Baris pertama adalah judul kolom");
        header.setChecked(true);
        CheckBox update = new CheckBox(this);
        update.setText("Perbarui jika NPM/NIP sama");
        box.addView(header);
        box.addView(update);
        int columns = 0;
        for (List<String> r : rows) columns = Math.max(columns, r.size());
        List<Spinner> choices = new ArrayList<>();
        for (int i = 0; i < columns; i++) {
            String first = i < rows.get(0).size() ? rows.get(0).get(i) : "";
            String second = rows.size() > 1 && i < rows.get(1).size() ? rows.get(1).get(i) : "";
            box.addView(label("Kolom " + (i + 1) + ": " + first + " / " + second));
            Spinner s = spinner(names, Math.max(0, keys.indexOf(Core.guess(first))));
            choices.add(s);
            box.addView(s);
        }
        new AlertDialog.Builder(this).setTitle("Cocokkan kolom (" + rows.size() + " baris)").setView(scroll(box))
                .setNegativeButton("Batal", null)
                .setPositiveButton("Impor", new DialogInterface.OnClickListener() { public void onClick(DialogInterface d, int w) {
                    List<String> targets = new ArrayList<>();
                    for (int i = 0; i < choices.size(); i++) {
                        String key = keys.get(choices.get(i).getSelectedItemPosition());
                        if (key.equals("+")) {
                            String title = header.isChecked() && i < rows.get(0).size() ? rows.get(0).get(i).trim() : "";
                            key += title.isEmpty() ? "Kolom " + (i + 1) : title;
                        }
                        targets.add(key);
                    }
                    importRows(rows, targets, header.isChecked(), update.isChecked());
                } }).show();
    }

    private void importRows(List<List<String>> rows, List<String> targets, boolean header, boolean update) {
        int added = 0, changed = 0, skipped = 0, failed = 0;
        StringBuilder errors = new StringBuilder();
        for (int i = header ? 1 : 0; i < rows.size(); i++) {
            try {
                Core.Person p = Core.fromRow(rows.get(i), targets);
                Core.Person old = db.byNpm(p.get("npm"));
                if (old == null && p.isDosen() && p.get("npm").isEmpty()) {
                    List<Core.Person> same = db.query("WHERE peran='Dosen' AND nama=? COLLATE NOCASE", "id", p.get("nama"));
                    if (!same.isEmpty()) old = same.get(0);
                }
                if (old == null) { db.save(p); added++; }
                else if (update) { Core.merge(old, p, rows.get(i), targets); db.save(old); changed++; }
                else skipped++;
            } catch (Exception e) {
                if (failed++ < 5) errors.append("\nBaris ").append(i + 1).append(": ").append(e.getMessage());
            }
        }
        reload();
        message("Hasil impor", "Ditambahkan: " + added + "\nDiperbarui: " + changed + "\nDilewati: " + skipped
                + "\nGagal: " + failed + errors);
    }

    private void open(int request) {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
        startActivityForResult(i, request);
    }

    private void save(String name, byte[] data) {
        pending = data;
        savingBackup = false;
        Intent i = new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                .setType("application/octet-stream").putExtra(Intent.EXTRA_TITLE, name);
        startActivityForResult(i, SAVE);
    }

    @Override protected void onActivityResult(int request, int result, Intent intent) {
        if (result != RESULT_OK || intent == null || intent.getData() == null) return;
        Uri uri = intent.getData();
        try {
            if (request == FOLDER) {
                backup.enable(uri);
                boolean ok = db.count() == 0 || backup.run(db);
                reload();
                message("Cadangan otomatis", ok ? "Aktif. Setiap data berubah, cadangan disimpan saat Anda keluar dari aplikasi."
                        : "Folder ini tidak bisa ditulisi. Pilih folder lain.");
                return;
            }
            if (request == PHOTO) {
                setPhoto(photoFor, readPhoto(uri));
                return;
            }
            if (request == SAVE) {
                if (pending == null) throw new IOException("Ulangi ekspor.");
                try (OutputStream out = getContentResolver().openOutputStream(uri, "wt")) { out.write(pending); }
                if (savingBackup) { backup.done(); reload(); }
                toast("File disimpan");
                return;
            }
            byte[] data;
            try (InputStream in = getContentResolver().openInputStream(uri)) { data = Core.readAll(in); }
            if (request == OPEN_RESTORE) {
                db.restore(data);
                thumbs.evictAll();
                prodi = angkatan = "";
                reload();
                toast("Database dipulihkan");
            } else {
                boolean excel = data.length > 1 && data[0] == 'P' && data[1] == 'K';
                mapping(excel ? Core.readXlsx(data) : Core.parseText(new String(data, StandardCharsets.UTF_8)));
            }
        } catch (Exception e) { error(e); }
    }

    private interface Choice { void pick(int i); }

    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }
    private String text(EditText e) { return e.getText().toString().trim(); }

    private LinearLayout column() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setPadding(dp(16), dp(4), dp(16), dp(4));
        return l;
    }
    private ScrollView scroll(View v) { ScrollView s = new ScrollView(this); s.addView(v); return s; }
    private TextView label(String s) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setPadding(0, dp(6), 0, dp(6));
        return t;
    }
    private EditText suggest(String hint, String value, List<String> options) {
        final AutoCompleteTextView e = (AutoCompleteTextView) style(new AutoCompleteTextView(this), hint, value);
        e.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_dropdown_item_1line, options));
        e.setThreshold(1);
        e.setOnClickListener(new View.OnClickListener() {
            public void onClick(View v) { if (e.length() == 0) e.showDropDown(); }
        });
        e.setOnFocusChangeListener(new View.OnFocusChangeListener() {
            public void onFocusChange(View v, boolean focused) { if (focused && e.length() == 0) e.showDropDown(); }
        });
        return e;
    }
    private EditText field(String hint, String value) { return style(new EditText(this), hint, value); }
    private EditText style(EditText e, String hint, String value) {
        e.setHint(hint);
        e.setSingleLine(true);
        e.setText(value);
        e.setBackground(Ui.box(this, Ui.BG, 10));
        e.setPadding(dp(12), dp(11), dp(12), dp(11));
        LinearLayout.LayoutParams space = new LinearLayout.LayoutParams(-1, -2);
        space.setMargins(0, dp(4), 0, dp(4));
        e.setLayoutParams(space);
        return e;
    }
    private EditText area(LinearLayout box, String title, String value) {
        EditText e = new EditText(this);
        e.setText(value);
        e.setMinLines(3);
        e.setMaxLines(8);
        e.setGravity(Gravity.TOP);
        e.setBackground(Ui.box(this, Ui.BG, 10));
        e.setPadding(dp(12), dp(10), dp(12), dp(10));
        box.addView(label(title));
        box.addView(e);
        return e;
    }
    private Spinner spinner(List<String> items, int selected) {
        Spinner s = new Spinner(this);
        ArrayAdapter<String> a = new ArrayAdapter<>(this, android.R.layout.simple_spinner_item, items);
        a.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);
        s.setAdapter(a);
        s.setSelection(selected);
        return s;
    }
    private Button button(String s, Runnable action) {
        Button b = new Button(this);
        b.setText(s);
        b.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { action.run(); } });
        return b;
    }
    private void menu(String title, String[] items, final Choice choice) {
        final Dialog sheet = new Dialog(this, R.style.Sheet);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(0, dp(12), 0, dp(12));
        box.addView(heading(title));
        for (int i = 0; i < items.length; i++) {
            if (items[i].startsWith("#")) { box.addView(heading(items[i].substring(1))); continue; }
            final int index = i;
            TextView item = Ui.text(this, items[i], 16, Ui.TEXT, false);
            item.setPadding(dp(22), dp(14), dp(22), dp(14));
            item.setBackground(Ui.touch(Ui.box(this, Ui.SURFACE, 0)));
            item.setOnClickListener(new View.OnClickListener() {
                public void onClick(View v) {
                    sheet.dismiss();
                    choice.pick(index);
                }
            });
            box.addView(item);
        }
        ScrollView scroll = scroll(box);
        GradientDrawable back = Ui.box(this, Ui.SURFACE, 0);
        float r = dp(20);
        back.setCornerRadii(new float[]{r, r, r, r, 0, 0, 0, 0});
        scroll.setBackground(back);
        sheet.setContentView(scroll);
        Window window = sheet.getWindow();
        window.setGravity(Gravity.BOTTOM);
        window.getDecorView().setPadding(0, 0, 0, 0);
        sheet.show();
        window.setLayout(-1, -2);
    }

    private TextView heading(String title) {
        TextView t = Ui.text(this, title, 13, Ui.ACCENT, true);
        t.setPadding(dp(22), dp(10), dp(22), dp(6));
        return t;
    }

    private void confirm(String text, Runnable yes) {
        new AlertDialog.Builder(this).setMessage(text).setNegativeButton("Batal", null)
                .setPositiveButton("Ya", new DialogInterface.OnClickListener() { public void onClick(DialogInterface d, int w) { yes.run(); } }).show();
    }
    private void message(String title, String text) {
        new AlertDialog.Builder(this).setTitle(title).setMessage(text).setPositiveButton("Tutup", null).show();
    }
    private void error(Exception e) { message("Tidak berhasil", e.getMessage()); }
    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_SHORT).show(); }

    private void copy(String value) {
        if (value.isEmpty()) return;
        ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Civitas", value));
        toast("Disalin");
    }
    private void view(String uri) {
        try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(uri))); }
        catch (ActivityNotFoundException e) { toast("Tidak ada aplikasi yang bisa membukanya"); }
    }
}
