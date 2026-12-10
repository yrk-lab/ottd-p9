#!/bin/bash
# Run an rc script of this repository (default arm/tests.rc, phase 0's arm tests under 5e) in a p9vm instance.
# usage: [inst=arm9f] [timeout=s] run5e.sh [script [var=value...]]
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/..")
out= work=
. "$repo/phase0/common.sh"
p9vm=${p9vm:-${HOME?}/p9vm}
inst=${inst:-arm9f}
# the checkout whose phase 1 work (the game's data) the scripts read, on /n/main
main=${main:-${HOME?}/ottd-p9}
script=${1:-arm/tests.rc}
shift $(($# > 0 ? 1 : 0))
# what the instance builds (ARM libraries, 5e, FreeType), bound over
# /arm/lib and /arm/bin by its namespace, so the root is not written
# and instances of one root run side by side
w=$here/work/$inst
test -x "$p9vm/bin/run" || fatal "no p9vm in $p9vm"
test -f "$repo/$script" || fatal "no $script in the repository"

# the instance, in either root (a 9legacy one, as arm9l, is made with
# p9vm's new -s 9legacy); a 9front one is made here
c=$(ls -d "$p9vm"/*/cfg/"$inst" 2>/dev/null | sed 1q)
if test -z "$c"
then
	c=$p9vm/9front/cfg/$inst
	"$p9vm/bin/new" "$inst" ottd="$repo" main="$main" || exit
	# 5l links the game in it
	sed -i 's/^mem=${mem:-1G}/mem=${mem:-2G}/' "$c/vm"
fi
grep -q '^bind /mnt/host/ottd /n/ottd' "$c/ns" ||
	printf '%s\n' 'bind /mnt/host/ottd /n/ottd' 'bind /mnt/host/main /n/main' >>"$c/ns"
# 9front's root has no ARM libraries: the instance's own (9legacy's
# root has them)
if [[ $c == */9front/cfg/* ]] && ! grep -q "^bind -bc /n/ottd/arm/work/$inst/lib /arm/lib" "$c/ns"
then
	printf '%s\n' "bind -bc /n/ottd/arm/work/$inst/lib /arm/lib" "bind -bc /n/ottd/arm/work/$inst/bin /arm/bin" >>"$c/ns"
fi
mkdir -p "$w/lib" "$w/bin" "$w/log" || exit

# FreeType for 9front builds in a copy of the tree, sources only, as
# for amd64 (../phase2/run9front.sh)
ftsrc=${ftsrc:-$repo/phase1/work/freetype}
test -d "$ftsrc" || fatal "no FreeType in $ftsrc: ../phase1/setup.sh"
rsync -a \
	--exclude .git \
	--exclude '*.[5678]' \
	--exclude '*.a[5678]' \
	--exclude p9ftopt.h \
	"$ftsrc/" "$w/freetype/" || exit

# the script's output is p9vm's work/$inst/log, printed; a test that
# failed there makes this fail too, whatever the script's status
"$p9vm/bin/run" "$inst" "ottd/$script" "$@"
st=$?
grep -q 'DIFFERENT\|FAILED\|no tree' "$p9vm/work/$inst/log" && exit 1
exit $st
