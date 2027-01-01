#!/bin/bash
cd "$(dirname "$0")/.."; . tools/dev/env.sh; mkdir -p shots; S=$PWD/shots
echo "SYS=$SYS"
# run <name> <data folder> <script after the home screen has come> [options]
run() { local n=$1 d=$2 s=$3; shift 3; timeout 200 target/quick/tinydroid --sys $SYS --data $d --log 4 --locale en-US "$@" --script "until tinydroid.home 30000; wait 2000; $s" > $S/$n.log 2>&1; echo "$n: exit $?"; tail -5 $S/$n.log; }
# scroll <name> <x> <from y> <to y>: a picture after each of five swipes
scroll() { local i o=""; for i in 1 2 3 4 5; do o="$o swipe $2 $3 $2 $4 400; wait 900; shot $S/$1-$i.png;"; done; echo "$o"; }
T=$(mktemp -d)
up="swipe 360 1150 360 450 400; wait 900;"
# a phone: Landscape is chosen with a tap
run phone $T/phone "key 22; key 22; key 66; wait 4000; $up $up $up $up shot $S/1-before.png; tap 300 1010; wait 3000; shot $S/2-landscape-chosen.png"
# the same folder again: is it kept?
run kept $T/phone "shot $S/3-next-start-home.png"
# the same folder as a television
run kept-tv $T/phone "shot $S/4-same-folder-tv.png" --tv
# a screen that is wider than it is tall from the start
w="swipe 640 650 640 200 400; wait 900;"
run wide $T/wide "key 22; key 22; key 66; wait 4000; $w $w $w $w $w $w $w shot $S/5-wide-7.png; $w shot $S/6-wide-8.png; $w shot $S/7-wide-9.png" --size 1280x720
