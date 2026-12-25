package id.pribadi.civitas;

import java.nio.file.*;
import java.util.*;

public class CoreTest {
    static void ok(boolean b, String m) { if (!b) throw new AssertionError(m); }
    public static void main(String[] a) throws Exception {
        ok(Core.whatsapp("0812-abc 3456").equals("628123456"), "wa");
        List<List<String>> rows = Core.parseText(new String(Files.readAllBytes(Paths.get(a[0])), "UTF-8"));
        List<String> t = new ArrayList<>(); for (String h : rows.get(0)) t.add(Core.guess(h));
        int n = 0;
        for (List<String> r : rows.subList(1, rows.size())) { Core.Person p = Core.fromRow(r, t); Core.validate(p); ok(p.isDosen(), "dosen"); n++; }
        System.out.println("impor contoh: " + n + " dosen, peta " + t);
        Core.Person m = new Core.Person(); m.set("npm", "02308101001"); m.set("nama", "A & <B> \"c\", d");
        Core.validate(m); ok(m.get("angkatan").equals("2002"), "angkatan");
        m.set("angkatan", "2023"); Core.validate(m); ok(m.get("angkatan").equals("2023"), "angkatan tetap");
        List<List<String>> tab = Core.table(Arrays.asList(m));
        List<List<String>> x = Core.readXlsx(Core.xlsx(tab)), c = Core.parseText(new String(Core.csv(tab), "UTF-8"));
        ok(x.get(1).subList(0, 10).equals(tab.get(1).subList(0, 10)), "xlsx " + x);
        ok(c.get(1).equals(tab.get(1)), "csv " + c);
        ok(Core.gender("Pria").equals("Laki-laki") && Core.gender("P").equals("Perempuan") && Core.gender("Wanita").equals("Perempuan") && Core.gender("-").isEmpty(), "jk");
        ok(new Core.Person().get("jenis_kelamin").isEmpty(), "jk kosong");
        ok(Core.label("Kerja: a@b.com")[1].equals("a@b.com") && Core.label("a@b.com")[0].isEmpty() && Core.label("https://x.id")[1].equals("https://x.id"), "label");
        List<String> names = new ArrayList<>();
        for (int d = 10; d <= 18; d++) names.add("civitas_otomatis_202612" + d + "_080000.db");
        names.add("civitas_otomatis_20261219_070000.db"); names.add("foto.jpg"); names.add("civitas_backup.db");
        List<String> gone = Core.obsolete(names, "civitas_otomatis_20261219_090000.db");
        ok(gone.size() == 4 && gone.contains("civitas_otomatis_20261219_070000.db") && gone.contains("civitas_otomatis_20261212_080000.db") && !gone.contains("civitas_otomatis_20261213_080000.db") && !gone.contains("civitas_backup.db"), "rotasi " + gone);
        ok(Core.column(0).equals("A") && Core.column(25).equals("Z") && Core.column(26).equals("AA"), "kolom");
        ok(Core.extras("Hobi: baca\n\nUkuran: L").size() == 2, "extras");
        boolean rejected = false;
        try { Core.extras("Hobi: baca\ntanpa titik dua"); } catch (IllegalArgumentException e) { rejected = true; }
        ok(rejected, "extras tidak lengkap harus ditolak");
        ok(Core.newer("1.1.0", "1.0.0") && Core.newer("1.10.0", "1.9.3") && !Core.newer("1.1.0", "1.1.0")
                && !Core.newer("1.0.0", "1.1.0") && !Core.newer("2.0-beta", "1.1.0"), "versi");
        System.out.println("semua lulus");
    }
}
