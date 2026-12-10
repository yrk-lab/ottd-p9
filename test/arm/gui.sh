#!/bin/bash
# gui: the GUI smoke test for arm under 5e, input played through QEMU
# usage: test/arm/gui.sh [input] [var=value...]

# run5e.sh runs test/arm/gui.rc in the p9vm instance ($inst, default
# arm9f) with a screen (1024x768, vesa, a PS/2 mouse) and, once the
# game's window is up (work/armrun/$inst/gui/shot.ready), the input file
# is played through QEMU's monitor (as ../vm/run9front.sh's guiinput),
# a line a step, timed in seconds from then:
#	t at x y	the mouse to x y (from the top left)
#	t click		the left button
#	t shot		the screen: work/armrun/$inst/gui/screen.t.png
#	t command	any other monitor command (sendkey right 2000)
# The variables go to the boot line (guitime: gui.rc's).
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
# defs' own out and work, not the caller's
out= work=
. "$repo/bin/defs.sh"
p9vm=${p9vm:-${HOME?}/p9vm}
inst=${inst:-arm9f}
input=
if [ $# -gt 0 ] && [[ $1 != *=* ]]
then
	input=$(realpath "$1") || exit
	shift
fi
d=$repo/work/armrun/$inst/gui
mon=$p9vm/work/$inst/mon
rm -f "$d/shot.ready" "$d"/screen.*.png

"$here/run5e.sh" test/arm/gui.rc vgasize=1024x768x32 monitor=vesa \
	mouseport=ps2 "$@" &
vm=$!

m()
{
	echo "$*" | socat - "UNIX-CONNECT:$mon" >/dev/null 2>&1
}
# the mouse, relative, by steps of at most 10
move()
{
	local dx=$1 dy=$2 sx sy
	while [ $dx -ne 0 ] || [ $dy -ne 0 ]
	do
		sx=$((dx > 10 ? 10 : (dx < -10 ? -10 : dx)))
		sy=$((dy > 10 ? 10 : (dy < -10 ? -10 : dy)))
		m mouse_move $sx $sy
		dx=$((dx - sx))
		dy=$((dy - sy))
	done
}

if test -n "$input"
then
	while kill -0 $vm 2>/dev/null && ! test -f "$d/shot.ready"
	do
		sleep 2
	done
	start=$(date +%s.%N)
	while read -r t cmd
	do
		case $t in
		''|'#'*)
			continue
			;;
		esac
		kill -0 $vm 2>/dev/null || break
		now=$(date +%s.%N)
		sleep "$(echo "$start + $t - $now" | bc | sed 's/^-.*/0/')"
		echo "$t: $cmd"
		set -- $cmd
		case $1 in
		at)
			move -2000 -2000
			move $2 $3
			;;
		click)
			m mouse_button 1
			sleep 0.2
			m mouse_button 0
			;;
		shot)
			m screendump "$d/screen.$t.ppm"
			sleep 2
			python3 "$repo/test/p9p/ppm2png.py" "$d/screen.$t.ppm" \
				"$d/screen.$t.png" &&
				rm -f "$d/screen.$t.ppm"
			;;
		*)
			m "$cmd"
			;;
		esac
	done <"$input"
fi
wait $vm
