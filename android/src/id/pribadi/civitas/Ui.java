package id.pribadi.civitas;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.PorterDuff;
import android.graphics.PorterDuffXfermode;
import android.graphics.Rect;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.view.Gravity;
import android.view.View;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

final class Ui {
    static final int GREEN = 0xFF0B6B45, YELLOW = 0xFFFFD90F, WHITE = 0xFFFFFFFF;
    static int HEADER, ACCENT, GREEN_SOFT, SURFACE, BG, TEXT, MUTED, LINE;
    static boolean dark;

    static void theme(boolean night) {
        dark = night;
        HEADER = night ? 0xFF0A4C32 : GREEN;
        ACCENT = night ? 0xFF6FD3A4 : GREEN;
        GREEN_SOFT = night ? 0xFF1B3A2D : 0xFFE3F1EA;
        SURFACE = night ? 0xFF121614 : WHITE;
        BG = night ? 0xFF1E2421 : 0xFFF4F6F5;
        TEXT = night ? 0xFFE8EEEB : 0xFF17211D;
        MUTED = night ? 0xFF9AAAA2 : 0xFF66756E;
        LINE = night ? 0xFF2A322E : 0xFFE1E6E3;
    }

    static int dp(Context c, int v) { return Math.round(v * c.getResources().getDisplayMetrics().density); }

    static GradientDrawable box(Context c, int color, int radius) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(c, radius));
        return d;
    }

    static Drawable touch(Drawable d) {
        return new RippleDrawable(ColorStateList.valueOf(0x22000000), d, null);
    }

    static TextView text(Context c, String value, int size, int color, boolean bold) {
        TextView t = new TextView(c);
        t.setText(value);
        t.setTextSize(size);
        t.setTextColor(color);
        if (bold) t.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        return t;
    }

    static TextView pill(Context c, String value, int bg, int fg) {
        TextView t = text(c, value, 14, fg, true);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(c, 16), dp(c, 9), dp(c, 16), dp(c, 9));
        t.setBackground(touch(box(c, bg, 22)));
        return t;
    }

    static TextView avatar(Context c, String name, String gender, int size) {
        int[] tone = gender.equals("Laki-laki") ? new int[]{0xFFDBE9FD, 0xFF1D5FB8}
                : gender.equals("Perempuan") ? new int[]{0xFFFCE1EC, 0xFFC2256B}
                : new int[]{0xFFE7E9EB, 0xFF5F6870};
        String initial = name.trim().isEmpty() ? "?" : name.trim().substring(0, 1).toUpperCase();
        if (dark) tone = new int[]{(tone[1] & 0x00FFFFFF) | 0x55000000, tone[0]};
        TextView t = text(c, initial, size * 2 / 5, tone[1], true);
        t.setGravity(Gravity.CENTER);
        t.setBackground(box(c, tone[0], size));
        t.setLayoutParams(new LinearLayout.LayoutParams(dp(c, size), dp(c, size)));
        return t;
    }

    static Bitmap circle(byte[] jpeg, int px) {
        Bitmap src = jpeg == null ? null : BitmapFactory.decodeByteArray(jpeg, 0, jpeg.length);
        if (src == null) return null;
        Bitmap round = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888);
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        Canvas canvas = new Canvas(round);
        canvas.drawCircle(px / 2f, px / 2f, px / 2f, paint);
        paint.setXfermode(new PorterDuffXfermode(PorterDuff.Mode.SRC_IN));
        canvas.drawBitmap(src, null, new Rect(0, 0, px, px), paint);
        return round;
    }

    static ImageView image(Context c, Bitmap bitmap) {
        ImageView image = new ImageView(c);
        image.setImageBitmap(bitmap);
        image.setLayoutParams(new LinearLayout.LayoutParams(bitmap.getWidth(), bitmap.getHeight()));
        return image;
    }

    static View avatar(Context c, Core.Person p, int size) {
        Bitmap photo = circle(p.photo, dp(c, size));
        return photo == null ? avatar(c, p.get("nama"), p.get("jenis_kelamin"), size) : image(c, photo);
    }

    static ImageView icon(Context c, int res, String description) {
        ImageView v = new ImageView(c);
        v.setImageResource(res);
        v.setScaleType(ImageView.ScaleType.CENTER);
        v.setContentDescription(description);
        v.setBackground(touch(box(c, 0x00FFFFFF, 22)));
        return v;
    }

    static LinearLayout.LayoutParams margins(Context c, int w, int h, int left, int top, int right, int bottom) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(w, h);
        p.setMargins(dp(c, left), dp(c, top), dp(c, right), dp(c, bottom));
        return p;
    }
}
