#!/bin/bash
# news.sh <tinydroid binary> <image>: the home screen says that there is a newer Tinydroid. It asks once a day, tells nothing about this computer, believes nothing but a version, and can be told to stop.
B=$(realpath "$1"); I=$(realpath "$2"); cd "$(dirname "$0")/.."; T=$(mktemp -d); N=0; F=0; P=$T/d/data/system/prefs; OUT=${O:-target/tests}; mkdir -p $T/d/data/app $T/d/data/system $OUT; : > $T/got; : > $P
# the server has a certificate that only this image trusts
cp -al $I $T/i 2> /dev/null || { rm -rf $T/i; cp -a $I $T/i; }; openssl req -x509 -newkey rsa:2048 -nodes -keyout $T/key.pem -out $T/cert.pem -days 2 -subj /CN=news.test -addext subjectAltName=IP:10.0.2.2 2> $T/openssl.log
cp $T/cert.pem $T/i/system/etc/security/cacerts/$(openssl x509 -in $T/cert.pem -noout -subject_hash_old).0; I=$T/i
# what it answers stands in the file "say": a number, and the address
python3 - $T > /dev/null 2> $T/server <<'S' &
import http.server, json, ssl, sys
T = sys.argv[1]
class H(http.server.BaseHTTPRequestHandler):
    def any(s):
        with open(T + '/got', 'a') as f: f.write(json.dumps([s.command, s.path, {k.lower(): v for k, v in s.headers.items()}]) + '\n')
        n, *to = open(T + '/say').read().split()
        s.send_response(int(n)); [s.send_header('Location', t) for t in to]; s.send_header('Content-Length', '0'); s.end_headers()
    do_GET = do_HEAD = do_POST = any
c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(T + '/cert.pem', T + '/key.pem')
h = http.server.HTTPServer(('127.0.0.1', 0), H); h.socket = c.wrap_socket(h.socket, server_side=True); open(T + '/port', 'w').write(str(h.server_port)); h.serve_forever()
S
W=$!; trap 'kill $W; [ $F = 0 ] && rm -r $T' EXIT; until [ -s $T/port ]; do sleep 0.1; done; TO="https://10.0.2.2:$(cat $T/port)/latest"; TAG=https://github.com/zhinea/tinydroid/releases/tag
ok() { if eval "$2"; then N=$((N + 1)); else F=$((F + 1)); echo "FAILED: $1"; tail -8 $T/log | cut -c1-200; tail -2 $T/got | cut -c1-400; cat $P; fi; }
home() { $B --sys $I --data $T/d --net --locale en-US --log 4 "${@:2}" --script "until tinydroid.home 20000; $1" > $T/log 2>&1; }
says() { echo "$@" > $T/say; }
got() { wc -l < $T/got; }
told() { grep -qF "views: " $T/log && grep -q "views: .*\"Tinydroid $1 is available\"" $T/log; }
quiet() { grep -q 'views: ' $T/log && ! grep -q 'views: .*is available"' $T/log; }
again() { sed -i s/^news-next=.*/news-next=0/ $P; }
# the middle of the view that has this in its line
at() { grep "views: .*$1" $T/log | tail -1 | sed -E 's/.* ([0-9]+),([0-9]+) ([0-9]+)x([0-9]+) .*/\1 \2 \3 \4/' | awk '{ print $1 + $3 / 2, $2 + $4 / 2 }'; }
says 302 $TAG/v9.9.9
# ---- who asks ----
home "wait 4000; views"; ok "a Tinydroid that is no package asks nobody" "quiet && [ $(got) = 0 ] && ! grep -q ^news $P"
export TINYDROID_NEWS="$TO 1.10.3"
home "wait 4000; views" --no-stats; ok "nor does one with --no-stats" "quiet && [ $(got) = 0 ]"
home "wait 4000; views" --offline; ok "nor one without a network" "quiet && [ $(got) = 0 ]"
# ---- what it asks, and how often ----
home "wait 5000; views; shot $OUT/news.png; mem"; ok "the first time it asks and says it" "told 9.9.9 && [ $(got) = 1 ]"
ok "it asks for an address only, and says nothing about itself" "python3 -I -c \"
import json; m, p, h = json.loads(open('$T/got').readline())
assert (m, p, h.pop('user-agent')) == ('HEAD', '/latest', 'tinydroid') and set(h) <= {'host', 'connection', 'accept-encoding'}, (m, p, h)\""
home "wait 1000; views"; ok "the next time it knows that already" "told 9.9.9"; LINK=$(at 'Tinydroid 9.9.9 is available') AWAY=$(at '(Close)')
home "wait 4000; views"; ok "and asks no more on this day" "told 9.9.9 && [ $(got) = 1 ]"
home "wait 300; tap $LINK; wait 1500"; ok "a tap opens the page, in the browser of this computer" "grep -qF 'Other(\"url $TO\")' $T/log"
# ---- put away ----
home "wait 300; tap $AWAY; wait 500; views"; ok "the cross puts it away" "quiet && ! grep -q 'Other(.url' $T/log && grep -qx news-away=9.9.9 $P"
again; home "wait 4000; views"; ok "and it stays away, also when the same one is heard of again" "quiet && [ $(got) = 2 ]"
says 302 $TAG/v9.10.0; again; home "wait 4000; views"; ok "until there is another one" "told 9.10.0 && [ $(got) = 3 ]"
# ---- what is newer ----
for v in 1.10.3 1.9.99 0.99.99; do says 302 $TAG/v$v; again; home "wait 4000; views"; ok "$v is not newer than 1.10.3" "quiet && grep -qx news-version=$v $P"; done
says 302 $TAG/v1.10.12; again; home "wait 4000; views"; ok "1.10.12 is" "told 1.10.12"
G=$(got); for a in "302 https://github.com/someone/else/releases/tag/v99.0.0" "302 http://github.com/zhinea/tinydroid/releases/tag/v99.0.0" "302 $TAG/v99.0.0-<b>x</b>" "302 $TAG/v99999999.0.0" "200 $TAG/v99.0.0" 302 503; do
  says $a; again; home "wait 4000; views"; G=$((G + 1)); ok "nothing is made of \"$a\"" "told 1.10.12 && [ $(got) = $G ] && grep -qx news-version=1.10.12 $P"
