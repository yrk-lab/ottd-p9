#!/bin/bash
# run5e [script [var=value...]]
#	Run an rc script of this repository (default test/arm/tests.rc:
#	phase 0's tests for arm under 5e) in a p9vm machine
#	(https://github.com/yrk-lab/p9vm, $p9vm, default ~/p9vm): its
#	9front instance $inst (default arm9f), made here if it is not
#	there, with this repository on /n/ottd and, for what it reads of
#	another checkout's phase 1 work (the game's data), that checkout
#	on /n/main ($main, default ~/ottd-p9).  What it builds is in
#	work/$inst, bound over /arm/lib and /arm/bin by the instance's
#	namespace (cfg/$inst/ns): the root is not written, and instances
#	of the same root run side by side.  The script's output is
#	p9vm's work/$inst/log, printed.  First, on the host: arch=arm
#	../unit/tu.sh and tu/one.sh, which leave the trees
#	(../../work/out/arm) and, in one.sh's, the native output (ref.out).
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/../..")
out= work=
. "$repo/bin/common.sh"
p9vm=${p9vm:-$HOME/p9vm}
inst=${inst:-arm9f}
main=${main:-$HOME/ottd-p9}
script=${1:-arm/tests.rc}
shift $(($# > 0 ? 1 : 0))
w=$repo/work/armrun/$inst
[ -x "$p9vm/bin/run" ] || fatal "no p9vm in $p9vm"
[ -f "$repo/$script" ] || fatal "no $script in the repository"

# the instance, in either root (a 9legacy one, as arm9l, is made with
# p9vm's new -s 9legacy); a 9front one is made here
c=$(ls -d "$p9vm"/*/cfg/"$inst" 2>/dev/null | sed 1q)
if [ -z "$c" ]; then
	c=$p9vm/9front/cfg/$inst
	"$p9vm/bin/new" "$inst" ottd="$repo" main="$main" || exit 1
	sed -i 's/^mem=${mem:-1G}/mem=${mem:-2G}/' "$c/vm"	# 5l links the game
fi
grep -q "^bind /mnt/host/ottd /n/ottd" "$c/ns" ||
	printf '%s\n' "bind /mnt/host/ottd /n/ottd" "bind /mnt/host/main /n/main" >>"$c/ns"
# 9front's root has no ARM libraries: the instance's own (9legacy's
# root has them)
[[ $c == */9front/cfg/* ]] && ! grep -q "^bind -bc /n/ottd/work/armrun/$inst/lib /arm/lib" "$c/ns" &&
	printf '%s\n' "bind -bc /n/ottd/work/armrun/$inst/lib /arm/lib" "bind -bc /n/ottd/work/armrun/$inst/bin /arm/bin" >>"$c/ns"
mkdir -p "$w/lib" "$w/bin" "$w/log"

# FreeType for 9front builds in a copy of the tree, sources only, as
# for amd64 (../vm/run9front.sh)
ftsrc=${ftsrc:-$repo/work/freetype}
[ -d "$ftsrc" ] || fatal "no FreeType in $ftsrc: ../../bin/setupottd.sh"
rsync -a --exclude .git --exclude '*.[5678]' --exclude '*.a[5678]' --exclude p9ftopt.h \
	"$ftsrc/" "$w/freetype/"

"$p9vm/bin/run" "$inst" "ottd/$script" "$@"
st=$?
grep -q 'DIFFERENT\|FAILED\|no tree' "$p9vm/work/$inst/log" && exit 1
exit $st
