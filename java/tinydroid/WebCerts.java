package tinydroid;

import android.os.AsyncTask;
import android.util.Log;
import android.webkit.ClientCertRequest;
import java.io.*;
import java.net.*;
import java.security.*;
import java.security.cert.X509Certificate;
import java.util.*;
import javax.net.ssl.*;
import org.json.*;
import static tinydroid.WebEngine.o;

/**
 * Servers that ask who comes. The browser cannot be given the key of an app, and does not say reliably that a server has asked. So if an app has
 * an answer to onReceivedClientCertRequest, Android's own TLS knocks at each server once to hear whether it asks, and where the app shows a
 * certificate it also fetches what the page wants. All others the browser visits itself. Everything here is on the main thread, except for the network.
 */
final class WebCerts implements X509KeyManager {
    /** By name and port: what an app has said holds for all its pages until it is forgotten (clearClientCertPreferences). */
    private static final HashMap<String, WebCerts> all = new HashMap<>();
    static void forget() { all.clear(); }

    private final String host; private final int port;
    /** Who waits to hear whether there is a key */
    private ArrayList<Runnable> waits = new ArrayList<>();
    private volatile boolean asked; private String[] types; private Principal[] by;
    private PrivateKey key; private X509Certificate[] chain; private SSLSocketFactory made;
    private WebCerts(String host, int port) { this.host = host; this.port = port; }

    interface Own { void go(WebCerts c); }
    /** Whose turn is it, that of the browser or ours? */
    static void at(WebPage p, String u, Runnable browser, Own own) {
        URL l;
        try { l = new URL(u); } catch (MalformedURLException e) { browser.run(); return; }
        int port = l.getPort() < 0 ? 443 : l.getPort();
        String k = l.getHost() + ":" + port;
        WebCerts c = all.get(k);
        boolean first = c == null;
        if (first) all.put(k, c = new WebCerts(l.getHost(), port));
        WebCerts x = c;
        Runnable r = () -> { if (x.key == null) browser.run(); else own.go(x); };
        if (x.waits == null) { r.run(); return; }
        x.waits.add(r);
        if (first) AsyncTask.THREAD_POOL_EXECUTOR.execute(() -> x.knock(p, k));
    }
    private void knock(WebPage p, String k) {
        boolean there = false;
        try { HttpsURLConnection c = open(new URL("https", host, port, "/")); c.connect(); c.disconnect(); there = true; }
        catch (IOException | GeneralSecurityException | RuntimeException e) { if (!asked) Log.i("tinydroid", "web: whether " + k + " wants a certificate is not known: " + e); }
        boolean sure = there || asked;
        WebEngine.main.post(() -> {
            if (asked && p.shows(new Request())) return;
            // a server that could not be reached, or for which nobody was there to answer, is tried again the next time
            if (!sure || asked) all.remove(k, this);
            done();
        });
    }
    private void done() { ArrayList<Runnable> l = waits; waits = null; for (Runnable r : l) r.run(); }

    private final class Request extends ClientCertRequest {
        private boolean over;
        public String[] getKeyTypes() { return types; } public Principal[] getPrincipals() { return by; } public String getHost() { return host; } public int getPort() { return port; }
        public void proceed(PrivateKey k, X509Certificate[] c) { answer(k, c); }
        // without a certificate the browser goes there, and the server says what it thinks of that
        public void ignore() { answer(null, null); }
        public void cancel() { answer(null, null); }
        /** Apps get their key from KeyChain, which has to be asked on another thread, and answer from there. */
        private synchronized void answer(PrivateKey k, X509Certificate[] c) {
            if (over) throw new IllegalStateException("The callback was already called.");
            over = true;
            WebEngine.main.post(() -> { if (k != null && c != null && c.length > 0) synchronized (WebCerts.this) { key = k; chain = c; made = null; } done(); });
        }
    }

    // ---- the network ----
    private synchronized HttpsURLConnection open(URL u) throws IOException, GeneralSecurityException {
        // one for all that is fetched with this key, so that connections are used again
        if (made == null) { SSLContext x = SSLContext.getInstance("TLS"); x.init(new KeyManager[] { this }, null, null); made = x.getSocketFactory(); }
        HttpsURLConnection c = (HttpsURLConnection) u.openConnection();
        c.setSSLSocketFactory(made); c.setInstanceFollowRedirects(false); c.setUseCaches(false); c.setConnectTimeout(30000);
        return c;
    }
    /** What came: status, its words, the headers as the browser wants them, and the content; null if nothing did */
    static final class Answer { int code; String phrase; JSONArray heads = new JSONArray(); byte[] body; }
    interface Done { void done(Answer a); }
    void fetch(String u, String method, Map<String, String> heads, byte[] post, Done d) {
        AsyncTask.THREAD_POOL_EXECUTOR.execute(() -> {
            Answer a = new Answer();
            try {
                HttpsURLConnection c = open(new URL(u));
                c.setRequestMethod(method);
                // (it unpacks what it has asked for itself, and nothing else)
                for (Map.Entry<String, String> e : heads.entrySet()) if (!e.getKey().equalsIgnoreCase("Accept-Encoding")) c.setRequestProperty(e.getKey(), e.getValue());
                if (post != null) { c.setDoOutput(true); c.setFixedLengthStreamingMode(post.length); try (OutputStream s = c.getOutputStream()) { s.write(post); } }
                a.code = c.getResponseCode(); a.phrase = c.getResponseMessage();
                String k;
                for (int i = 0; (k = c.getHeaderFieldKey(i)) != null || c.getHeaderField(i) != null; i++) if (k != null && !k.startsWith("X-Android-") && !k.equalsIgnoreCase("Transfer-Encoding")) a.heads.put(o("name", k, "value", c.getHeaderField(i)));
                InputStream s = a.code >= 400 ? c.getErrorStream() : c.getInputStream();
                a.body = s == null ? new byte[0] : WebPage.bytes(s);
            } catch (IOException | GeneralSecurityException | RuntimeException e) { Log.w("tinydroid", "web: " + u.split("[?#]")[0] + ": " + e); a = null; }
            Answer r = a;
            WebEngine.main.post(() -> d.done(r));
        });
    }

    // ---- what TLS asks ----
    public synchronized String chooseClientAlias(String[] t, Principal[] p, Socket s) { asked = true; types = t; by = p == null || p.length == 0 ? null : p; return key == null ? null : "app"; }
    public synchronized X509Certificate[] getCertificateChain(String a) { return chain; }
    public synchronized PrivateKey getPrivateKey(String a) { return key; }
    public String[] getClientAliases(String t, Principal[] p) { return null; }
    public String[] getServerAliases(String t, Principal[] p) { return null; }
    public String chooseServerAlias(String t, Principal[] p, Socket s) { return null; }
}
