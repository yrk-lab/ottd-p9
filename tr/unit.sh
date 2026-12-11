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
# exceptions lowered, llvm-cbe, lower.py with $arch's glibc names
names=$repo/rt/$arch/glibc.names
{
	llvm-dis-17 -o - "$bc" |
		python3 "$repo/tr/localize.py" "$home" |
		opt-17 -passes=elim-avail-extern -S -o "$t/loc.ll" &&
	lowereh "$t/loc.ll" "$t/eh.ll" "$t/inv" &&
	"$cbe" -cbe-explicit-padding $cbeflags "$t/eh.ll" -o "$t/cbe.c" &&
	python3 "$repo/tr/lower.py" --libc "--unit=$name,$t/ctors" "--names=$names" \
		$lowerflags <"$t/cbe.c" >"$t/c"
} || fatal "$bc: translation failed"
update "$t/c" "$dir/$name.c" &&
update "$t/inv" "$dir/$name.inv" &&
update "$t/ctors" "$dir/$name.ctors"
