#!/bin/bash
cd "$(dirname "$0")/.."; . tools/dev/env.sh; mkdir -p shots; S=$PWD/shots
echo "SYS=$SYS"
# run <name> <data folder> <script after the home screen has come> [options]
run() { local n=$1 d=$2 s=$3; shift 3; timeout 200 target/quick/tinydroid --sys $SYS --data $d --log 4 --locale en-US "$@" --script "until tinydroid.home 30000; wait 2000; $s" > $S/$n.log 2>&1; echo "$n: exit $?"; tail -5 $S/$n.log; }
# scroll <name> <x> <from y> <to y>: a picture after each of five swipes
scroll() { local i o=""; for i in 1 2 3 4 5; do o="$o swipe $2 $3 $2 $4 400; wait 900; shot $S/$1-$i.png;"; done; echo "$o"; }
T=$(mktemp -d)
w="swipe 640 600 640 300 600; wait 900;"
o=""; for i in 6 7; do o="$o $w shot $S/wide-$i.png;"; done
run wide $T/wide "key 22; key 22; key 66; wait 4000; $w $w $w $w $w $w $w $w $w $w $o" --size 1280x720
