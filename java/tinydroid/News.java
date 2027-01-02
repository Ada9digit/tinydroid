package tinydroid;

import android.os.SystemProperties;
import android.util.Log;
import java.io.IOException;
import java.net.*;
import java.util.regex.*;

/**
 * Whether there is a newer Tinydroid. Once a day the home screen asks GitHub where the page of the newest release is. The answer is an address with the version in it and nothing else, so nothing is
 * downloaded, and the question says nothing about this computer (docs/privacy.md). Whoever wants the new version gets it from that page.
 * Only the packages ask: whoever builds Tinydroid himself knows better what is new.
 */
public final class News {
    private static final Pattern PAGE = Pattern.compile("https://github\\.com/zhinea/tinydroid/releases/tag/v(\\d{1,6}\\.\\d{1,6}\\.\\d{1,6})");
    /** Whom to ask, and the version of Tinydroid (host/src/main.rs) */
    private static String[] to() { return SystemProperties.get("tinydroid.news", "").split(" "); }
    public static boolean can() { return to().length == 2; }
    public static String version() { return to()[1]; }
    public static boolean on() { return Prefs.news(); }
    public static void on(boolean yes) { Prefs.news(yes); }
    /** The version that is out, if it is newer than this one; otherwise null */
    public static String newer() { String v = Prefs.newest(); return can() && on() && after(v, version()) ? v : null; }
    /** The same for the home screen, where one can put it away until there is another one */
    public static String fresh() { String v = newer(); return v == null || v.equals(Prefs.away()) ? null : v; }
    public static void away() { Prefs.away(Prefs.newest()); }
    /** In the browser of this computer: what is new, and where to get it */
    public static void open() { Sys.host("url " + to()[0]); }
    private static boolean after(String a, String b) {
        String[] x = a.split("\\."), y = b.split("\\.");
        if (x.length != 3 || y.length != 3) return false;
        try { for (int i = 0; i < 3; i++) { int d = Integer.parseInt(x[i]) - Integer.parseInt(y[i]); if (d != 0) return d > 0; } } catch (NumberFormatException e) { }
        return false;
    }
    private static boolean asking;
    /** The home screen is there. `then` runs on another thread if something was heard. */
    public static void look(Runnable then) {
        long hour = System.currentTimeMillis() / 3600000, next = Prefs.asks();
        // (a clock that was wrong does not keep it from asking for years)
        if (asking || !can() || !on() || !Misc.online() || hour < next && next <= hour + 24) return;
        asking = true;
        new Thread(() -> {
            String v = null;
            try { v = ask(); } catch (IOException | RuntimeException e) { Log.i("News", "not asked: " + e); }
            // whoever has no network just now has it later on this day
            Prefs.heard(v, hour + (v == null ? 1 : 24));
            asking = false;
            if (v != null) then.run();
        }, "news").start();
    }
    private static String ask() throws IOException {
        HttpURLConnection c = (HttpURLConnection) new URL(to()[0]).openConnection();
        try {
            c.setConnectTimeout(20000); c.setReadTimeout(20000);
            c.setRequestMethod("HEAD"); c.setInstanceFollowRedirects(false);
            // (without one the library would write one that tells more)
            c.setRequestProperty("User-Agent", "tinydroid");
            int r = c.getResponseCode();
            String at = c.getHeaderField("Location");
            Matcher m = PAGE.matcher(r == 302 && at != null ? at : "");
            Log.i("News", "answer " + r + " " + at);
            return m.matches() ? m.group(1) : null;
        } finally { c.disconnect(); }
    }
}
