#!/bin/bash
# run9front: build and run the translated OpenTTD on 9front under QEMU, and check it
# usage: [gui=1] [script=path] [keep=1] test/vm/run9front.sh

# It boots 9front diskless as instance ottdf of p9vm (bin/setupvm.sh
# 9front makes it; the root $nine/root), with this repository its host
# dir ottd, on /n/ottd, and runs build9front.rc.  That compiles work/tu
# (tr/translate.sh's C) there with plan9/mkfile, so a boot compiles only
# what changed, and nothing is copied: the data, base set and
# regression save are read where they are, the results written to
# work/9f.
#
# Checked:
# - the gate scenarios: their saves, normalized, go to work/gate/9front
#   and are compared with the reference build's (ref: the stock build,
#   ../gate/ref.sh);
# - FreeType loads every glyph of the game's fonts (fttest.rc);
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
# (built there) by this one's scripts.  With cxx=edg it builds and
# tests edg/build.sh's translation instead (edg/plan9/mkfile, objects
# in work/edg/obj.9front).
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../bin/defs.sh"
. "$here/vmdefs.sh"
f9=$work/9f
# 6l is killed for memory in 4G (p9vm's instance takes mem=)
export mem=${mem:-6G}
case $cxx in
cbe)
	test -f "$work/tu/units.game" || fatal 'no work/tu: run tr/translate.sh'
	;;
edg)
	test -f "$work/edg/out/amd64/units.game" || fatal 'no work/edg/out: run edg/build.sh'
	;;
*)
	fatal "cxx=$cxx: cbe or edg"
	;;
esac
vm 9front ottdf "$nine/root"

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

freetype 9front || exit

# with guiaudio=1, an Intel HDA card whose output QEMU records; 9front
# attaches the cards plan9.ini names (its pc64 kernel has HDA, not AC97)
audio=
if [ "${guiaudio-}" = 1 ]
then
	export qemu="-audiodev wav,id=snd0,path=$work/9front-audio.wav -device intel-hda -device hda-output,audiodev=snd0"
	audio=audio0=type=hda
fi
ticks=${ticks:-100000}
# cxx as build9front.rc's frontend: a name vars puts on the boot line
frontend=$cxx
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
		if python3 "$repo/test/vm/sheet.py" "$work/9front-screens.png" \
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

# the build's script loads them
if test -z "${script-}"
then
	echo '== fonts'
	fonts "$f9/results.txt" || fail=1
fi
echo '== dedicated server'
ded "$f9/ded/log" || fail=1
echo '== stops'
stops "$f9/results.txt" || fail=1
exit $fail
