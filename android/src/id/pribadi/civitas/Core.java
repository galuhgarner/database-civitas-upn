package id.pribadi.civitas;

import java.io.*;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.zip.*;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.Attributes;
import org.xml.sax.helpers.DefaultHandler;

final class Core {
    static final String[] KEYS = {"peran", "npm", "nama", "jenis_kelamin", "tanggal_lahir", "prodi",
            "fakultas", "angkatan", "no_hp", "email_upn", "sosial_ig", "sosial_tiktok",
            "sosial_linkedin", "tags", "catatan"};
    static final String[] LABELS = {"Peran", "NPM / NIP", "Nama Lengkap", "Jenis Kelamin", "Tanggal Lahir",
            "Program Studi", "Fakultas", "Angkatan", "WhatsApp", "Email UPN", "Instagram", "TikTok",
            "LinkedIn", "Tags", "Catatan"};

    static final class Person {
        long id;
        final Map<String, String> f = new LinkedHashMap<>();
        final Map<String, String> extra = new TreeMap<>();
        String emails = "", addresses = "";
        byte[] photo;
        boolean photoChanged;

        Person() {
            for (String k : KEYS) f.put(k, "");
            f.put("peran", "Mahasiswa");
        }
        String get(String k) { return f.get(k); }
        void set(String k, String v) { f.put(k, v == null ? "" : v.trim()); }
        boolean isDosen() { return get("peran").equals("Dosen"); }

        String summary() {
            StringBuilder s = new StringBuilder();
            for (int i = 0; i < KEYS.length; i++) {
                String v = get(KEYS[i]);
                String label = i == 1 ? (isDosen() ? "NIP" : "NPM") : LABELS[i];
                if (!v.isEmpty()) s.append(label).append(": ").append(v).append('\n');
            }
            if (!emails.isEmpty()) s.append("Email Tambahan: ").append(emails.replace("\n", " | ")).append('\n');
            if (!addresses.isEmpty()) s.append("Alamat: ").append(addresses.replace("\n", " | ")).append('\n');
            for (Map.Entry<String, String> e : extra.entrySet())
                s.append(e.getKey()).append(": ").append(e.getValue()).append('\n');
            return s.toString().trim();
        }
    }

    static String whatsapp(String raw) {
        String d = raw.replaceAll("[^0-9]", "");
        if (d.startsWith("08")) return "62" + d.substring(1);
        if (d.startsWith("8")) return "62" + d;
        return d;
    }

    static void validate(Person p) {
        for (String k : KEYS) p.set(k, p.get(k));
        p.set("no_hp", whatsapp(p.get("no_hp")));
        String npm = p.get("npm");
        if (p.get("nama").isEmpty()) throw new IllegalArgumentException("Nama lengkap wajib diisi.");
        if (p.isDosen()) {
            if (!npm.matches("[0-9]*")) throw new IllegalArgumentException("NIP hanya boleh berisi angka.");
            p.set("prodi", ""); p.set("fakultas", ""); p.set("angkatan", "");
        } else {
            if (!npm.matches("[0-9]{11,}"))
                throw new IllegalArgumentException("NPM wajib berupa angka minimal 11 digit.");
            p.set("email_upn", npm + "@student.upnjatim.ac.id");
            if (p.get("angkatan").isEmpty()) p.set("angkatan", "20" + npm.substring(0, 2));
        }
    }

    static String guess(String header) {
        String h = header.replace("\uFEFF", "").trim().toLowerCase(Locale.ROOT);
        for (int i = 0; i < KEYS.length; i++)
            if (h.equals(KEYS[i]) || h.equals(LABELS[i].toLowerCase(Locale.ROOT))) return KEYS[i];
        String[][] alias = {{"role", "peran"}, {"kategori", "peran"}, {"nim", "npm"}, {"nip", "npm"},
                {"npm", "npm"}, {"name", "nama"}, {"nama", "nama"}, {"jk", "jenis_kelamin"},
                {"gender", "jenis_kelamin"}, {"tgl lahir", "tanggal_lahir"}, {"jurusan", "prodi"},
                {"prodi", "prodi"}, {"hp", "no_hp"}, {"no hp", "no_hp"}, {"wa", "no_hp"},
                {"email", "emails"}, {"email tambahan", "emails"}, {"alamat", "addresses"},
                {"domisili", "addresses"}, {"ig", "sosial_ig"}, {"tag", "tags"}};
        for (String[] a : alias) if (h.equals(a[0])) return a[1];
        return "";
    }

