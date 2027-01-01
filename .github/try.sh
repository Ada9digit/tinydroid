#!/bin/bash
cd "$(dirname "$0")/.."; . tools/dev/env.sh; mkdir -p shots; S=$PWD/shots
echo "SYS=$SYS"
# run <name> <data folder> <script after the home screen has come> [options]
run() { local n=$1 d=$2 s=$3; shift 3; timeout 200 target/quick/tinydroid --sys $SYS --data $d --log 4 --locale en-US "$@" --script "until tinydroid.home 30000; wait 2000; $s" > $S/$n.log 2>&1; echo "$n: exit $?"; tail -5 $S/$n.log; }
down="key 20; key 20; key 20; key 20"
open="shot $S/NAME-home.png; key 22; key 22; key 66; wait 4000; shot $S/NAME-settings.png; $down; wait 800; shot $S/NAME-down.png"
T=$(mktemp -d)
run phone $T/phone "${open//NAME/phone}"
run tv $T/tv "${open//NAME/tv}" --tv
run wide $T/wide "${open//NAME/wide}" --size 1280x720
# a phone that was left lying, and then the same folder as a television
mkdir -p $T/kept; cp -r $T/phone/. $T/kept/
