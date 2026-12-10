#!/bin/bash
# run9legacy
#	Boot 9legacy (Plan 9 from Bell Labs, 4th edition, with the
#	9legacy patches) on amd64 under QEMU, as ../phase2/run9front.sh
#	boots 9front: instance ottdl of p9vm (../phase0/plan9/vm.sh), the
#	kernel 9k's k10f (a terminal), its root the CD image's tree on
#	the host (work/root: p9vm's setup, root=work/root
#	iso=work/9legacy.iso), served by u9fs, and this repository its
#	host dir ottd, on /n/ottd.  It runs $script (rc, a path in the
#	repository; default: say what the system is; with $ticks,
#	default 100000, as the reference saves), then turns off; saves the
#	script leaves in work/out (build.rc: the gate's) are compared with
#	the reference build's.  Its output is work/out.txt; the console
#	is p9vm's work/ottdl/console.
#	arch=386 boots the 386 terminal kernel instead (386/9pcf, 2 GB);
#	the tree and the rest are the same, and its compilers are 8c and
#	8l ($objtype is 386).  rc is on host port 17020 (vmport=17020
#	../phase2/vmsh), OpenTTD's port 3979 on 13980.  repo runs another
#	checkout's tree by this one's scripts.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../phase0/plan9/vm.sh"
repo=${repo:-$(cd "$here/.." && pwd)}
w=$repo/phase5/work
arch=${arch:-amd64}
[ -d "$w/root/rc" ] || { echo "run9legacy: no $w/root: p9vm's setup (see above)" >&2; exit 1; }
vm 9legacy ottdl "$w/root" 17020 17565 13980 'monitor=vesa vgasize=1024x768x32 mouseport=ps2'
[ $arch = 386 ] && export kernel=386/9pcf.elf mem=2G	# a 386 kernel maps less than 4 GB
script=${script:-phase5/probe.rc}
# what build.rc writes in: the translated tree's objects (FreeType's go
# in its own tree; 9front builds in a copy, freetype9f)
case $arch in
amd64)	mkdir -p "$repo/phase2/work/tu/obj.9legacy" "$repo/phase0/out/tu/t2/obj.9legacy" ;;
386)	mkdir -p "$repo/phase2/work/386/tu/obj.9legacy" "$repo/phase0/out/386/tu/t2/obj.9legacy" ;;
*)	echo "run9legacy: no architecture $arch: amd64 or 386" >&2; exit 1 ;;
esac
rm -f "$w/out.txt" "$w"/out/*.sav	# a save is this run's, or none (the gate below)
rm -f "$w/out/gui/shot.ready" "$w/out/ded/ready" "$w/out/ded/done"
ticks=${ticks:-100000} gui=${gui:-0} guiaudio=${guiaudio:-0} guirio=${guirio:-0} guitime=${guitime:-60}
timeout=${timeout:-600} "$p9vm/bin/run" ottdl "ottd/$script" \
	$(vars ticks gui guiaudio guirio guifocus guitime guishots keep) >/dev/null &
qemu=$!

player=
if [ -n "${guiinput:-}" ]; then
	guiinput=$(realpath "$guiinput")
	play "$w/out/gui/shot.ready" >"$w/input.log" 2>&1 &
	player=$!
fi
join "$w/out/ded" 13980 "$w/client"
wait $qemu
[ -z "$player" ] || kill $player 2>/dev/null

[ -f "$vmout/log" ] || { echo "run9legacy: no output; console in $vmout/console" >&2; tail -20 "$vmout/console" >&2; exit 1; }
cp "$vmout/log" "$w/out.txt"
cat "$w/out.txt"
fail=0
if ls "$w"/out/*.sav >/dev/null 2>&1; then
	echo "== gate"
	gate "$w/out" 9legacy || fail=1
fi
if [ -n "$client" ]; then
	echo "== dedicated server"
	ded "$w/out/ded/log" || fail=1
fi
if grep -q 'quit on interrupt\|did not quit\|killed by' "$w/out.txt"; then
	echo "== stops"
	stops "$w/out.txt" || fail=1
fi
exit $fail
