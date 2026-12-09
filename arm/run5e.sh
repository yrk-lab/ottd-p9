#!/bin/bash
# run5e [script [var=value...]]
#	Run an rc script of this repository (default arm/tests.rc:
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
#	../phase0/tu/test.sh and tu/one.sh, which leave the trees
#	(../phase0/out/arm), and run_phase0.sh's ref.out.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/..")
out= work=
. "$repo/phase0/common.sh"
p9vm=${p9vm:-$HOME/p9vm}
inst=${inst:-arm9f}
main=${main:-$HOME/ottd-p9}
script=${1:-arm/tests.rc}
shift $(($# > 0 ? 1 : 0))
w=$here/work/$inst
[ -x "$p9vm/bin/run" ] || fatal "no p9vm in $p9vm"
[ -f "$repo/$script" ] || fatal "no $script in the repository"

c=$p9vm/9front/cfg/$inst
if [ ! -d "$c" ]; then
	"$p9vm/bin/new" "$inst" ottd="$repo" main="$main" || exit 1
	sed -i 's/^mem=${mem:-1G}/mem=${mem:-2G}/' "$c/vm"	# 5l links the game
fi
grep -q "^bind -bc /n/ottd/arm/work/$inst/lib /arm/lib" "$c/ns" ||
	cat >>"$c/ns" <<EOF
bind /n/host/ottd /n/ottd
bind /n/host/main /n/main
bind -bc /n/ottd/arm/work/$inst/lib /arm/lib
bind -bc /n/ottd/arm/work/$inst/bin /arm/bin
EOF
mkdir -p "$w/lib" "$w/bin" "$w/log"

# FreeType for 9front builds in a copy of the tree, sources only, as
# for amd64 (../phase2/run9front.sh)
ftsrc=${ftsrc:-$repo/phase1/work/freetype}
[ -d "$ftsrc" ] || fatal "no FreeType in $ftsrc: ../phase1/setup.sh"
rsync -a --exclude .git --exclude '*.[5678]' --exclude '*.a[5678]' --exclude p9ftopt.h \
	"$ftsrc/" "$w/freetype/"

"$p9vm/bin/run" "$inst" "ottd/$script" "$@"
st=$?
grep -q 'DIFFERENT\|FAILED\|no tree' "$p9vm/work/$inst/log" && exit 1
exit $st