    static String[] label(String line) {
        String value = line.trim();
        int colon = value.indexOf(':');
        if (colon >= 0 && colon < 20 && !value.substring(colon + 1).trim().isEmpty()
                && !value.substring(colon + 1).startsWith("//"))
            return new String[]{value.substring(0, colon).trim(), value.substring(colon + 1).trim()};
        return new String[]{"", value};
    }

    static List<String> obsolete(Collection<String> names, String newest) {
        List<String> sorted = new ArrayList<>(), old = new ArrayList<>();
        for (String n : names)
            if (n.matches("civitas_otomatis_\\d{8}_\\d{6}\\.db") && !n.equals(newest)) sorted.add(n);
        Collections.sort(sorted, Collections.reverseOrder());
        Set<String> days = new HashSet<>();
        days.add(newest.substring(17, 25));
        for (String n : sorted)
            if (days.size() >= 7 || !days.add(n.substring(17, 25))) old.add(n);
        return old;
    }

    static String gender(String v) {
        String g = v.trim().toLowerCase(Locale.ROOT);
        if (g.startsWith("l") || g.equals("pria")) return "Laki-laki";
        return g.equals("p") || g.startsWith("perempuan") || g.equals("wanita") ? "Perempuan" : "";
    }

    static Person fromRow(List<String> row, List<String> targets) {
        Person p = new Person();
        for (int i = 0; i < targets.size() && i < row.size(); i++) {
            String t = targets.get(i), v = row.get(i).trim();
            if (t.isEmpty() || v.isEmpty()) continue;
            if (t.startsWith("+")) p.extra.put(t.substring(1), v);
            else if (t.equals("emails")) p.emails = v.replaceAll("\\s*\\|\\s*", "\n");
            else if (t.equals("addresses")) p.addresses = v.replaceAll("\\s*\\|\\s*", "\n");
            else if (t.equals("peran")) p.set(t, v.toLowerCase(Locale.ROOT).contains("dos") ? "Dosen" : "Mahasiswa");
            else if (t.equals("jenis_kelamin")) p.set(t, gender(v));
            else p.set(t, v);
        }
        return p;
    }

    static void merge(Person old, Person in, List<String> row, List<String> targets) {
        for (int i = 0; i < targets.size() && i < row.size(); i++) {
            String t = targets.get(i);
            if (!row.get(i).trim().isEmpty() && old.f.containsKey(t) && !in.get(t).isEmpty()) old.set(t, in.get(t));
        }
        if (!in.emails.isEmpty()) old.emails = in.emails;
        if (!in.addresses.isEmpty()) old.addresses = in.addresses;
        old.extra.putAll(in.extra);
    }

    static List<List<String>> parseText(String text) {
        text = text.replace("\uFEFF", "").replace("\r\n", "\n").replace('\r', '\n');
        String first = text.trim().split("\n", 2)[0];
        char sep = text.split("\n", 2)[0].indexOf('\t') >= 0 ? '\t'
                : count(first, ';') > count(first, ',') ? ';' : ',';
        List<List<String>> rows = new ArrayList<>();
        List<String> row = new ArrayList<>();
        StringBuilder cell = new StringBuilder();
        boolean quoted = false;
        for (int i = 0; i <= text.length(); i++) {
            char c = i < text.length() ? text.charAt(i) : '\n';
            if (quoted && i < text.length()) {
                if (c != '"') cell.append(c);
                else if (i + 1 < text.length() && text.charAt(i + 1) == '"') { cell.append('"'); i++; }
                else quoted = false;
            } else if (c == '"' && cell.length() == 0) {
                quoted = true;
            } else if (c == sep || c == '\n') {
                row.add(cell.toString().trim());
                cell.setLength(0);
                if (c == '\n') {
                    for (String s : row) if (!s.isEmpty()) { rows.add(row); break; }
                    row = new ArrayList<>();
                }
            } else cell.append(c);
        }
        return rows;
    }

