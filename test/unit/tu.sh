#!/bin/bash
# test [tN...]
#	The separately translated tests (../tests_tu/tN: C++ units and
#	the output a native build gives, expected): each unit compiled to
#	IR, built unit by unit (build.sh) into out/tu/tN for goken (no
#	threads) and Linux with plan9port (the program's threads on
#	glibc's: thread.c, threadp9p.c), run and compared.  The tree is left for 9front, which builds it with
#	mk SYS=9front: cd /n/ottd/work/out/tu/tN; mk SYS=9front;
#	obj.9front/6.tN (../vm/vmsh).
#	With arch=386 or arm (../../bin/common.sh), in out/$arch/tu/tN, for goken
#	only (arm's binaries run under qemu-arm, common.sh's $run):
#	plan9port is amd64's, and gcc's code would not be 386 Plan 9's.
set -uo pipefail
. "$(dirname "$0")/../../bin/common.sh"
[ $# -gt 0 ] || set -- $(cd "$repo/test/unit/tu" && ls)
case $arch in
amd64)	systems="goken linux"; bins="obj.goken/6 obj.linux/o" ;;
*)	systems=goken; bins=obj.goken/$O ;;
esac
fail=0
for t in "$@"; do
	src=$repo/test/unit/tu/$t
	d=$out/tu/$t
	mkdir -p "$d/ir"
	: >"$d/units.new"
	for f in "$src"/*.cpp; do
		n=$(basename "${f%.cpp}")
		clang++-17 $cxxflags -c -emit-llvm "$f" -o "$d/ir/$n.bc.new" || { fail=1; continue 2; }
		cmp -s "$d/ir/$n.bc.new" "$d/ir/$n.bc" || mv "$d/ir/$n.bc.new" "$d/ir/$n.bc"
		rm -f "$d/ir/$n.bc.new"
		echo "$n $d/ir/$n.bc" >>"$d/units.new"
	done
	cmp -s "$d/units.new" "$d/units.list" || mv "$d/units.new" "$d/units.list"
	rm -f "$d/units.new"
	sys=$systems "$repo/tr/build.sh" "$d/units.list" "$d" "$t" >"$d/build.log" 2>&1 || {
		echo "$t: BUILD FAILED"; tail -5 "$d/build.log"; fail=1; continue
	}
	for b in $bins; do
		timeout 120 $run "$d/$b.$t" >"$d/out" 2>&1
		if cmp -s "$d/out" "$src/expected"; then
			echo "$t ($b.$t): PASS"
		else
			echo "$t ($b.$t): DIFFERENT"
			diff "$src/expected" "$d/out" | sed 10q
			fail=1
		fi
	done
done
exit $fail
