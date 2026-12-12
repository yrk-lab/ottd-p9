#!/bin/bash
# run9front: build and run the translated OpenTTD on 9front under QEMU, and check it
# usage: [gui=1] [script=path] [keep=1] test/vm/run9front.sh

# It boots 9front diskless as instance ottdf of p9vm (bin/setupvm.sh
# 9front makes it; the root $nine/root), with this repository its host
# dir ottd, on /n/ottd, and runs build9front.rc.  That compiles work/tu
# (tr/buildtu.sh's translation) with mk SYS=9front, so a boot compiles
# only what changed, and nothing is copied: the data, base set and
# regression save are read where they are, the results written to
# work/9f.  Run tr/buildtu.sh and test/gate/gate.sh run ... tr first.
#
# Checked:
# - the socket tests (../unit/net), translated, against their output
#   on Linux;
# - the gate scenarios: their saves, normalized, go to work/gate/9front
#   and are compared with the reference build's (ref: the stock build,
#   ../gate/ref.sh);
# - with gui=1, the Plan 9 video driver on the bare screen (VGA, no
#   rio) for $guitime seconds (default 120): the screen (topng) is
#   work/9front-screen.t.png $guishots seconds after the draw shim's
#   window is up (default 20).  With guiinput=script, input is sent
#   through QEMU's monitor once the window is up, a line "seconds
#   command" at a time (vmdefs.sh's play).  With guirio=1 the game runs
#   in a rio window (800x600 at 40,40) and with guiresize=n is made
#   960x700 after n seconds; with guifocus='t1 t2' a second window (at
#   860,40) is opened t1 seconds after rio starts, and the game's made
#   current at t2.  With fonts=truetype the game's TrueType fonts
#   through FreeType (the tests have the sprite font: their positions
#   are measured with it); guiaudio=1 the game has the Plan 9 sound and
#   music drivers and QEMU an Intel HDA card, whose output is
#   work/9front-audio.wav;
# - a dedicated server: once it is up, the stock Linux build joins it
#   as a client through QEMU's port forward (host port 13979) for
#   $clienttime seconds (default 60); the server must report the client
#   joined and was not dropped, and neither side a desync.
#
# While it runs, vmsh is a shell in the VM and vmfs reads its namespace
# (/proc, /net, /dev/kmesg...) with plan9port's 9p; the QEMU monitor is
# p9vm's work/ottdf/mon (screendump file.ppm: the screen), the console
# work/ottdf/console.  With script=path (in the repository) that rc
# script runs instead of build9front.rc (srctest.rc, the source
# bundle's test); its output is work/9f/results.txt.  With keep=1 the
# VM stays up after build9front.rc, for a look around: vmsh 'echo
# reboot >/dev/reboot' ends it.  repo runs another checkout's tree
# (built there) by this one's scripts.  With fe=edg it builds and
# tests edg/build.sh's translation instead (edg/plan9/mkfile, objects
# in work/edg/obj.9front), without the socket tests, which are the cbe
# runtime's.
here=$(cd "$(dirname "$0")" && pwd)
# defs' own out and work, not the caller's
out= work=
. "$here/../../bin/defs.sh"
. "$here/vmdefs.sh"
f9=$work/9f
case $fe in
cbe)
	test -f "$work/tu/mkfile" || fatal 'no work/tu: run tr/buildtu.sh'
	obj=$work/tu/obj.9front
	;;
edg)
	test -f "$work/edg/out/amd64/units.game" || fatal 'no work/edg/out: run edg/build.sh'
	obj=$work/edg/obj.9front
	# 6l is killed for memory in 4G (p9vm's instance takes mem=)
	export mem=${mem:-6G}
	;;
*)
	fatal "fe=$fe: cbe or edg"
	;;
esac
vm 9front ottdf "$nine/root"

