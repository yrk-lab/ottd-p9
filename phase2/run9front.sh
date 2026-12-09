#!/bin/bash
# run9front
#	Build and run the translated OpenTTD on real 9front, in place:
#	boot 9front diskless under QEMU, as instance ottdf of p9vm
#	(../phase0/plan9/vm.sh; the root $nine/root, made the first
#	time), with this repository its host dir ottd, on /n/ottd, and
#	run build.rc.  build.rc compiles work/tu (buildtu.sh's
#	translation) with mk SYS=9front, so a boot compiles only what
#	changed, and nothing is copied: the data, base set and
#	regression save are read where they are, the results written to
#	work/9f.  Run buildtu.sh and ../phase1/gate.sh run ... tr first.
#
#	Checked:
#	- the socket tests (../phase0/tests_net), translated, against
#	  their output on Linux;
#	- the gate scenarios: their saves, normalized, go to
#	  ../phase1/out/9front and are compared with the reference
#	  build's (ref: the stock build, ../phase1/build_ref.sh);
#	- with gui=1, the Plan 9 video driver on the bare screen (VGA, no
#	  rio) for $guitime seconds (default 120): the screen (topng) is
#	  work/9front-screen.t.png $guishots seconds after the draw shim's
#	  window is up (default 20).  With guiinput=script, input is
#	  sent through QEMU's monitor once the window is up, a line
#	  "seconds command" at a time (vm.sh's play).
#	  With guirio=1 the game runs in a rio window (800x600 at 40,40)
#	  and with guiresize=n is made 960x700 after n seconds; with
#	  guifocus="t1 t2" a second window (at 860,40) is opened t1
#	  seconds after rio starts, and the game's made current at t2.  With
#	  fonts=truetype the game's TrueType fonts through FreeType (the
#	  tests have the sprite font: their positions are measured with it);
#	  guiaudio=1 the game has the Plan 9 sound and music drivers and
#	  QEMU an Intel HDA card, whose output is work/9front-audio.wav;
#	- a dedicated server: once it is up, the stock Linux build joins
#	  it as a client through QEMU's port forward (host port 13979)
#	  for $clienttime seconds (default 60); the server must report the
#	  client joined and was not dropped, and neither side a desync.
#
#	While it runs, ./vmsh is a shell in the VM and ./vmfs reads its
#	namespace (/proc, /net, /dev/kmesg...) with plan9port's 9p; the
#	QEMU monitor is p9vm's work/ottdf/mon (screendump file.ppm: the
#	screen), the console work/ottdf/console.
#	With script=path (in the repository) that rc script runs instead
#	of build.rc (../phase6/srctest.rc, the source bundle's test); its
#	output is work/9f/results.txt.
#	With keep=1 the VM stays up after build.rc, for a look around:
#	./vmsh 'echo reboot >/dev/reboot' ends it.  repo runs another
#	checkout's tree (built there) by this one's scripts.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out= work=
. "$here/../phase0/common.sh"
. "$here/../phase0/plan9/vm.sh"
p0=$top
repo=${repo:-$(realpath "$here/..")}
here=$repo/phase2
f9=$here/work/9f
[ -f "$here/work/tu/mkfile" ] || fatal "no work/tu: run buildtu.sh"
[ -d "$nine/root/rc" ] || fatal "no 9front in $nine: run ../phase0/plan9/setup_9front.sh"
vm 9front ottdf "$nine/root" 17019 17564 13979 'vgasize=1024x768x32 monitor=vesa mouseport=ps2intellimouse'

