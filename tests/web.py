"""A little web server for tests/web: a page to sign in with, one that sends people on to an app, and so on. Prints its port, and that of two with TLS: the first talks only to
those who show a certificate, the second tells others that it wants one. With a folder as argument it leaves its own certificate there (cert.pem), for the image to trust."""
import certs, http.server, socketserver, ssl, subprocess, sys, tempfile, threading, urllib.parse
PAGE = '<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1"><title>%s</title><style>body{font:16px sans-serif;margin:24px;background:#eef3fb}input,button{font:inherit;display:block;width:100%%;box-sizing:border-box;padding:12px;margin:8px 0 16px;border:1px solid #9ab;border-radius:8px}button{background:#1f6feb;color:#fff;border:0}a{display:block;margin:20px 0}</style>%s'
FORM = PAGE % ('Signin', '<h2>Signin</h2><form method=post action=/signin><label>User<input id=user name=user autocomplete=off></label><label>Password<input id=password name=password type=password></label><button id=send>Signin</button></form><a id=app href="/signout">Back ke apps</a><a id=two href="/two">Page two</a>')
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def say(s, b, code=200, type='text/html; charset=utf-8', **h):
        b = b.encode(); s.send_response(code); s.send_header('Content-Length', str(len(b)))
        if type: s.send_header('Content-Type', type)
        for k, v in h.items(): s.send_header(k.replace('_', '-'), v)
        s.end_headers(); s.wfile.write(b)
    def do_GET(s):
        p = s.path.split('?')[0]
        if p == '/who' or p.startswith('/key/'): s.who(p)
        elif p == '/': s.say(FORM, Set_Cookie='session=abc123; Path=/; HttpOnly')
        elif p == '/two': s.say(PAGE % ('Two', '<h2>Page two</h2>' + '<p>A row that is very long, to be scrolled.' * 80))
        elif p == '/signout': s.say('', 302, Location='app123://authorize?code=42')
        elif p == '/moved': s.say('', 302, Location='/two', Set_Cookie='via=1; Path=/')
        elif p == '/header': s.say(PAGE % ('Header', '<pre id=k style="white-space:pre-wrap">%s|%s</pre>' % (s.headers.get('X-Tinydroid', ''), s.headers.get('User-Agent', ''))))
        elif p == '/download': s.say('zip', type='application/zip', Content_Disposition='attachment; filename="a.zip"')
        elif p == '/gone': s.say(PAGE % ('Gone', 'not there'), 404)
        elif p == '/api': s.say('{"a":1}', type='application/json')
        else: s.say('', 404)
    # ---- with TLS ----
    CORS = dict(Access_Control_Allow_Origin='*', Access_Control_Allow_Headers='content-type,x-own', Access_Control_Allow_Methods='PUT')
    def who(s, p, body=''):
        c = s.connection.getpeercert() if isinstance(s.connection, ssl.SSLSocket) else None; n = dict(x[0] for x in c['subject'])['commonName'] if c else 'nobody'
        if p.endswith('/moved'): s.say('', 302, Location='/key/end', Set_Cookie='key=1; Path=/')
        elif p.endswith('.p12'): s.send_response(200); b = open(D + '/' + p[5:], 'rb').read(); s.send_header('Content-Length', str(len(b))); s.end_headers(); s.wfile.write(b)
        else: s.say('%s|%s|%s|%s|%s' % (n, s.command, s.headers.get('Cookie', ''), s.headers.get('X-Own', ''), body), 200 if c else 400, **s.CORS)
    def do_OPTIONS(s): s.say('', 204 if s.connection.getpeercert() else 400, None, **s.CORS)
    def do_PUT(s): s.who(s.path, s.rfile.read(int(s.headers['Content-Length'])).decode())
    def do_POST(s):
        q = urllib.parse.parse_qs(s.rfile.read(int(s.headers['Content-Length'])).decode())
        s.say(PAGE % ('Hello', '<h2 id=h>Hello %s, password of %d letters</h2><p id=c>%s</p>' % (q.get('user', [''])[0], len(q.get('password', [''])[0]), s.headers.get('Cookie', ''))), Set_Cookie='signin=ya; Path=/; Max-Age=86400')
    def log_message(s, *a): pass
class S(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    # (that one side does not like the certificate of the other is what the test wants)
    def handle_error(s, *a): isinstance(sys.exc_info()[1], OSError) or super().handle_error(*a)
def tls(asks):
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(D + '/cert.pem', D + '/cert.key'); c.verify_mode = asks; c.load_verify_locations(D + '/clients.pem')
    t = S(('127.0.0.1', 0), H); t.socket = c.wrap_socket(t.socket, server_side=True, do_handshake_on_connect=False)
    threading.Thread(target=t.serve_forever, daemon=True).start(); return t.server_port
if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as t:
        D = sys.argv[1] if len(sys.argv) > 1 else t; certs.make(D)
        subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-keyout', 'cert.key', '-out', 'cert.pem', '-days', '2', '-subj', '/CN=web.test', '-config', 'c', '-extensions', 'old'], cwd=D, check=True, capture_output=True)
        w = S(('127.0.0.1', 0), H); print(w.server_port, tls(ssl.CERT_REQUIRED), tls(ssl.CERT_OPTIONAL), flush=True); w.serve_forever()