# the socket tests: translated as a whole (each written only if it
# changed), and their output on Linux (the native program in $t, not
# /dev/shm: a container's is noexec)
t=$work/nettest
mkdir -p "$t" || exit
for f in "$repo"/test/unit/net/*.c
do
	[ "$fe" = cbe ] || break
	n=$(basename "${f%.c}")
	s=/dev/shm/nettest.$$
	{
		clang-17 $cflags -S -emit-llvm "$f" -o "$s.ll" &&
		opt-17 -passes=internalize,globaldce --internalize-public-api-list=main \
			"$s.ll" -S -o "$s.pruned.ll" \
			&&
		"$cbe" -cbe-explicit-padding -cbe-plan9 "$s.pruned.ll" -o "$s.cbe.c" &&
		python3 "$repo/tr/lower.py" --libc <"$s.cbe.c" >"$s.c" &&
		gcc -O1 -U_FORTIFY_SOURCE -o "$t/$n.native" "$f"
	} || fatal "cannot translate $f"
	cmp -s "$s.c" "$t/$n.c" || cp "$s.c" "$t/$n.c"
	timeout 60 "$t/$n.native" >"$t/$n.expected" 2>&1
	rm -f "$s".*
done

# what build9front.rc runs, and where it leaves the results
{
	rm -rf "${f9:?}" &&
	mkdir -p "$f9/ded" &&
	printf '[misc]\nsavegame_format = none\nprefer_sprite_font = true\n[gui]\nautosave = off\n[network]\nserver_name = 9front\n' \
		>"$f9/ded/openttd.cfg"
} || exit
# the tests' positions are measured with the sprite font; fonts=truetype
# for FreeType's own (issue #20)
sprite=true
if [ "${fonts-}" = truetype ]
then
	sprite=false
fi
if test -n "${gui-}"
then
	# autosave_on_exit: in a game, the interrupt quits (with a save)
	# instead of asking
	{
		mkdir -p "$f9/gui" &&
		printf '[misc]\nsavegame_format = none\nprefer_sprite_font = %s\n[gui]\nautosave = off\nautosave_on_exit = true\n' \
			$sprite >"$f9/gui/openttd.cfg"
	} || exit
fi

# FreeType for 9front builds in a copy of the tree, sources only: the
# tree itself is 9legacy's (run9legacy.sh), whose objects are another
# compiler's
{
	mkdir -p "$obj" &&
	rsync -a \
		--exclude .git \
		--exclude '*.6' \
		--exclude '*.a6' \
		--exclude p9ftopt.h \
		"$repo/work/freetype/" "$repo/work/freetype9f/"
} || exit

# with guiaudio=1, an Intel HDA card whose output QEMU records; 9front
# attaches the cards plan9.ini names (its pc64 kernel has HDA, not AC97)
audio=
if [ "${guiaudio-}" = 1 ]
then
	export qemu="-audiodev wav,id=snd0,path=$work/9front-audio.wav -device intel-hda -device hda-output,audiodev=snd0"
	audio=audio0=type=hda
fi
ticks=${ticks:-100000}
# fe as build9front.rc's frontend: a name vars puts on the boot line
frontend=$fe
netdebug=${netdebug:-3}
timeout=${timeout:-7200} \
	vmrun "ottd/${script:-test/vm/build9front.rc}" objtype=amd64 NPROC=2 $audio \
	$(vars frontend ticks guitime guishots guirio guiresize guifocus guiaudio netdebug keep) >/dev/null &
qemu=$!

player=
if test -n "${gui-}" && test -n "${guiinput-}"
then
	guiinput=$(realpath "$guiinput") || exit
	play "$f9/gui/shot.ready" >"$work/input.log" 2>&1 &
	player=$!
fi
join "$f9/ded" 13979 "$work/client"
wait $qemu
if test -n "$player"
then
	kill $player 2>/dev/null
fi

test -f "$vmout/log" || fatal "no results; console in $vmout/console"
{
	cp "$vmout/log" "$f9/results.txt" &&
	cat "$f9/results.txt"
} || exit

fail=0
echo '== socket tests'
for f in "$t"/*.expected
do
	[ "$fe" = cbe ] || break
	n=$(basename "${f%.expected}")
	if cmp -s "$f" "$f9/$n.out"
	then
		echo "$n: PASS"
	else
		echo "$n: DIFFERENT"
		diff "$f" "$f9/$n.out" | sed 20q
		fail=1
	fi
done

echo '== gate'
gate "$f9/gate" 9front || fail=1

if test -n "${gui-}"
then
	echo '== video driver'
	rm -f "$work"/9front-screen*.png
	if ls "$f9"/gui/screen.*.png >/dev/null 2>&1
	then
		for f in "$f9"/gui/screen.*.png
		do
			t=${f%.png}
			t=${t##*.}
			if cp "$f" "$work/9front-screen.$t.png"
			then
				echo "screenshot: $work/9front-screen.$t.png"
			fi
		done
		if python3 "$repo/test/p9p/sheet.py" "$work/9front-screens.png" \
		  "$work"/9front-screen.*.png 2>/dev/null
		then
			echo "all: $work/9front-screens.png"
		fi
	else
		echo 'no screenshot'
		tail -10 "$f9/gui/log" 2>/dev/null
		fail=1
	fi
fi

echo '== dedicated server'
ded "$f9/ded/log" || fail=1
echo '== stops'
stops "$f9/results.txt" || fail=1
exit $fail