# the socket tests: translated as ../phase0/plan9/p9check.sh does (each
# written only if it changed), and their output on Linux
t=$here/work/nettest
mkdir -p "$t"
for f in "$p0"/tests_net/*.c; do
	n=$(basename "${f%.c}")
	s=/dev/shm/nettest.$$
	clang-17 $cflags -S -emit-llvm "$f" -o "$s.ll" &&
	opt-17 -passes=internalize,globaldce --internalize-public-api-list=main "$s.ll" -S -o "$s.pruned.ll" &&
	"$cbe" -cbe-explicit-padding "$s.pruned.ll" -o "$s.cbe.c" &&
	python3 "$p0/plan9/lower.py" --libc <"$s.cbe.c" >"$s.c" &&
	gcc -O1 -U_FORTIFY_SOURCE -o "$s.native" "$f" ||
		fatal "cannot translate $f"
	cmp -s "$s.c" "$t/$n.c" || cp "$s.c" "$t/$n.c"
	timeout 60 "$s.native" >"$t/$n.expected" 2>&1
	rm -f "$s".*
done

# what build.rc runs, and where it leaves the results
rm -rf "${f9:?}"
mkdir -p "$f9/ded"
printf '[misc]\nsavegame_format = none\nprefer_sprite_font = true\n[gui]\nautosave = off\n[network]\nserver_name = 9front\n' \
	>"$f9/ded/openttd.cfg"
# the tests' positions are measured with the sprite font; fonts=truetype
# for FreeType's own (issue #20)
sprite=true
[ "${fonts:-}" = truetype ] && sprite=false
if [ -n "${gui:-}" ]; then
	mkdir -p "$f9/gui"
	# autosave_on_exit: in a game, the interrupt quits (with a save) instead of asking
	printf '[misc]\nsavegame_format = none\nprefer_sprite_font = %s\n[gui]\nautosave = off\nautosave_on_exit = true\n' $sprite >"$f9/gui/openttd.cfg"
fi

mkdir -p "$here/work/tu/obj.9front"
# FreeType for 9front builds in a copy of the tree, sources only: the
# tree itself is 9legacy's (../phase5), whose objects are another compiler's
rsync -a --exclude .git --exclude '*.6' --exclude '*.a6' --exclude p9ftopt.h \
	"$repo/phase1/work/freetype/" "$repo/phase1/work/freetype9f/"

# with guiaudio=1, an Intel HDA card whose output QEMU records; 9front
# attaches the cards plan9.ini names (its pc64 kernel has HDA, not AC97)
audio=
if [ "${guiaudio:-}" = 1 ]; then
	export qemu="-audiodev wav,id=snd0,path=$here/work/9front-audio.wav -device intel-hda -device hda-output,audiodev=snd0"
	audio=audio0=type=hda
fi
ticks=${ticks:-100000} netdebug=${netdebug:-3}
timeout=${timeout:-7200} "$p9vm/bin/run" ottdf "ottd/${script:-phase2/build.rc}" objtype=amd64 NPROC=2 $audio \
	$(vars ticks guitime guishots guirio guiresize guifocus guiaudio netdebug keep) >/dev/null &
qemu=$!

player=
if [ -n "${gui:-}" ] && [ -n "${guiinput:-}" ]; then
	guiinput=$(realpath "$guiinput")
	play "$f9/gui/shot.ready" >"$here/work/input.log" 2>&1 &
	player=$!
fi
join "$f9/ded" 13979 "$here/work/client"
wait $qemu
[ -z "$player" ] || kill $player 2>/dev/null

[ -f "$vmout/log" ] || fatal "no results; console in $vmout/console"
cp "$vmout/log" "$f9/results.txt"
cat "$f9/results.txt"

fail=0
echo "== socket tests"
for f in "$t"/*.expected; do
	n=$(basename "${f%.expected}")
	if cmp -s "$f" "$f9/$n.out"; then
		echo "$n: PASS"
	else
		echo "$n: DIFFERENT"
		diff "$f" "$f9/$n.out" | sed 20q
		fail=1
	fi
done

echo "== gate"
gate "$f9/gate" 9front || fail=1

if [ -n "${gui:-}" ]; then
	echo "== video driver"
	rm -f "$here"/work/9front-screen*.png
	if ls "$f9"/gui/screen.*.png >/dev/null 2>&1; then
		for f in "$f9"/gui/screen.*.png; do
			t=${f%.png}
			t=${t##*.}
			cp "$f" "$here/work/9front-screen.$t.png" &&
				echo "screenshot: $here/work/9front-screen.$t.png"
		done
		python3 "$repo/phase3/sheet.py" "$here/work/9front-screens.png" "$here"/work/9front-screen.*.png 2>/dev/null &&
			echo "all: $here/work/9front-screens.png"
	else
		echo "no screenshot"
		tail -10 "$f9/gui/log" 2>/dev/null
		fail=1
	fi
fi

echo "== dedicated server"
ded "$f9/ded/log" || fail=1
echo "== stops"
stops "$f9/results.txt" || fail=1
exit $fail