    private static int count(String s, char c) {
        int n = 0;
        for (char x : s.toCharArray()) if (x == c) n++;
        return n;
    }

    static List<List<String>> table(List<Person> people) {
        Set<String> extras = new TreeSet<>();
        for (Person p : people) extras.addAll(p.extra.keySet());
        List<String> head = new ArrayList<>(Arrays.asList(LABELS));
        head.add("Email Tambahan");
        head.add("Alamat");
        head.addAll(extras);
        List<List<String>> out = new ArrayList<>();
        out.add(head);
        for (Person p : people) {
            List<String> r = new ArrayList<>(p.f.values());
            r.add(p.emails.replace("\n", " | "));
            r.add(p.addresses.replace("\n", " | "));
            for (String k : extras) r.add(p.extra.containsKey(k) ? p.extra.get(k) : "");
            out.add(r);
        }
        return out;
    }

    static byte[] csv(List<List<String>> rows) {
        StringBuilder s = new StringBuilder("\uFEFF");
        for (List<String> r : rows) {
            for (int i = 0; i < r.size(); i++)
                s.append(i > 0 ? "," : "").append('"').append(r.get(i).replace("\"", "\"\"")).append('"');
            s.append('\n');
        }
        return s.toString().getBytes(StandardCharsets.UTF_8);
    }

    private static final String NS = "http://schemas.openxmlformats.org/";

    static boolean newer(String candidate, String current) {
        if (!candidate.matches("\\d{1,6}(\\.\\d{1,6}){0,2}")) return false;
        String[] a = candidate.split("\\."), b = current.split("\\.");
        for (int i = 0; i < 3; i++) {
            int x = i < a.length ? Integer.parseInt(a[i]) : 0, y = i < b.length ? Integer.parseInt(b[i]) : 0;
            if (x != y) return x > y;
        }
        return false;
    }

    static String column(int index) {
        String name = "";
        for (int n = index; n >= 0; n = n / 26 - 1) name = (char) ('A' + n % 26) + name;
        return name;
    }

    static Map<String, String> extras(String text) {
        Map<String, String> map = new LinkedHashMap<>();
        for (String line : text.split("\n")) {
            if (line.trim().isEmpty()) continue;
            String[] kv = line.split(":", 2);
            if (kv.length < 2 || kv[0].trim().isEmpty() || kv[1].trim().isEmpty())
                throw new IllegalArgumentException("Kolom tambahan \"" + line.trim()
                        + "\" belum lengkap. Tulis dengan format Nama: nilai.");
            map.put(kv[0].trim(), kv[1].trim());
        }
        return map;
    }