done
home "wait 4000"; ok "a server that is busy is not asked again at once" "[ $(got) = $G ]"
H=$(($(date +%s) / 3600)); ok "but in an hour" "[ \$(sed -n s/^news-next=//p $P) -le $((H + 1)) ]"
sed -i s/^news-next=.*/news-next=99999999/ $P; home "wait 4000"; ok "a clock that was wrong keeps it from nothing" "[ $(got) = $((G + 1)) ]"
# ---- the settings, on a screen that shows all of them at once (they are the second one on the home screen) ----
rows() { home "wait 300; tap 276 693; wait 700; $1" --size 720x8000; }
rows views; ROW=$(at '(Tell me about new versions)') OPEN=$(at '(Tinydroid 1.10.12 is available)'); G=$(got)
rows "tap $OPEN; wait 500"; ok "the settings lead to the page, too" "grep -qF 'Other(\"url $TO\")' $T/log"
rows "tap $ROW; wait 300"; again; home "wait 4000; views"; ok "turned off there, nobody is asked and nothing is said" "grep -qx news=0 $P && quiet && [ $(got) = $G ]"
# When the version above it disappears, the switch moves up.
rows views; ROW=$(at '(Tell me about new versions)')
rows "tap $ROW; wait 300"; home "wait 4000; views"; ok "on again there" "! grep -q ^news= $P && [ $(got) = $((G + 1)) ]"
# ---- what it costs: the home screen after it has asked, and one that does not ask ----
says 302 $TAG/v1.10.3; again; home "wait 9000; mem"; A=$(grep -v ' [VDIWE] ' $T/log | tail -3 | tr '\n' ' '); TINYDROID_NEWS= home "wait 9000; mem"; echo "asked: $A"; echo "not asked: $(grep -v ' [VDIWE] ' $T/log | tail -3 | tr '\n' ' ')"
echo "news: $N ok, $F failed"; [ $F = 0 ]
