#!/bin/bash
cd "$(dirname "$0")/.."; . tools/dev/env.sh; mkdir -p shots; S=$PWD/shots
echo "SYS=$SYS"
# run <name> <data folder> <script after the home screen has come> [options]
run() { local n=$1 d=$2 s=$3; shift 3; timeout 200 target/quick/tinydroid --sys $SYS --data $d --log 4 --locale en-US "$@" --script "until tinydroid.home 30000; wait 2000; $s" > $S/$n.log 2>&1; echo "$n: exit $?"; tail -5 $S/$n.log; }
# scroll <name> <x> <from y> <to y>: a picture after each of five swipes
scroll() { local i o=""; for i in 1 2 3 4 5; do o="$o swipe $2 $3 $2 $4 400; wait 900; shot $S/$1-$i.png;"; done; echo "$o"; }
T=$(mktemp -d)
run phone $T/phone "key 22; key 22; key 66; wait 4000; $(scroll phone 360 1150 450)"
run tv $T/tv "key 22; key 66; wait 4000; shot $S/tv-0.png; $(scroll tv 960 950 350)" --tv
run wide $T/wide "key 22; key 22; key 66; wait 4000; $(scroll wide 640 650 200)" --size 1280x720
