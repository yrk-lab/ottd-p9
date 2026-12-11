#!/bin/bash
# run9legacy: boot 9legacy under QEMU and run a script of this repository
# usage: [script=path] [arch=386] [ticks=n] test/vm/run9legacy.sh

# It boots 9legacy (Plan 9 from Bell Labs, 4th edition, with the
# 9legacy patches) on amd64, as run9front.sh boots 9front: instance
# ottdl of p9vm (bin/setupvm.sh 9legacy), the kernel 9k's k10f (a
# terminal), its root the CD image's tree on the host (work/9legacy/root:
# p9vm's setup, root=work/root iso=work/9legacy.iso), served by u9fs,
# and this repository its host dir ottd, on /n/ottd.  It runs $script
# (rc, a path in the repository; default: say what the system is; with
# $ticks, default 100000, as the reference saves), then turns off;
# saves the script leaves in work/9legacy/out (build9legacy.rc: the
# gate's) are compared with the reference build's.  Its output is
# work/9legacy/out.txt; the console is p9vm's work/ottdl/console.
# arch=386 boots the 386 terminal kernel instead (386/9pcf, 2 GB); the
# tree and the rest are the same, and its compilers are 8c and 8l
# ($objtype is 386).  rc is on host port 17020 (vmport=17020 vmsh),
# OpenTTD's port 3979 on 13980.  repo runs another checkout's tree by
# this one's scripts.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/vmdefs.sh"
. "$here/../../bin/defs.sh"
w=$repo/work/9legacy
arch=${arch:-amd64}
test -d "$w/root/rc" || fatal "no $w/root: p9vm's setup (see above)"
vm 9legacy ottdl "$w/root"
# a 386 kernel maps less than 4 GB
if [ "$arch" = 386 ]
then
	export kernel=386/9pcf.elf mem=2G
fi
script=${script:-test/vm/probe.rc}
# what build.rc writes in: the translated tree's objects (FreeType's go
# in its own tree; 9front builds in a copy, freetype9f)
case $arch in
amd64)
	mkdir -p "$repo/work/tu/obj.9legacy" "$repo/work/out/tu/t2/obj.9legacy"
	;;
386)
	mkdir -p "$repo/work/386/tu/obj.9legacy" \
		"$repo/work/out/386/tu/t2/obj.9legacy"
	;;
*)
	fatal "no architecture $arch: amd64 or 386"
	;;
esac || exit
# a save is this run's, or none (the gate below)
rm -f "$w/out.txt" "$w"/out/*.sav
rm -f "$w/out/gui/shot.ready" "$w/out/ded/ready" "$w/out/ded/done"
ticks=${ticks:-100000}
gui=${gui:-0}
guiaudio=${guiaudio:-0}
guirio=${guirio:-0}
guitime=${guitime:-60}
timeout=${timeout:-600} vmrun "ottd/$script" \
	$(vars ticks gui guiaudio guirio guifocus guitime guishots keep) >/dev/null &
qemu=$!

player=
if test -n "${guiinput-}"
then
	guiinput=$(realpath "$guiinput") || exit
	play "$w/out/gui/shot.ready" >"$w/input.log" 2>&1 &
	player=$!
fi
join "$w/out/ded" 13980 "$w/client"
wait $qemu
if test -n "$player"
then
	kill $player 2>/dev/null
fi

if ! test -f "$vmout/log"
then
	warn "no output; console in $vmout/console"
	tail -20 "$vmout/console" >&2
	exit 1
fi
{
	cp "$vmout/log" "$w/out.txt" &&
	cat "$w/out.txt"
} || exit
fail=0
if ls "$w"/out/*.sav >/dev/null 2>&1
then
	echo '== gate'
	gate "$w/out" 9legacy || fail=1
fi
if test -n "$client"
then
	echo '== dedicated server'
	ded "$w/out/ded/log" || fail=1
fi
if grep -q '^t2' "$w/out.txt"
then
	echo '== t2'
	if grep -q '^t2: 10 of 10' "$w/out.txt"
	then
		echo 't2: 10 of 10 as expected: PASS'
	else
		echo 't2: FAILED'
		fail=1
	fi
fi
if grep -q 'quit on interrupt\|did not quit\|killed by' "$w/out.txt"
then
	echo '== stops'
	stops "$w/out.txt" || fail=1
fi
exit $fail
