#!/bin/bash
# unit: translate one separately compiled unit to Plan 9 C (dir/name.c, .inv, .ctors)
# usage: tr/unit.sh in.bc in.home name dir
. "$(dirname "$0")/../bin/defs.sh"

bc=${1?} home=${2?} name=${3?} dir=${4?}
# the steps between stay in memory, not on disk
t=$(mktemp -d /dev/shm/tu.XXXXXX) || fatal 'no /dev/shm'
trap 'rm -rf "$t"' EXIT

# each output is written only if it changed, so mk rebuilds nothing more
update()
{
	cmp -s "$1" "$2" || mv "$1" "$2"
}

# shared definitions settled (localize.py, with homes.py's in.home),
# exceptions lowered, llvm-cbe in Plan 9's dialect after the C library
# names (rt/shim/rename.h, rt/shim/unix/rename.h on Linux)
{
	llvm-dis-17 -o - "$bc" |
		python3 "$repo/tr/localize.py" "$home" |
		opt-17 -passes=elim-avail-extern -S -o "$t/loc.ll" &&
	lowereh "$t/loc.ll" "$t/eh.ll" "$t/inv" &&
	echo '#include <rename.h>' >"$t/c" &&
	"$cbe" -cbe-explicit-padding -cbe-plan9 "-cbe-plan9-unit=$name" $cbeflags \
		"$t/eh.ll" -o - >>"$t/c"
} || fatal "$bc: translation failed"
# the functions calling its static constructors, by priority (for
# mkctors.py's table): __p9_ctors_<name>, 65535, and
# __p9_ctors_<name>_<priority>
sed -n "s/^void \(__p9_ctors_$name\)(void) {\$/65535 \1/p
	s/^void \(__p9_ctors_${name}_\([0-9]*\)\)(void) {\$/\2 \1/p" "$t/c" |
	sort -n -s -k1,1 >"$t/ctors" || exit
update "$t/c" "$dir/$name.c" &&
update "$t/inv" "$dir/$name.inv" &&
update "$t/ctors" "$dir/$name.ctors"
