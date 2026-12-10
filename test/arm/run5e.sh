#!/bin/bash
# run5e: run an rc script of this repository under 5e in a p9vm machine
# usage: test/arm/run5e.sh [script [var=value...]]

# The script (default test/arm/tests.rc: the unit tests for arm under
# 5e) runs in the instance $inst (default arm9f) of p9vm
# (https://github.com/yrk-lab/p9vm, $p9vm, default ~/p9vm), made by its
# first run in root $sys (default 9front) if it is not there, with this repository on /n/ottd and, for the
# game's data, the checkout $main (default ~/ottd-p9) on /n/main.  What
# it builds is in work/armrun/$inst, bound over /arm/lib and /arm/bin by
# the instance's namespace (cfg/$inst/ns): the root is not written, and
# instances of the same root run side by side.  The script's output is
# p9vm's work/$inst/log, printed.  First, on the host: arch=arm
# test/unit/tu.sh and test/unit/one.sh, which leave the trees
# (work/out/arm) and, in one.sh's, the native output (ref.out).
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
# defs' own out and work, not the caller's
out= work=
. "$repo/bin/defs.sh"
p9vm=${p9vm:-${HOME?}/p9vm}
inst=${inst:-arm9f}
main=${main:-${HOME?}/ottd-p9}
script=${1:-test/arm/tests.rc}
shift $(($# > 0 ? 1 : 0))
w=$repo/work/armrun/$inst
test -x "$p9vm/bin/run" || fatal "no p9vm in $p9vm"
test -f "$repo/$script" || fatal "no $script in the repository"

# the instance, in either root; p9vm's run makes a new one in $sys's
# (default 9front) on its first run, keeping the ns written here
c=$(ls -d "$p9vm"/*/cfg/"$inst" 2>/dev/null | sed 1q)
if ! test -n "$c"
then
	c=$p9vm/${sys:-9front}/cfg/$inst
fi
sys=${c%/cfg/*}
sys=${sys##*/}
if ! test -f "$c/ns"
then
	{
		mkdir -p "$c" &&
		cp "$p9vm/lib/ns" "$c/ns"
	} || exit
fi
if ! grep -q '^bind /mnt/host/ottd /n/ottd' "$c/ns"
then
	printf '%s\n' 'bind /mnt/host/ottd /n/ottd' \
		'bind /mnt/host/main /n/main' >>"$c/ns" || exit
fi
# 9front's root has no ARM libraries: the instance's own (9legacy's
# root has them)
lib="bind -bc /n/ottd/work/armrun/$inst/lib /arm/lib"
if [[ $c == */9front/cfg/* ]] && ! grep -q "^$lib" "$c/ns"
then
	printf '%s\n' "$lib" \
		"bind -bc /n/ottd/work/armrun/$inst/bin /arm/bin" >>"$c/ns" || exit
fi
mkdir -p "$w/lib" "$w/bin" "$w/log" || exit

# FreeType for 9front builds in a copy of the tree, sources only, as
# for amd64 (../vm/run9front.sh)
ftsrc=${ftsrc:-$repo/work/freetype}
test -d "$ftsrc" || fatal "no FreeType in $ftsrc: bin/setupottd.sh"
rsync -a --exclude .git --exclude '*.[5678]' --exclude '*.a[5678]' \
	--exclude p9ftopt.h "$ftsrc/" "$w/freetype/" || exit

# 5l needs 2 GB to link the game
sys=$sys host="ottd=$repo main=$main" mem=${mem:-2G} \
	"$p9vm/bin/run" "$inst" "ottd/$script" "$@"
st=$?
if grep -q 'DIFFERENT\|FAILED\|no tree' "$p9vm/work/$inst/log"
then
	exit 1
fi
exit $st
