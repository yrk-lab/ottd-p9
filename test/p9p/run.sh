#!/bin/bash
# run: build the game for Linux with the Plan 9 video driver and run it
# usage: [input=script] [shots='t...'] test/p9p/run.sh [openttd args...]

# A fast loop for the Plan 9 video driver: the translated OpenTTD, unit
# by unit (tr/buildtu.sh), built for Linux (mk SYS=linux: the system's
# C library, obj.linux) with the real draw shim (rt/draw.c, with
# kbdp9p.c) on plan9port's libdraw, and run with -v plan9: a window on
# this machine's display, through devdraw.  Only what changed is
# translated and compiled again.  Needs plan9port in $PLAN9 (default
# ~/plan9) and $DISPLAY.
#
# For tests, input=script plays a script once the window is up: each
# line "seconds xdotool-command", %w standing for the window, seconds
# counted from the window's start (as the screenshots), e.g.
#	20 mousemove --window %w 532 458 click 1
# shots='t...' (default 20) are the draw shim's screenshots,
# work/p9p/shot.t.ppm, made PNG as work/p9p/shot.t.png.  The game is
# stopped $runtime seconds (default 60) after the window is up.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../bin/ottddefs.sh"
export PLAN9=${PLAN9:-${HOME?}/plan9}
test -x "$PLAN9/bin/9c" || fatal "no plan9port in $PLAN9"
# libdraw runs devdraw by its name; last, as plan9port has its own
# sort, sed and date
PATH=$PATH:$PLAN9/bin
if test -n "${input-}"
then
	input=$(realpath "$input") || exit
fi
sys=linux "$here/../../tr/buildtu.sh" || exit
o=$work/tu/obj.linux

# a home with the base set: the game's data and personal directory
# is $HOME/lib/openttd
c=$work/p9p/run
{
	mkdir -p "$c/lib/openttd" &&
	ln -sfn "$data/openttd/baseset" "$c/lib/openttd/baseset"
} || exit
if ! test -f "$c/openttd.cfg"
then
	printf '[misc]\nsavegame_format = none\nprefer_sprite_font = true\n[gui]\nautosave = off\n' \
		>"$c/openttd.cfg" || exit
fi
cd "$o" || exit
if ! test -n "${input-}${shots-}"
then
	HOME=$c exec ./o.openttd -x -c "$c/openttd.cfg" -v plan9 \
		-s "${sound:-null}" -m null "$@"
fi

w=$work/p9p
rm -f "$w"/shot.*
HOME=$c p9drawshot=$w/shot p9drawshotat="${shots:-20}" \
	./o.openttd -x -c "$c/openttd.cfg" -v plan9 -s "${sound:-null}" \
	-m null "$@" >"$w/log" 2>&1 &
pid=$!
for i in $(seq 60)
do
	test -f "$w/shot.ready" && break
	sleep 1
done
if ! test -f "$w/shot.ready"
then
	kill $pid
	tail "$w/log"
	fatal 'no window'
fi
start=$(date +%s.%N)
win=$(xdotool search --pid $pid 2>/dev/null | tail -1)
if ! test -n "$win"
then
	win=$(xdotool search --name '^OpenTTD' | tail -1)
fi
if test -n "${input-}"
then
	while read -r t cmd
	do
		case $t in
		''|'#'*)
			continue
			;;
		esac
		now=$(date +%s.%N)
		sleep "$(echo "$start + $t - $now" | bc | sed 's/^-.*/0/')"
		echo "$t: $cmd"
		xdotool ${cmd//%w/$win}
	done <"$input"
fi
now=$(date +%s.%N)
sleep "$(echo "$start + ${runtime:-60} - $now" | bc | sed 's/^-.*/0/')"
kill $pid 2>/dev/null
wait $pid 2>/dev/null
for f in "$w"/shot.*.ppm
do
	if test -f "$f" && python3 "$here/ppm2png.py" "$f" "${f%.ppm}.png"
	then
		echo "screenshot: ${f%.ppm}.png"
	fi
done