    static byte[] xlsx(List<List<String>> rows) throws IOException {
        StringBuilder sheet = new StringBuilder("<worksheet xmlns=\"" + NS + "spreadsheetml/2006/main\"><sheetData>");
        for (int y = 0; y < rows.size(); y++) {
            sheet.append("<row r=\"").append(y + 1).append("\">");
            List<String> r = rows.get(y);
            for (int x = 0; x < r.size(); x++) sheet.append("<c r=\"").append(column(x)).append(y + 1)
                    .append("\" t=\"inlineStr\"><is><t>").append(
                    r.get(x).replaceAll("[\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F]", "")
                     .replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")).append("</t></is></c>");
            sheet.append("</row>");
        }
        sheet.append("</sheetData></worksheet>");
        String rel = "<Relationships xmlns=\"" + NS + "package/2006/relationships\"><Relationship Id=\"rId1\" Type=\""
                + NS + "officeDocument/2006/relationships/";
        String type = "application/vnd.openxmlformats-officedocument.spreadsheetml.";
        String[][] files = {
            {"[Content_Types].xml", "<Types xmlns=\"" + NS + "package/2006/content-types\">"
                + "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>"
                + "<Override PartName=\"/xl/workbook.xml\" ContentType=\"" + type + "sheet.main+xml\"/>"
                + "<Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"" + type + "worksheet+xml\"/></Types>"},
            {"_rels/.rels", rel + "officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"},
            {"xl/workbook.xml", "<workbook xmlns=\"" + NS + "spreadsheetml/2006/main\" xmlns:r=\"" + NS
                + "officeDocument/2006/relationships\"><sheets><sheet name=\"Civitas UPN\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"},
            {"xl/_rels/workbook.xml.rels", rel + "worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>"},
            {"xl/worksheets/sheet1.xml", sheet.toString()}};
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        try (ZipOutputStream zip = new ZipOutputStream(out)) {
            for (String[] f : files) {
                zip.putNextEntry(new ZipEntry(f[0]));
                zip.write(f[1].getBytes(StandardCharsets.UTF_8));
            }
        }
        return out.toByteArray();
    }

    static byte[] readAll(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[8192];
        for (int n; (n = in.read(buf)) > 0; ) {
            out.write(buf, 0, n);
            if (out.size() > 200_000_000) throw new IOException("File terlalu besar.");
        }
        return out.toByteArray();
    }

    static List<List<String>> readXlsx(byte[] data) throws Exception {
        Map<String, byte[]> files = new HashMap<>();
        try (ZipInputStream zip = new ZipInputStream(new ByteArrayInputStream(data))) {
            for (ZipEntry e; (e = zip.getNextEntry()) != null; )
                if (e.getName().equals("xl/sharedStrings.xml") || e.getName().equals("xl/worksheets/sheet1.xml"))
                    files.put(e.getName(), readAll(zip));
        }
        if (!files.containsKey("xl/worksheets/sheet1.xml")) throw new IOException("Bukan file Excel yang didukung.");

        final List<String> shared = new ArrayList<>();
        final List<List<String>> rows = new ArrayList<>();
        DefaultHandler handler = new DefaultHandler() {
            final StringBuilder text = new StringBuilder();
            List<String> row = new ArrayList<>();
            String type = "";
            int col;
            boolean reading;

            @Override public void startElement(String u, String l, String q, Attributes a) {
                if (q.equals("row")) row = new ArrayList<>();
                if (q.equals("si")) text.setLength(0);
                if (q.equals("c")) {
                    text.setLength(0);
                    type = String.valueOf(a.getValue("t"));
                    String ref = a.getValue("r");
                    col = row.size();
                    if (ref != null) {
                        int n = 0;
                        for (char ch : ref.toCharArray()) if (ch >= 'A' && ch <= 'Z') n = n * 26 + ch - 'A' + 1;
                        col = Math.min(n - 1, 16383);
                    }
                }
                if (q.equals("t") || q.equals("v")) reading = true;
            }
            @Override public void characters(char[] ch, int start, int len) {
                if (reading) text.append(ch, start, len);
            }
            @Override public void endElement(String u, String l, String q) {
                if (q.equals("t") || q.equals("v")) reading = false;
                if (q.equals("si")) shared.add(text.toString());
                if (q.equals("c")) {
                    String v = text.toString();
                    if (type.equals("s")) v = shared.get(Integer.parseInt(v));
                    else if (type.equals("null") && v.matches("[0-9.]+E[0-9]+"))
                        v = new BigDecimal(v).toPlainString();
                    while (row.size() < col) row.add("");
                    row.add(v);
                }
                if (q.equals("row")) for (String s : row) if (!s.trim().isEmpty()) { rows.add(row); break; }
            }
        };
        for (String name : new String[]{"xl/sharedStrings.xml", "xl/worksheets/sheet1.xml"})
            if (files.containsKey(name))
                SAXParserFactory.newInstance().newSAXParser().parse(new ByteArrayInputStream(files.get(name)), handler);
        return rows;
    }
}
